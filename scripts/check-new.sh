#!/usr/bin/env bash
# Test the packaged commands without loading or authorizing a generated project.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
root=$PWD
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export DEVSHELL_NO_DIRENV=1

project="$tmp/new project"
if ! nix run .#new -- web "$project" 2>"$tmp/log"; then
  cat "$tmp/log" >&2
  exit 1
fi
diff -u <(printf '%s\n' .envrc .gitignore flake.nix) <(LC_ALL=C ls -A1 "$project")
grep -Fq 'npm init' "$tmp/log"
(
  cd "$project"
  diff -u <(printf '%s\n' .direnv/ node_modules/) .gitignore
  grep -Fxq 'use flake' .envrc
  # Exercise the generated outputs without fetching GitHub or pinning a local path.
  nix-instantiate --eval --strict --expr '
    let
      project = import ./flake.nix;
      outputs = project.outputs { devshell.lib.example.web = _: "web"; };
    in
    assert project.inputs.devshell.url == "github:zz0-0/devshell";
    assert outputs.devShells.example.default == "web";
    true
  ' >/dev/null
)

if nix run .#new -- unknown "$tmp/invalid" 2>"$tmp/error"; then exit 1; fi
grep -Fq 'unknown language: unknown' "$tmp/error"
[ ! -e "$tmp/invalid" ]

mkdir "$tmp/existing"
(
  cd "$tmp/existing"
  git init -q
  printf 'existing project\n' > README.md
  if nix run "$root#new" -- python . 2>"$tmp/error"; then exit 1; fi
  grep -Fq 'not empty' "$tmp/error"

  if ! nix run "$root#init" -- python 2>"$tmp/log"; then
    cat "$tmp/log" >&2
    exit 1
  fi
  grep -Fq 'git add flake.nix' "$tmp/log"
  grep -Fxq '.venv/' .gitignore
  grep -Fq 'default = env.python { };' flake.nix
  grep -Fxq 'use flake' .envrc
  [ ! -e pyproject.toml ]
  [ ! -e .venv ]
  [ -z "$(git ls-files)" ]

  printf 'export CUSTOM=1\nuse flake\n' > .envrc
  printf 'private/\n' > .gitignore
  sha256sum README.md flake.nix .envrc .gitignore > "$tmp/before"
  nix run "$root#init" -- python 2>"$tmp/log"
  sha256sum --check --status "$tmp/before"
  if nix run "$root#init" -- rust 2>"$tmp/error"; then exit 1; fi
  grep -Fq 'Different flake.nix' "$tmp/error"
  sha256sum --check --status "$tmp/before"
)

printf 'ok   new and init\n'
