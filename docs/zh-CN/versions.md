# 版本与命名

[中文](versions.md) | [English](../versions.md)

## 搜索

`vfox search golang` 会列出 go.dev 为你的平台提供压缩包的所有版本，当前稳定版排在最前面。

```
Available versions:
 - 1.27.3 (stable)
 - 1.26.10 (stable)
 - 1.27.2
 - 1.27.1
 - 1.27.0
 ...
```

`(stable)` 标记 go.dev 支持的两个系列各自的最新版本。历史版本没有标注，其中也包括以前的候选版本和 beta 版本（`1.27rc3`、`1.5beta2`）。

**未发布。** go.dev 的“Unstable version”一节里的候选版本和 beta 版本排在稳定版之后、历史版本之前。用完整版本名即可安装。`latest` 仍选择最新的稳定版。

vfox 会把这个列表缓存 12 小时（`vfox config --list` 里的 `cache.availableHookDuration`），文件是 `~/.vfox` 下的 `plugin/golang/.available.cache`，所以最近几个小时发布的版本可能还不在里面。`vfox install` 自己去问 go.dev，所以照样能找到。删除这个文件，`vfox search` 就会重新去问。

## 命名

版本就是 go.dev 上的版本名去掉前面的 `go`，要写完整：

| 你写 | 你得到 |
| --- | --- |
| `latest` | 最新版，也就是 `vfox search golang` 列出的第一个 |
| `1.24.0` | Go 1.24.0 |
| `1.20` | Go 1.20：1.21 之前，每个系列的第一个版本没有补丁号，不存在 `1.20.0` |
| `1.21.0` | Go 1.21.0：从 1.21 起，第一个版本也有补丁号 |
| `1.27rc3` | 一个候选版本 |
| `1.5beta2` | 一个 beta 版本 |

插件把你写的和列表里的名字逐个字符比较。`1.24` 和 `1` 一个也匹配不上，go.dev 从未发布过的版本（`1.99.99`）也一样。这时 `vfox install` 会以 `No Go release found for "1.24" on linux/amd64` 停下，什么也不装。0.4.1 及之前的版本把这当成成功：它们打印 `Install golang@ success!` 并以 0 退出。不写版本的 `vfox install golang` 会以 `install requires specifying a version for golang` 退出。

## 安装

```bash
vfox install golang@1.24.0
```

vfox 从 go.dev 下载压缩包，或者从 [`VFOX_GOLANG_MIRROR`](mirror.md) 指定的镜像下载，并按 go.dev 列出的校验和校验（SHA-256，以及 1.2.2–1.5.2 和 1.6beta1 等早期归档版本的 SHA-1）。输出里能看到摘要：

```
Verifying checksum dea9ca38a0b852a74e81c26134671af7c0fbe65d81b0dc1c5bfe22cf7d4c8858...
Unpacking ~/.vfox/cache/golang/go1.24.0.linux-amd64.tar.gz...
Install golang@1.24.0 success!
```

文件对不上时，安装会以 `Checksum error` 失败，见[问题排查](troubleshooting.md#提示)。这个版本会解压到 `~/.vfox/cache/golang/v-1.24.0/golang-1.24.0`，插件会在里面创建 `packages/bin` 目录。

## 使用

```bash
vfox use --global golang@1.24.0
vfox current golang
```

`vfox use` 还可以带 `--project` 和 `--session`，分别只对一个项目或一个 Shell 生效，见 vfox 的[核心命令](https://vfox.dev/zh-hans/usage/core-commands.html)。选中的版本会链接为 `~/.vfox/sdks/golang`，它就是 `GOROOT`，见 [GOPATH 与环境变量](gopath.md)。`go` 会出现在已经挂载了 vfox 的 Shell 的 `PATH` 里，见 vfox 的[快速入门](https://vfox.dev/zh-hans/guides/quick-start.html)。

`vfox list golang` 会列出已安装的版本，并标出当前的这个。一个也没装时，它会打印 `no available version`。

## 项目版本文件

`goenv local 1.25.5` 会在项目里写入 `.go-version` 文件。vfox 进入该目录时会读取它的第一行，所以用 goenv 固定版本的项目在 vfox 里会选中同一个 Go。可以在前面加 `go`（`go1.25.5`）。文件里的文字选中什么，取决于 `legacyVersionFile.strategy`：

| 策略 | `.go-version` 里的一行会选中什么 |
| --- | --- |
| `specified`（默认） | 文字本身就是版本。已安装的完整版本（如 `1.25.5`）会选中它；部分版本什么也不选。不发网络请求 |
| `latest_installed` | 已安装版本中以前缀开头的最新一个，按数字比较：`1.25` 会选 `1.25.10` 而不是 `1.25.9`。完整版本按原样使用。有已安装版本匹配时不请求索引 |
| `latest_available` | 完整版本按原样使用；前缀会选 go.dev 列出的最新匹配版本，请求失败时回退到已安装的最新匹配版本 |

UTF-8 字节顺序标记、Windows PowerShell 5.1 写出的 UTF-16 文件和 CRLF 换行都能正确读取。空文件或 `system` 什么也不选。两个文件同时存在时以 `.vfox.toml` 为准。

## 卸载

```bash
vfox uninstall golang@1.24.0
```

版本按 `vfox list golang` 显示的写法来写。

## 已经装好的 Go

如果别的工具已经在这台机器上装了 Go，直接认领它，比再下载一份更省事：

```bash
vfox link --detect golang
```

`Detect` 会查找 mise、asdf、goenv、gvm、Homebrew、官方安装包、系统包管理器和 Scoop 装好的 Go，以及 `GOROOT` 当前指向的 Go，选中后注册给 vfox。整个过程不下载、不复制：版本留在原地，vfox 只链接过去，`vfox doctor` 也会继续照看它。之后照常用 `vfox use` 选用它。需要 vfox 1.1.0 或更高版本，`vfox link` 从那里开始才有。

未发布：在 Linux 上，插件会在 `/home/linuxbrew/.linuxbrew`、`~/.linuxbrew` 和 `HOMEBREW_PREFIX` 指定的前缀下查找 `Cellar/go`。它会链接到具体版本的 `libexec` 目录。

没被找到的目录可以手工认领，版本按 `vfox list golang` 显示的写法来写：

```bash
vfox link golang@1.23.1 /path/to/goroot
```

这个目录必须是 `GOROOT`：里面有 `bin/go`，还有写明版本名的 `VERSION` 文件。

未发布：`vfox link --detect golang` 现在能识别 `VERSION` 中带有发行版构建信息的 Go。例如，Rocky Linux 的 `go1.27.5 (Red Hat 1.27.5-1.el9_9)` 会列为 `1.27.5`。0.4.3 会跳过这个安装目录。

## 平台

插件列出的是 go.dev 为 vfox 所在平台提供压缩包的版本：Linux、macOS 和 Windows。早于某个平台的第一个版本的，不会列出。2026-11-04 那天，`vfox search golang` 列出的数量：

| 平台 | 列出的版本数 |
| --- | --- |
| Linux amd64 | 368 |
| Linux 386 | 368 |
| Windows amd64 | 368 |
| macOS amd64 | 355 |
| Linux s390x | 327 |
| Linux ppc64le | 326 |
| Linux arm64 | 312 |
| macOS arm64 | 187 |
| Windows arm64 | 168 |
| Linux riscv64 | 103 |
| Linux loong64 | 103 |

E2E 测试（[e2e.md](e2e.md)）在 Linux amd64 和 arm64 上用容器运行，在 Windows amd64 和 arm64 上直接在机器上运行。
