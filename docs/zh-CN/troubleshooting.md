# 问题排查

[中文](troubleshooting.md) | [English](../troubleshooting.md)

## 提示

| 你看到的 | 含义 |
| --- | --- |
| `install requires specifying a version for golang` | 执行了不带版本的 `vfox install golang`。照 `vfox search golang` 列出的写法写一个版本。 |
| `Go 1.20.14 needs glibc.`（未发布） | Go 1.20 及更早版本的 Linux 压缩包需要 glibc 加载器。在 Alpine 上，请安装 `gcompat` 软件包，或使用 Go 1.21 及更新版本。旧版插件可能会提示安装成功，但运行 `go` 时，即使 `bin/go` 存在，也会报 `no such file or directory`。 |
| `No Go release found for "1.24" on linux/amd64. ...` | 你写的版本不是列表里的任何一个版本。`1.24` 和 `1` 都不是版本，go.dev 从未发布过的版本也不是。请写完整的版本，见[命名](versions.md#命名)。0.4.1 及之前的版本在这里会打印 `Install golang@ success!`，却什么也没装。 |
| `plugin [PreInstall] method error: cannot list the Go releases: Get "https://go.dev/dl/?mode=json": ...` | 插件连不上 go.dev。`[Available]` 的同样报错来自 `vfox search`。镜像在这里帮不上忙，因为版本列表始终来自 go.dev。如果提示以 `(after 3 attempts)` 结尾，说明插件请求了三次，go.dev 一次也没有应答。见[网络](#网络)和[请求很慢或者失败](#请求很慢或者失败)。0.4.1 及之前的版本，提示以 `paring release info failed.` 开头。 |
| `cannot list the Go releases: https://go.dev/dl/?mode=json answered with status 503` | go.dev 有回应，但状态不是 200。状态为 500 及以上时会再请求，三次的回应都是这样时，提示以 `(after 3 attempts)` 结尾；其他状态，例如 404，则直接结束。过一会儿再试。0.4.1 及之前的版本没有写出状态，而是以 `cannot perform concat operation between string and nil` 失败。 |
| `failed to download golang@1.24.1 file, err:Get "<地址>": ...` | 无法从 `<地址>` 下载压缩包。用了 [`VFOX_GOLANG_MIRROR`](mirror.md) 时，地址以镜像开头；如果写成 `...golanggo1.24.1...`，说明镜像末尾少了 `/`。 |
| `Checksum error, file: ...` | 收到的文件与 go.dev 列出的校验和不符（SHA-256，以及 1.2.2–1.5.2 和 1.6beta1 等早期归档版本的 SHA-1）。镜像或代理给了别的东西，或者下载损坏了。重新安装，并试试不用镜像。 |
| `plugin named golang already exists` | 插件已经添加过，又执行了 `vfox add golang`，见[从源码安装](install-from-source.md#已经添加过-golang-时)。 |
| `no available version` | 没有安装任何版本时执行 `vfox list golang`。 |
| `go: command not found` | vfox 没有挂载到 Shell，见它的[快速入门](https://vfox.dev/zh-hans/guides/quick-start.html)；或者没有选中任何版本，执行 `vfox use --global golang@<版本>`。 |

## 网络

插件向 `https://go.dev/dl/` 要版本列表和校验和，并从 `go.dev` 或者[镜像](mirror.md)下载压缩包。要让 vfox 的请求（包括插件的）经过代理：

```bash
vfox config proxy.url http://127.0.0.1:7890
vfox config proxy.enable true
```

`vfox config --list` 会显示这些设置，`vfox config proxy.enable false` 再把代理关掉。连不上的代理，上面那些提示里会写出它的名字（`proxyconnect tcp: dial tcp 127.0.0.1:7890: connect: connection refused`）。

### 请求很慢或者失败

向 go.dev 发出的请求失败，或者 go.dev 回应服务器错误（状态为 500 及以上）时，插件会再请求一次，一共最多三次，一次紧接着一次。其他状态，例如 404，就是 go.dev 的回答，不会再请求。

vfox 会在 TLS 握手超过 10 秒时以 `net/http: TLS handshake timeout` 结束它，它的 http 模块也不会重试。只有第一次很慢的连接，例如经过一个第一次连接 go.dev 很慢的代理，过去会让 `vfox install golang@1.27.3` 停在这里，而同一条命令第二次运行就通过了。现在第二次尝试由插件自己来做，`vfox install` 会继续下去。0.4.1 及之前的版本对每个请求只发一次，所以要重新运行命令。

三次都失败时，提示是最后一次的失败，后面跟着 `(after 3 attempts)`。如果每次都等满握手的时间，这要花大约 30 秒。这时 go.dev，或者它前面的代理，是连不上而不只是慢：代理的设置见上面的“网络”。在同一个 shell 里，下面的命令会显示 go.dev 回应的状态和 TLS 握手花的时间：

```bash
curl -sS -o /dev/null -w '%{http_code}, TLS handshake done after %{time_appconnect}s\n' 'https://go.dev/dl/?mode=json'
```

## `vfox search` 显示的是旧列表

vfox 会把 `vfox search golang` 的结果缓存 12 小时。`vfox install` 不用这份列表，列表里没有的版本它也找得到。要刷新列表，删除 `~/.vfox`（或者 `VFOX_HOME`）下的 `plugin/golang/.available.cache`。

## Go 在哪里

| 什么 | 在哪里 |
| --- | --- |
| 一个版本 | `~/.vfox/cache/golang/v-1.24.0/golang-1.24.0` |
| 选中的版本 | `~/.vfox/sdks/golang`，是指向上面那个目录的链接，也是 `GOROOT` |
| 版本的包和命令 | 用 `go env GOPATH` 查看所选 Go 的[工作目录](gopath.md)，命令放在其中的 `bin` 目录下 |
| 插件 | `~/.vfox/plugin/golang` |

`VFOX_HOME` 会移动 `plugin` 和 `cache`，也就是插件和各个版本。`sdks`（选中版本的链接所在）仍然在 `~/.vfox`，`config.yaml` 和 `tmp` 也是（vfox 1.0.13）。`VFOX_HOME` 指向的目录要在 `vfox add` 之前就存在。路径里有空格没有关系。0.4.1 及之前的版本遇到空格，会把 `packages/bin` 目录创建在错误的位置。在 Windows 上，这要 vfox 1.0.13 及以后才成立，见[已知缺陷](development.md#已知缺陷)。

想看 vfox 对 hook 做了什么，以及它吞掉的错误，用 `vfox --debug` 运行：

```bash
vfox --debug install golang@1.24.0
```

## 别的 Go 排在前面

`vfox use` 之后 `go version` 报的不是 vfox 选中的版本，或者 `go` 根本不是 vfox 的：`PATH` 里有另一个可执行文件排在前面，可能是 mise 或 asdf 的 shim、Homebrew 的 Go，或者系统装的 Go。`vfox doctor` 会指出是哪个可执行文件，以及插件针对它的建议。把 vfox 放在 `PATH` 的最前面。如果想继续用原来装的 Go，可以用 [`vfox link --detect golang`](versions.md#已经装好的-go) 认领它。认领后 vfox 就能用这份 Go，`PATH` 的顺序仍然不变。

同一个 shell 里同时开着两个版本管理器时，让其中一个管 Go 就好。vfox 和 mise 这类管理器都会设置 `GOROOT`：最后激活的那个赢得这个变量，而 `PATH` 的顺序决定跑的是哪个 `go`，拿着别家 `GOROOT` 的 `go` 编译会出错。mise 还会自己读 `go.mod`、`go.work` 里的 toolchain 行和 `.go-version` 文件，两家可能对一个项目该用哪个 Go 各执一词。
