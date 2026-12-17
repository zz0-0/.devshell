{ pkgs, ... }:

{
  extraPackages ? [ ],
}:

let
  common = import ./common.nix { inherit pkgs; };

  nixfmtPath = "${pkgs.nixfmt}/bin/nixfmt";
  nilPath = "${pkgs.nil}/bin/nil";
  vscodeSettings = {
    "nix.enableLanguageServer" = true;
    "nix.serverPath" = nilPath;
    "nix.formatterPath" = nixfmtPath;
    "editor.formatOnSave" = true;
    "editor.defaultFormatter" = "jnoortheen.nix-ide";
  };

  zedSettings = {
    "languages" = {
      "Nix" = {
        "language_servers" = [
          "nixd"
          "nil"
        ];
        "formatter" = {
          "external" = {
            "command" = "nixfmt";
          };
        };
      };
    };
    "lsp" = {
      "nixd" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/nixd";
        };
      };
      "nil" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/nil";
        };
      };
    };
  };
in
common.mkShell {
  editor = {
    inherit vscodeSettings zedSettings;
    servers = {
      nixd = "nixd";
      nil = "nil";
    };
  };

  buildInputs =
    with pkgs;
    [
      nil
      nixd
      statix
      nixfmt
      deadnix
    ]
    ++ extraPackages;
}
