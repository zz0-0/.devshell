{ pkgs, ... }:

{
  extraPackages ? [ ],
  python ? pkgs.python3.withPackages (ps: with ps; [ openpyxl python-docx python-pptx pypdf ]),
}:

let
  common = import ./common.nix { inherit pkgs; };

  vscodeSettings = {
    "python.defaultInterpreterPath" = "\${workspaceFolder}/.venv/bin/python";
    "python.terminal.activateEnvInSelectedTerminal" = true;
    "editor.formatOnSave" = true;
    "python.formatting.provider" = "none";
    "python.analysis.typeCheckingMode" = "basic";
  };

  zedSettings = {
    "languages" = {
      "Python" = {
        "format_on_save" = "on";
        "language_servers" = [
          "ruff"
          "basedpyright"
        ];
        "code_actions_on_format" = {
          "source.organizeImports.ruff" = true;
        };
        "formatter" = {
          "language_server" = {
            "name" = "ruff";
          };
        };
      };
    };
    "lsp" = {
      "basedpyright" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/basedpyright";
        };
      };
      "ruff" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/ruff";
        };
      };
    };
  };
in
common.mkShell {
  editor = {
    inherit vscodeSettings zedSettings;
    servers = {
      basedpyright = "basedpyright-langserver --stdio";
      ruff = "ruff server";
    };
  };

  buildInputs = [
    python
    pkgs.uv
    pkgs.ruff
    pkgs.basedpyright
  ]
  ++ extraPackages;

  shellHook = ''
    # Nix provides the interpreter. uv manages each project's .venv.
    export UV_NO_MANAGED_PYTHON=1
    export UV_PYTHON_DOWNLOADS=never
    # Many binary wheels expect the C++ runtime on the system library path.
    export LD_LIBRARY_PATH="${pkgs.stdenv.cc.cc.lib}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  '';
}
