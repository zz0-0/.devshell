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
            inherit system nixpkgs;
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
        { pkgs, ... }: {
          # All exports are standalone - combine them in project flakes
          rust = import ./languages/rust.nix { inherit pkgs; };
          bevy = import ./languages/bevy.nix { inherit pkgs; };
          python = import ./languages/python.nix { inherit pkgs; };
          flutter = import ./languages/flutter.nix { inherit pkgs; };
          latex = import ./languages/latex.nix { inherit pkgs; };
          nix = import ./languages/nix.nix { inherit pkgs; };
          markdown = import ./languages/markdown.nix { inherit pkgs; };
          postgresql = import ./languages/postgresql.nix { inherit pkgs; };
          java = import ./languages/java.nix { inherit pkgs; };
          video = import ./languages/video.nix { inherit pkgs; };
          web = import ./languages/web.nix { inherit pkgs; };
        }
      );

      # 不属于任何语言的工具：可以被任何项目按需拿走。
      packages = forAllSystems (
        { pkgs, ... }:
        {
          web-check = import ./packages/web-check.nix { inherit pkgs; };
        }
      );

      formatter = forAllSystems ({ pkgs, ... }: pkgs.nixfmt-tree);

      # 最小项目生成器：只写 flake.nix + .envrc + .gitignore。
      # 不生成项目 convention；模板层已经删除。
      apps = forAllSystems (
        { pkgs, ... }:
        let
          langs = builtins.attrNames self.lib.x86_64-linux;
        in
        {
          new = {
            type = "app";
            program = "${
              pkgs.writeShellApplication {
                name = "new";
                runtimeInputs = [ pkgs.direnv ];
                text = ''
                  export DEVSHELL_LANGS="${builtins.concatStringsSep " " langs}"
                  ${builtins.readFile ./scripts/new-project.sh}
                '';
              }
            }/bin/new";
          };
        }
      );

      # Editing this repo itself gets the same Nix tooling as projects.
      devShells = forAllSystems (
        { pkgs, ... }:
        {
          default = (import ./languages/nix.nix { inherit pkgs; }) { };
        }
      );

      # Eval-check: forces evaluation (not building) of every language shell so
      # `nix flake check` catches errors without downloading the world.
      checks = forAllSystems (
        { pkgs, system, ... }:
        let
          lib = self.lib.${system};
          shells = [
            (lib.rust { })
            (lib.bevy { })
            (lib.python { })
            (lib.flutter { })
            (lib.latex { })
            (lib.nix { })
            (lib.markdown { })
            (lib.postgresql { })
            (lib.java { })
            (lib.video { })
            (lib.web { })
          ];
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
        }
      );
    };
}
