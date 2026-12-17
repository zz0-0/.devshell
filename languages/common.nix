{ pkgs }:

let
  inherit (pkgs) lib;

  # An editor started outside the shell still needs the project's toolchain.
  writeWrapper = name: command: ''
    cat > .zed/lsp/${name} <<'LSP_WRAPPER'
    #!/usr/bin/env bash
    set -euo pipefail
    PROJECT_DIR="$(cd "$(dirname "''${BASH_SOURCE[0]}")/../.." && pwd)"
    exec direnv exec "$PROJECT_DIR" ${command} "$@"
    LSP_WRAPPER
    chmod +x .zed/lsp/${name}
  '';

  # Merge settings from combined shells. Leave non-JSON files (e.g. JSONC)
  # alone, and only write when the content changes.
  writeSettings = dir: settings: ''
    (
      file=${dir}/settings.json
      previous='{}'
      if [ -f "$file" ]; then
        previous=$(cat "$file") || exit 1
      fi
      if merged=$(jq -n --argjson old "$previous" --argjson new ${lib.escapeShellArg (builtins.toJSON settings)} \
        --arg root "$PWD" '
          $old * ($new | walk(
            if type == "string" then sub("^__PROJECT_DIR__"; $root) else . end
          ))'); then
        if [ "$previous" != "$merged" ]; then
          mkdir -p ${dir}
          printf '%s\n' "$merged" > "$file"
        fi
      else
        printf 'devshell: leaving %s unchanged\n' "$file" >&2
      fi
    )
  '';

  editorHook =
    {
      vscodeSettings,
      zedSettings,
      servers,
    }:
    ''
      case "''${DEVSHELL_EDITOR:-}" in
        vscode|both)
          ${writeSettings ".vscode" vscodeSettings}
          ;;
      esac
      case "''${DEVSHELL_EDITOR:-}" in
        zed|both)
          mkdir -p .zed/lsp
          ${lib.concatStrings (lib.mapAttrsToList writeWrapper servers)}
          ${writeSettings ".zed" zedSettings}
          ;;
      esac
    '';
in
{
  mkShell =
    {
      buildInputs,
      shellHook ? "",
      editor ? null,
      ...
    }@args:
    pkgs.mkShell (
      removeAttrs args [ "editor" ]
      // {
        buildInputs = buildInputs ++ [ pkgs.jq ];
        shellHook = ''
          if [ -z "''${TERM-}" ] || [ "$TERM" = "dumb" ]; then
            export TERM=xterm-256color
          fi
        ''
        + shellHook
        + lib.optionalString (editor != null) (editorHook editor);
        passthru =
          (args.passthru or { })
          // lib.optionalAttrs (editor != null) {
            inherit (editor) vscodeSettings zedSettings;
          };
      }
    );
}
