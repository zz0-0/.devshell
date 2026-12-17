{ pkgs, ... }:

{
  extraPackages ? [ ],
}:

let
  common = import ./common.nix { inherit pkgs; };

  # VS Code settings for markdown
  vscodeSettings = {
    "[markdown]" = {
      "editor.formatOnSave" = true;
      "editor.defaultFormatter" = "DavidAnson.vscode-markdownlint";
    };
    "markdownlint.config" = {
      "default" = true;
    };
  };

  zedSettings = {
    "languages" = {
      "Markdown" = {
        "format_on_save" = "on";
        "language_servers" = [ "markdown-oxide" ];
      };
    };
    "lsp" = {
      "markdown-oxide" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/markdown-oxide";
          "arguments" = [ ];
        };
      };
    };
  };
in
common.mkShell {
  editor = {
    inherit vscodeSettings zedSettings;
    servers = {
      markdown-oxide = "markdown-oxide";
    };
  };

  buildInputs =
    with pkgs;
    [
      markdown-oxide
    ]
    ++ extraPackages;
}
