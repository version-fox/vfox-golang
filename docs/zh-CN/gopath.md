# GOPATH 与环境变量

[中文](gopath.md) | [English](../gopath.md)

## 插件设置了什么

用插件安装 Go 并用 `vfox use --global` 选中后，vfox 会把 `~/.vfox/sdks/golang` 链接到所选版本。

| 变量 | 值 |
| --- | --- |
| `GOROOT` | `~/.vfox/sdks/golang` |
| `GOPATH` | `~/.vfox/sdks/golang/packages` |
| `PATH` | `~/.vfox/sdks/golang/bin`，后面是 `~/.vfox/sdks/golang/packages/bin` |

`GOPATH` 在版本目录里面，所以每个版本有各自的包和各自安装的命令，卸载一个版本时它们也一起被删掉。`go install` 会把命令放进 `packages/bin`，它在 `PATH` 里，所以 Shell 可以直接按名字找到。插件在安装版本时就创建这个目录，所以 `PATH` 里的这一项一开始就存在。

Go 把模块缓存写在 `packages` 下面，目录是只读的。在 Linux 和 macOS 上，插件会在卸载前给该版本自己的 `packages` 加上所有者的写权限，这样整个版本都能删掉。共享的 `VFOX_GOLANG_GOPATH` 和链接接入的 Go 的 `~/go` 不会被改动。同一个版本的 `.v-<version>.removing` 目录也会得到同样的处理，它是这个修复之前卸载失败时留下的。如果只剩下这个残余目录，插件不会被调用：对报错里写出的那个目录运行 `chmod -R u+w`，然后再卸载一次。

```
$ go env GOROOT GOPATH
/home/me/.vfox/sdks/golang
/home/me/.vfox/sdks/golang/packages
```

## 用 vfox link 接入已有的 Go

像 `/usr/local/go` 这样的系统安装目录可能是只读的。对于 vfox 记录为链接的 Go，插件会把 `GOPATH` 设为 `$HOME/go`（Windows 上为 `%USERPROFILE%/go`），并把其中的 `bin` 目录加到 `PATH`。这样 Go 下载模块和安装命令时就不需要写入安装目录。

插件检查的是所选版本的安装记录。如果用 `vfox migrate` 移动过 SDK 或设置了 `storage.sdkPath`，插件会到配置的目录里查找。即使 vfox 在切换全局链接前就为 Windows 注册表准备环境变量，也能选对工作目录。没有可读的链接记录或未设置主目录变量时，插件仍使用版本目录里的 `packages`。旧版插件安装的 Go 即使还没有 `packages/bin`，也会保留各自的工作目录。

## 所有版本共用一个 GOPATH

想在换版本时保留包和命令，就在**激活 vfox 之前**设置 `VFOX_GOLANG_GOPATH`，写在 Shell 配置文件里激活它的那一行上面：

```bash
export VFOX_GOLANG_GOPATH="$HOME/go"
```

在 PowerShell 里，激活之前设置 `$env:VFOX_GOLANG_GOPATH = "$HOME\go"`。这个变量会覆盖上述两种默认设置。下表以插件安装的版本为例。

| `VFOX_GOLANG_GOPATH` | `GOPATH` | 加进 `PATH`，排在版本的 `bin` 之后 |
| --- | --- | --- |
| 没有设置，或者为空 | `~/.vfox/sdks/golang/packages` | `~/.vfox/sdks/golang/packages/bin` |
| `/home/me/go` | `/home/me/go` | `/home/me/go/bin` |
| `/home/me/go:/opt/go` | `/home/me/go:/opt/go` | `/home/me/go/bin`，然后是 `/opt/go/bin` |

多个路径用 `:` 分隔，Windows 上用 `;`。路径末尾的 `/` 或 `\` 不会带进它的 `bin` 条目。`GOROOT` 仍然跟着版本走。

`go install` 构建的结果，Go 放在第一个路径里。某个版本的 `GOPATH` 里已有的包不会被移到新的位置，Go 会按需创建目录。取消设置这个变量，`GOPATH` 就会恢复所选 Go 的默认设置。

## 不继承环境里的 GOPATH

在 vfox 已经为之前的版本设置过 `GOPATH` 的 Shell 里，对另一个版本执行 `vfox use` 会替换它。如果插件取环境里现成的 `GOPATH`，新版本就会沿用旧版本的 packages 目录。你自己导出的 `GOPATH`，在使用这个插件时不起作用，请改用 `VFOX_GOLANG_GOPATH`。
