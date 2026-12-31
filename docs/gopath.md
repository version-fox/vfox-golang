# GOPATH and the environment

[中文](zh-CN/gopath.md) | [English](gopath.md)

## What the plugin sets

When you select a plugin-installed release with `vfox use --global`, vfox points `~/.vfox/sdks/golang` at that release.

| Variable | Value |
| --- | --- |
| `GOROOT` | `~/.vfox/sdks/golang` |
| `GOPATH` | `~/.vfox/sdks/golang/packages` |
| `PATH` | `~/.vfox/sdks/golang/bin`, followed by `~/.vfox/sdks/golang/packages/bin` |

The `GOPATH` is inside the release, so every release keeps its own packages and its own installed commands, and a release that is uninstalled takes them along. `go install` puts a command in `packages/bin`, which is on the `PATH`, so the shell finds it by its name. The plugin creates that directory when it installs the release, so the entry on the `PATH` exists from the start.

Go writes its module cache below `packages` with read-only folders. On Linux and macOS the plugin gives the owner write permission below the release's own `packages` just before uninstalling it, so the whole release can be deleted. A shared `VFOX_GOLANG_GOPATH` and the `~/go` of a linked Go are not touched. It does the same for a `.v-<version>.removing` directory of the same version, left behind by an uninstall that failed before this fix. If only that leftover remains, the plugin is not called for it: run `chmod -R u+w` on the directory named in the error, then uninstall again.

```
$ go env GOROOT GOPATH
/home/me/.vfox/sdks/golang
/home/me/.vfox/sdks/golang/packages
```

## An existing Go adopted with vfox link

A system installation such as `/usr/local/go` may be read-only. For an SDK that vfox records as linked, the plugin sets `GOPATH` to `$HOME/go` (`%USERPROFILE%/go` on Windows) and puts its `bin` directory on `PATH`. Go can then download modules and install commands without writing to the installation.

The plugin checks the installation receipt of the requested version. If you moved your SDKs with `vfox migrate` or set `storage.sdkPath`, it looks in the configured directory. This also works when vfox prepares the Windows registry environment before moving the global link. If there is no readable link receipt or no home directory variable, the plugin keeps the release's `packages` directory. Older plugin installs keep that directory even if `packages/bin` has not been created yet.

## One GOPATH for all releases

To keep the packages and the commands when you change the release, set `VFOX_GOLANG_GOPATH` **before vfox is activated**, in the profile of your shell above the line that activates it:

```bash
export VFOX_GOLANG_GOPATH="$HOME/go"
```

On PowerShell, set `$env:VFOX_GOLANG_GOPATH = "$HOME\go"` before activation. The variable overrides either default. This table shows the paths for a plugin-installed release.

| `VFOX_GOLANG_GOPATH` | `GOPATH` | Added to the `PATH`, after `bin` of the release |
| --- | --- | --- |
| not set, or empty | `~/.vfox/sdks/golang/packages` | `~/.vfox/sdks/golang/packages/bin` |
| `/home/me/go` | `/home/me/go` | `/home/me/go/bin` |
| `/home/me/go:/opt/go` | `/home/me/go:/opt/go` | `/home/me/go/bin`, then `/opt/go/bin` |

Several paths are separated by `:`, on Windows by `;`. A `/` or `\` at the end of a path is left out of its `bin` entry. `GOROOT` stays with the release.

Go puts what `go install` builds in the first path. Packages that are in the `GOPATH` of a release are not moved to the new one, and Go creates the directories as it needs them. Unset the variable and the `GOPATH` returns to the default for the selected Go.

## A GOPATH of the environment is not inherited

`vfox use` of another release replaces `GOPATH` in a shell where vfox has already set it for the release before. If the plugin took the `GOPATH` it finds in the environment, the new release would keep the packages directory of the old one. A `GOPATH` that you export yourself has no effect while the plugin is in use. Use `VFOX_GOLANG_GOPATH` for it.
