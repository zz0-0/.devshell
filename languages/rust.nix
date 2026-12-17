{ pkgs, ... }:

{
  extraPackages ? [ ],
}:

let
  common = import ./common.nix { inherit pkgs; };

  # VS Code settings
  vscodeSettings = {
    "rust-analyzer.server.path" = "rust-analyzer";
    "rust-analyzer.cargo.buildScripts.enable" = true;
    "rust-analyzer.procMacro.enable" = true;
    "editor.formatOnSave" = true;
    "editor.defaultFormatter" = "rust-lang.rust-analyzer";
  };

  zedSettings = {
    "languages" = {
      "Rust" = {
        "format_on_save" = "on";
        "language_servers" = [ "rust-analyzer" ];
      };
    };
    "lsp" = {
      "rust-analyzer" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/rust-analyzer";
        };
        "initialization_options" = {
          "cargo" = {
            "buildScripts" = {
              "enable" = true;
            };
          };
          "procMacro" = {
            "enable" = true;
          };
        };
      };
    };
  };
in
common.mkShell {
  editor = {
    inherit vscodeSettings zedSettings;
    servers = {
      rust-analyzer = "rust-analyzer";
    };
  };

  buildInputs =
    with pkgs;
    [
      # Toolchain
      cargo
      rustc
      rust-analyzer
      rustfmt
      clippy
      lldb
      gcc
      pkg-config
      openssl
    ]
    ++ extraPackages;

  shellHook = ''
    # Ensure pkg-config can find libraries
    export PKG_CONFIG_PATH="${pkgs.openssl.dev}/lib/pkgconfig"
  '';
}
