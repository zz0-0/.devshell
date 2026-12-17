# DevShell

Reusable Nix development shells for `x86_64-linux` and `aarch64-linux`.
Choose `flutter`, `java`, `latex`, `markdown`, `nix`, `python`, `rust` or `web`.
See [the shell reference](docs/languages.md) for tools and options.

## Start a new project

```sh
nix run github:zz0-0/devshell#new -- python my-project
cd my-project
```

`new` requires a new or empty directory. It writes `flake.nix`, `.envrc` and
a language-specific `.gitignore`, then runs `direnv allow`. It suggests a
next step such as `uv init --bare` or `cargo init --vcs none`. You choose
when to run it.

## Add an environment to an existing project

From the project directory, run the command for your language.

```sh
nix run github:zz0-0/devshell#init -- rust
```

`init` creates missing files and preserves existing ones. If a different
`flake.nix` exists, it prints a snippet to merge and leaves everything unchanged.
You can run `init` again to restore a missing file.

In a Git repository, stage the new `flake.nix` so Nix can see it. Review
`.envrc` for `use flake`, then run `direnv allow`. If you already have a
`.gitignore`, check the suggested entries, especially `.direnv/`.

## Work in the project

With direnv enabled, entering the directory loads the project's toolchain.
You can also run `nix develop` there. Commit `flake.lock` after the first
load to share the same versions with other checkouts.

Run dependency installs and code generation in the project. For example,
use `uv sync` and `uv run python` for a Python project with `pyproject.toml`.
[Editor integration](docs/languages.md#editor-settings) is optional.

## Customize a shell

Generated flakes use DevShell's pinned nixpkgs and supported systems.
To add a project-specific tool, expose the same nixpkgs input and pass
`extraPackages` to the shell.

```nix
{
  inputs.devshell.url = "github:zz0-0/devshell";
  inputs.nixpkgs.follows = "devshell/nixpkgs";

  outputs = { devshell, nixpkgs, ... }: {
    devShells = builtins.mapAttrs (system: env: {
      default = env.rust {
        extraPackages = [ nixpkgs.legacyPackages.${system}.sqlite ];
      };
    }) devshell.lib;
  };
}
```

Every shell accepts `extraPackages`. The standalone
`devshell.packages.${system}.web-check` can also go in this list.

## Maintain this flake

Run `./scripts/setup.sh` once after cloning to enable the pre-push hook and
direnv. The default shell provides the repository's Nix tools.

```sh
./scripts/check.sh
```

The same command runs before each push. It evaluates the exported shells,
builds the Nix and Markdown shells, runs Statix and deadnix, checks activation,
documentation and the interface baseline, and tests the packaged `new` and
`init` apps. There is no hosted CI.

`lib.<system>.<lang>`, `apps.<system>.new` and `apps.<system>.init` are public
interfaces. Review changes to exported shell names and parameters before
regenerating the baseline with `./scripts/check-interface.sh --update`.

[MIT license](LICENSE)
