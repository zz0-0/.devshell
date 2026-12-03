#!/usr/bin/env bash
# 冒烟：生成器只写最小骨架，且语言名真的进了 flake。
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

DEVSHELL_LANGS="python rust" DEVSHELL_NO_DIRENV=1 \
  ./scripts/new-project.sh python "$tmp/proj" >/dev/null 2>&1

[ -f "$tmp/proj/flake.nix" ]
[ -f "$tmp/proj/.envrc" ]
[ -f "$tmp/proj/.gitignore" ]
[ "$(cat "$tmp/proj/.envrc")" = "use flake" ]
grep -q 'devshell.lib.${system}.python' "$tmp/proj/flake.nix"
grep -q 'github:zz0-0/devshell' "$tmp/proj/flake.nix"

printf 'ok   new\n'
