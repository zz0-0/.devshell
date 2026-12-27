# Shell reference

Call `devshell.lib.${system}.<name> { }` in a project flake. All shells accept
`extraPackages`, which defaults to an empty list.

| Name | Tools and configuration |
| --- | --- |
| `flutter` | Flutter, Android SDK, JDK 17, Gradle, Chromium and Linux desktop libraries. The shell prepares a writable SDK mirror for NixOS. |
| `java` | JDK 25, JDT Language Server, Maven and Gradle. Set `jdk` to select another JDK. The shell sets `JAVA_HOME`. |
| `latex` | TeX Live, latexmk, biber, texlab, Pandoc, Ghostscript and Evince with SyncTeX support. |
| `markdown` | Markdown Oxide language server. |
| `nix` | nil, nixd, nixfmt, Statix and deadnix. |
| `python` | Python 3 with openpyxl, python-docx, python-pptx and pypdf, uv, Ruff and basedpyright. Set `python` to choose the interpreter. |
| `rust` | Cargo, rustc, rust-analyzer, rustfmt, Clippy, LLDB, GCC, pkg-config and OpenSSL. |
| `web` | Node.js, Chromium and `web-check`. Use `PLAYWRIGHT_CHROMIUM` for the Chromium executable. |

## Python

Nix supplies Python and the C++ runtime used by many binary wheels. The default
interpreter includes the document libraries openpyxl, python-docx, python-pptx
and pypdf; pass `python = pkgs.python3;` for a bare interpreter. The shell
disables uv's managed interpreters and Python downloads. Choose a different
interpreter in the flake with `python = pkgs.python312;`.

For a project with `pyproject.toml`, run the following inside the shell.

```sh
uv sync
uv run python
```

The [uv project workflow](https://docs.astral.sh/uv/concepts/projects/layout/)
keeps dependencies in `.venv`. Commit `pyproject.toml` and `uv.lock`. Shell
entry leaves `.venv` alone, so plain `python` uses the shell interpreter until
you activate an environment.

For an existing `requirements.txt` project, create the environment once with
`uv venv`, then run `uv pip install -r requirements.txt`. Use
`.venv/bin/python` to run the project.

## Editor settings

By default shells leave editor files alone. To enable integration, choose
`zed`, `vscode` or `both` in the project's `.envrc`, then run `direnv allow`.

```sh
export DEVSHELL_EDITOR=zed
use flake
```

The selected integrations merge settings into `.zed/settings.json` or
`.vscode/settings.json`. Generated values win on matching keys. Unrelated
keys stay intact. Files with comments or invalid JSON are skipped.
Zed also gets launchers in `.zed/lsp/` that run servers through `direnv exec`.
The web shell has no editor settings.

## Flutter options

Choose the Android components your project needs in its flake. For example,

```nix
devshell.lib.${system}.flutter {
  androidPlatforms = [ "35" ];
  androidBuildTools = [ "35.0.0" ];
  androidNdk = [ "28.2.13676358" ];
  androidCmake = [ "3.22.1" ];
  withEmulator = true;
}
```

The emulator is off by default. Empty `androidNdk` or `androidCmake` lists
omit those components. The flake enables unfree packages and Android SDK
license acceptance in its own nixpkgs instance.

Run `flutter pub get` in your project when dependencies change. Run any
code generators there as well. If Android tools ask for license acceptance,
use `flutter doctor --android-licenses`.

## Combine shells

Include both the packages and the activation hooks when combining shells.

```nix
let
  shells = devshell.lib.${system};
  tex = shells.latex { };
  md = shells.markdown { };
in
pkgs.mkShellNoCC {
  buildInputs = tex.buildInputs ++ md.buildInputs;
  shellHook = tex.shellHook + md.shellHook;
}
```
