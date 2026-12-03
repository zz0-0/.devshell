# DevShell Flake: Multi-Language Development Environments

A modular Nix flake providing development environments for multiple programming languages, built around the **NixOS + direnv** workflow: each project folder gets its own isolated toolchain (language servers, formatters, linters, dependency management) with no containers or VMs — the Nix store deduplicates everything.

## ✨ Features

- **Per-Folder Isolation**: `use flake` in a project's `.envrc` activates exactly the toolchain that project needs
- **Editor Integration**: Automatic `.vscode/settings.json` and `.zed/settings.json` generation; LSP servers resolve through the project's direnv environment, so they work regardless of how the editor was launched.
- **Automatic Dependency Management**: Detects dependency files and installs/syncs them (poetry/pip, cargo, pub, maven)
- **Sane `TERM` fallback**: Restores `xterm-256color` when the parent environment reports `TERM=dumb`, so Starship and other prompt tools keep working
- **Language-Aware Tools**: Includes language servers, formatters, and linters
- **Minimal Project Generator**: `nix run .#new -- <lang> <dir>` writes `flake.nix` + `.envrc` + `.gitignore`; no template directory, no project conventions
- **Cross-Platform**: Supports x86_64-linux and aarch64-linux

## 🚀 Quick Start

Generate the minimal skeleton:

```bash
nix run github:zz0-0/devshell#new -- python myproj
```

`<lang>` is any key under `lib.<system>`: `python`, `rust`, `bevy`, `flutter`, `latex`, `nix`, `markdown`, `postgresql`, `java`, `video`, `web`.

It writes only `flake.nix`, `.envrc`, and `.gitignore`; `check.sh`、`AGENTS.md`、hooks 由项目自己加。

源码骨架不在这里：Rust 用 `cargo init`，Flutter 用 `flutter create`，或让 AI 写；`new` 只负责环境声明。

Or write the flake yourself:

```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    devshell = {
      url = "github:zz0-0/devshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { devshell, ... }:
    {
      # 这里只写 x86_64；lib.aarch64-linux.<lang> 同样可用
      devShells.x86_64-linux.default = devshell.lib.x86_64-linux.python { };
    };
}
```

```bash
echo "use flake" > .envrc && direnv allow
```

Entering the directory now gives you a Python environment with pyright/ruff,
auto-venv, and automatic dependency installation — isolated to that folder.
Or without direnv: `nix develop` to enter the shell interactively.

The flake also exposes `devShells.default` with the Nix tooling (`nixd`,
`nil`, `nixfmt`, `statix`, `deadnix`) for editing this repository itself.
Run `direnv allow` here once if you want it loaded automatically.

## 📦 Supported Languages

| Language | Function | Tools Included |
|----------|----------|----------------|
| **Python** | `devshell.lib.<system>.python` | python3, pip, poetry, ruff, basedpyright |
| **Rust** | `devshell.lib.<system>.rust` | cargo, rustc, rust-analyzer, rustfmt, clippy, lldb |
| **Bevy** | `devshell.lib.<system>.bevy` | Rust toolchain + ALSA, udev, Vulkan, X11/Wayland, Mesa, mold, cargo-nextest |
| **Flutter** | `devshell.lib.<system>.flutter` | flutter, android-sdk, jdk17, gradle, cmake, chromium |
| **LaTeX** | `devshell.lib.<system>.latex` | texlive (scheme-medium + latexextra), texlab, pandoc, ghostscript |
| **Nix** | `devshell.lib.<system>.nix` | nil, nixd, statix, nixfmt, deadnix |
| **Markdown** | `devshell.lib.<system>.markdown` | markdown-oxide |
| **PostgreSQL** | `devshell.lib.<system>.postgresql` | postgresql + start_pg/stop_pg/reset_pg helpers |
| **Java** | `devshell.lib.<system>.java` | jdk25, jdt-language-server, maven, gradle |
| **Video** | `devshell.lib.<system>.video` | ffmpeg, Chromium, Node, Python, uv, media CLI, Whisper, Assimp |
| **Web** | `devshell.lib.<system>.web` | node, Chromium, web-check（手写 HTML/CSS 的机械错） |

## 公共接口

- `lib.<system>.<lang>` —— 稳定。参数见各语言文件头部。
- `apps.<system>.new` —— 最小生成器：`nix run .#new -- <lang> <dir>`，只写 `flake.nix` + `.envrc` + `.gitignore`。
- `packages.<system>.web-check` —— 单个检查，可以挂到任何语言上（`extraPackages`），不必拖整套 web 工具链。
- `languages/`、`scripts/` —— 内部实现，可能变。

没有模板目录：`new` 只写环境声明（`flake.nix` + `.envrc` + `.gitignore`），不生成 `check.sh` / `AGENTS.md` / hooks。

各语言具体装了什么、依赖怎么同步，见 [docs/languages.md](docs/languages.md)。

## 🔧 Customizing Environments

