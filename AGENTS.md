# DevShell flake

## 入口

```bash
./scripts/check.sh               # nix flake check（含 lint）+ 接口 + 文档指针 + new / init 冒烟
nix run .#new -- <lang> <dir>    # 最小骨架：flake.nix + .envrc + .gitignore
nix run github:zz0-0/devshell#init -- <lang>   # 在当前项目补齐环境文件，保留已有配置
```

## 接口

`lib.<system>.<lang>`、`apps.<system>.new` 和 `apps.<system>.init` 是公共接口。改名、改签名都属于破坏性变更。

项目通过 `github:zz0-0/devshell` 消费这个 flake，不能让项目指向本地路径。

## 注意

这个仓库没有 CI。push 前由 `.githooks/pre-push` 跑上面这条；新 clone 先跑 `./scripts/setup.sh`。

这是环境库，不是项目脚手架：`new` 和 `init` 只写最小环境声明，不生成项目 convention。
