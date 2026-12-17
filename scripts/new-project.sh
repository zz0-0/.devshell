#!/usr/bin/env bash
# new and init only declare the environment. Project setup stays with the user.
set -euo pipefail

action=${DEVSHELL_ACTION:-new}
usage() {
  if [[ "$action" == new ]]; then
    printf 'usage: new <lang> <dir>\n' >&2
  else
    printf 'usage: init <lang>\n' >&2
  fi
  printf 'languages: %s\n' "${DEVSHELL_LANGS:-}" >&2
  exit 2
}

case "$action" in
  new)  [[ $# == 2 && -n "${2:-}" ]] || usage ;;
  init) [[ $# == 1 ]] || usage ;;
  *) usage ;;
esac

lang=$1
if [[ -z "$lang" || "$lang" == *[[:space:]]* || " ${DEVSHELL_LANGS:-} " != *" $lang "* ]]; then
  printf 'unknown language: %s\n' "$lang" >&2
  usage
fi

if [[ "$action" == new ]]; then
  dir=$2
  [[ "$dir" == /* ]] || dir=./$dir
  mkdir -p -- "$dir"
  cd -- "$dir"
  entries=$(ls -Aq)
  if [[ -n "$entries" ]]; then
    printf 'not empty: %s\nUse init in that directory to add an environment.\n' "$2" >&2
    exit 1
  fi
fi

write_flake() {
  cat <<EOF
{
  inputs.devshell.url = "github:zz0-0/devshell";

  outputs = { devshell, ... }: {
    devShells = builtins.mapAttrs (_: env: {
      default = env.$lang { };
    }) devshell.lib;
  };
}
EOF
}

# Check for conflicts before creating anything. Never follow a project symlink.
for file in flake.nix .envrc .gitignore; do
  if [[ -L "$file" || ( -e "$file" && ! -f "$file" ) ]]; then
    printf 'expected a regular file at %s, left project unchanged\n' "$file" >&2
    exit 1
  fi
done
if [[ -f flake.nix ]] && ! cmp -s flake.nix <(write_flake); then
  printf 'Different flake.nix found. No files changed. Merge the relevant lines into your flake:\n' >&2
  write_flake >&2
  exit 1
fi

ignore=(.direnv/)
if [[ "$lang" != web ]]; then
  ignore+=(.vscode/ .zed/)
fi
case "$lang" in
  flutter)  ignore+=(.flutter-sdk .dart_tool/ build/); hint='flutter create .' ;;
  java)     ignore+=(.gradle/ build/ target/); hint='gradle init' ;;
  latex)    ignore+=(build/); hint='Start writing main.tex' ;;
  markdown) hint='Start writing a Markdown file' ;;
  nix)      ignore+=(result); hint='nix flake check' ;;
  python)   ignore+=(.venv/ __pycache__/ .ruff_cache/); hint='uv init --bare' ;;
  rust)     ignore+=(/target); hint='cargo init --vcs none' ;;
  web)      ignore+=(node_modules/); hint='npm init' ;;
esac

set -o noclobber
if [[ ! -f flake.nix ]]; then write_flake > flake.nix; fi
if [[ ! -f .envrc ]]; then printf 'use flake\n' > .envrc; fi
if [[ ! -f .gitignore ]]; then
  printf '%s\n' "${ignore[@]}" > .gitignore
elif ! cmp -s .gitignore <(printf '%s\n' "${ignore[@]}"); then
  printf 'Kept .gitignore. Suggested entries: %s\n' "${ignore[*]}" >&2
fi

printf 'Project environment: %s (%s)\n' "$PWD" "$lang" >&2
if [[ "$action" == new ]]; then
  printf '  cd -- %q\n' "$dir" >&2
fi
if git rev-parse --is-inside-work-tree >/dev/null 2>&1 && ! git ls-files --error-unmatch -- flake.nix >/dev/null 2>&1; then
  printf '  git add flake.nix  # Nix needs to see the file in Git\n' >&2
fi

# Only authorize the fresh, known .envrc in a new directory.
if [[ "$action" == init ]]; then
  printf 'Review .envrc, make sure it contains "use flake", then run direnv allow.\n' >&2
elif [[ "${DEVSHELL_NO_DIRENV:-0}" != 1 ]]; then
  direnv allow || printf 'Run direnv allow inside the project to enable direnv.\n' >&2
fi
printf 'Without direnv, run nix develop in the project.\n' >&2
if [[ "$action" == new && -n "${hint:-}" ]]; then
  printf 'Optional next step: %s\n' "$hint" >&2
fi
