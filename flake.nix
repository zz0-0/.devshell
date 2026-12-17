{
  description = "Multi-language dev environment flake for NixOS + direnv workflows";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f {
            inherit system;
            pkgs = import nixpkgs {
              inherit system;
              config = {
                allowUnfree = true;
                android_sdk.accept_license = true;
              };
            };
          }
        );

    in
    {
      lib = forAllSystems (
        { pkgs, ... }:
        nixpkgs.lib.genAttrs [
          "flutter"
          "java"
          "latex"
          "markdown"
          "nix"
          "python"
          "rust"
          "web"
        ] (lang: import ./languages/${lang}.nix { inherit pkgs; })
      );

      # 不属于任何语言的工具：可以被任何项目按需拿走。
      packages = forAllSystems (
        { pkgs, ... }:
        {
          web-check = import ./packages/web-check.nix { inherit pkgs; };
        }
      );

      formatter = forAllSystems ({ pkgs, ... }: pkgs.nixfmt-tree);

      # Both commands write the same three environment files.
      apps = forAllSystems (
        { pkgs, system, ... }:
        let
          mkApp =
            name: description:
            let
              app = pkgs.writeShellApplication {
                inherit name;
                runtimeInputs = with pkgs; [
                  coreutils
                  diffutils
                  direnv
                ];
                runtimeEnv = {
                  DEVSHELL_ACTION = name;
                  DEVSHELL_LANGS = builtins.concatStringsSep " " (builtins.attrNames self.lib.${system});
                };
                text = builtins.readFile ./scripts/new-project.sh;
              };
            in
            {
              type = "app";
              meta = { inherit description; };
              program = "${app}/bin/${name}";
            };
        in
        {
          new = mkApp "new" "Create a project environment in a new or empty directory";
          init = mkApp "init" "Add a project environment in the current directory";
        }
      );

      # Editing this repo itself gets the same Nix tooling as projects.
      devShells = forAllSystems (
        { system, ... }:
        {
          default = self.lib.${system}.nix { };
        }
      );

      # Eval-check: forces evaluation (not building) of every language shell so
      # `nix flake check` catches errors without downloading the world.
      checks = forAllSystems (
        { pkgs, system, ... }:
        let
          lib = self.lib.${system};
          shells = map (mkShell: mkShell { }) (builtins.attrValues lib);
        in
        {
          # Force evaluation of every language shell without retaining their
          # .drv paths as store references. Keeping the context makes
          # `nix flake check` validate those paths, which fails spuriously
          # after a GC even though evaluation is fine.
          eval = pkgs.writeText "devshell-eval.txt" (
            builtins.concatStringsSep "\n" (map (s: builtins.unsafeDiscardStringContext s.drvPath) shells)
          );

          # Build the lightweight shells for real. The heavy language shells
          # remain eval-only so `nix flake check` stays practical.
          build-nix = lib.nix { };
          build-markdown = lib.markdown { };

          # Exercise activation without building the full Python toolchain.
          activation = pkgs.runCommand "check-activation" { nativeBuildInputs = [ pkgs.jq ]; } ''
            touch requirements.txt
            ${(lib.python { }).shellHook}
            test ! -e .venv
            test ! -e .zed
            test ! -e .vscode
            test "$UV_PYTHON_DOWNLOADS" = never

            export DEVSHELL_EDITOR=both
            mkdir .vscode
            echo '{"custom": true}' > .vscode/settings.json
            ${(lib.python { }).shellHook}
            ${(lib.markdown { }).shellHook}
            jq -e '.custom and ."python.defaultInterpreterPath" and ."[markdown]"' .vscode/settings.json
            jq -e --arg root "$PWD" '
              .languages.Markdown and .lsp.ruff.binary.path == ($root + "/.zed/lsp/ruff")
            ' .zed/settings.json
            test -x .zed/lsp/ruff
            bash -n .zed/lsp/ruff
            touch "$out"
          '';

          lint =
            pkgs.runCommand "lint"
              {
                nativeBuildInputs = [
                  pkgs.statix
                  pkgs.deadnix
                ];
              }
              ''
                cd ${./.}
                statix check .
                deadnix --fail .
                touch "$out"
              '';
        }
      );
    };
}