```nix
# Add extra packages to any environment
devShells.x86_64-linux.default = devshell.lib.x86_64-linux.python {
  extraPackages = [ pkgs.redis ];
};

# Flutter with emulator support
devShells.x86_64-linux.default = devshell.lib.x86_64-linux.flutter {
  withEmulator = true;
};

# Choose a different Python or JDK
devShells.x86_64-linux.default = devshell.lib.x86_64-linux.python {
  python = pkgs.python312;
};
devShells.x86_64-linux.default = devshell.lib.x86_64-linux.java {
  jdk = pkgs.jdk21;
};
```

## 🏗️ Project Structure

```
.devshell/
├── flake.nix                # lib, formatter, checks
├── languages/
│   ├── common.nix           # Shared helpers (LSP wrappers, settings writers)
│   ├── python.nix
│   ├── rust.nix
│   ├── bevy.nix
│   ├── flutter.nix
│   ├── latex.nix
│   ├── nix.nix
│   ├── markdown.nix
│   ├── postgresql.nix
│   ├── java.nix
│   ├── video.nix
│   └── web.nix
├── packages/                # Standalone tools (web-check, ...)
├── scripts/                 # check.sh, check-interface.sh, check-doc-pointers.sh
└── docs/languages.md
```

## 🔄 Auto-Generated Files

When you enter a devshell, it automatically creates (project-local, gitignored):
- `.vscode/settings.json` – VS Code configuration (language server paths, formatters)
- `.zed/settings.json` – Zed configuration
- `.zed/lsp/` – LSP wrapper scripts resolving through `direnv exec`
- `.venv/` – Python virtual environment (Python shells)
- `.dart_tool/` – Flutter cache and stamp files
- `.postgres/` – PostgreSQL data directory (PostgreSQL shells)
- `.bin/` – Symlinks to Nix tools (Nix shell)
- `target/` – Rust build directory

All files are regenerated idempotently: nothing is wiped on updates.

## 🧠 How It Works

- **direnv + `use flake`** is the core mechanism: entering a project directory loads its `devShells.default`, so `PATH` and environment variables come from the Nix store and are scoped to that folder.
- **LSP wrappers** (`languages/common.nix`) resolve the project root from their own location and run the language server via `direnv exec`, so Zed/VS Code always use the exact toolchain of the project — even when launched from outside the shell.
- **Hash stamps** skip expensive operations (venv install, `cargo fetch`, `flutter pub get`, maven fetch) until the dependency files actually change.

### Combining Languages

Shells can be combined for multi-language projects; each shell writes a Zed
settings *fragment* (`.zed/lsp-config/<lang>.json`) and they are deep-merged
into `.zed/settings.json`:

```nix
devShells.${system}.default = pkgs.mkShellNoCC {
  buildInputs = nixShell.buildInputs ++ markdownShell.buildInputs;
  shellHook = ''
    ${nixShell.shellHook}
    ${markdownShell.shellHook}
  '';
};
```

Video can be combined the same way:

```nix
let
  pythonShell = devshell.lib.${system}.python { };
  rustShell = devshell.lib.${system}.rust { };
  videoShell = devshell.lib.${system}.video { };
in
devShells.${system}.default = pkgs.mkShellNoCC {
  buildInputs = pythonShell.buildInputs ++ rustShell.buildInputs ++ videoShell.buildInputs;
  shellHook = ''
    ${pythonShell.shellHook}
    ${rustShell.shellHook}
    ${videoShell.shellHook}
  '';
};
```

Note: `.vscode/settings.json` can only hold one language's configuration — the
last shell in the hook wins there. Zed settings merge correctly for all shells.

## ✅ Validation

`nix flake check` evaluates every language shell and builds the lightweight
`nix` and `markdown` shells. The heavy language shells (Flutter, LaTeX, video,
PostgreSQL, Java) are eval-only so the check stays practical. There is no cloud
CI; `pre-push` runs the checks locally. A fresh clone needs `./scripts/setup.sh`
once to point git at `.githooks/`.

公共接口的参数名也不能变：

```bash
./scripts/check-interface.sh              # 对比 interface.json
./scripts/check-interface.sh --update     # 确认是有意的破坏性变更后，重写基线
```

文档里的路径引用：

```bash
./scripts/check-doc-pointers.sh
```

Lint 命令：

```bash
nix flake check
statix check .
deadnix --fail .
nixfmt --check $(git ls-files "*.nix")
```

## 🔒 Security Notes

- **Android Licenses**: The Flutter environment attempts to accept Android SDK licenses automatically. If this fails, run `flutter doctor --android-licenses` manually.
- **Nix Config**: This flake sets `allowUnfree = true` and `android_sdk.accept_license = true` for its own nixpkgs instance; no global config changes required.

## 🤝 Contributing

To add a new language:
1. Create a new file in `languages/` following the existing pattern (uses helpers from `common.nix`)
2. Add it to the `lib` outputs in `flake.nix`
3. Add it to the eval list in `flake.nix` and run `./scripts/check.sh`

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Built with [Nix](https://nixos.org/) and [Nix Flakes](https://nixos.wiki/wiki/Flakes)
