#!/usr/bin/env bash
# 最小项目生成器：只写 flake.nix + .envrc + .gitignore。
# 不生成 check.sh / AGENTS.md / hooks / tools.txt；项目 convention 由项目自己加。
set -euo pipefail

usage() {
  printf 'usage: new <lang> <dir>\n\nlanguages:\n' >&2
  while IFS= read -r l; do
    [ -n "$l" ] && printf '  %s\n' "$l" >&2
  done < <(printf '%s\n' "${DEVSHELL_LANGS:-}" | tr ' ' '\n')
  exit 2
}

[ "$#" -eq 2 ] || usage
lang="$1"
dir="$2"

case " ${DEVSHELL_LANGS:-} " in
  *" $lang "*) ;;
  *)
    printf 'unknown language: %s\n' "$lang" >&2
    usage
    ;;
esac

if [ -e "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null)" ]; then
  printf 'not empty: %s\n' "$dir" >&2
  exit 1
fi

mkdir -p "$dir"

cat >"$dir/flake.nix" <<EOF
{
  description = "$lang project";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    devshell = {
      url = "github:zz0-0/devshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, devshell, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
    in
    {
      devShells = nixpkgs.lib.genAttrs systems (system: {
        default = devshell.lib.\${system}.$lang { };
      });
    };
}
EOF

printf 'use flake\n' >"$dir/.envrc"
cat >"$dir/.gitignore" <<'EOF'
.direnv/
.vscode/
.zed/
.venv/
.dart_tool/
target/
.postgres/
EOF

if [ "${DEVSHELL_NO_DIRENV:-0}" = 1 ]; then
  :
elif command -v direnv >/dev/null 2>&1; then
  (cd "$dir" && direnv allow) || printf 'warning: direnv allow failed; run it yourself\n' >&2
else
  printf 'warning: direnv not found; run nix develop instead\n' >&2
fi

cat >&2 <<EOF

created: $dir

next:
  cd $dir
  nix develop        # or direnv allow + cd
EOF
