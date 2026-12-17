#!/usr/bin/env bash
# 唯一入口：钩子调它，人也调它。
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

printf 'check: nix flake check\n' >&2
nix flake check

printf 'check: doc pointers\n' >&2
./scripts/check-doc-pointers.sh

printf 'check: interface\n' >&2
./scripts/check-interface.sh

printf 'check: new and init\n' >&2
./scripts/check-new.sh
