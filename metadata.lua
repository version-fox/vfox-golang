-- Copyright 2026 Han Li and contributors
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--   http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.

--- !!! DO NOT EDIT OR RENAME !!!
PLUGIN = {}

--- !!! MUST BE SET !!!
--- Plugin name
PLUGIN.name = "golang"
--- Plugin version
PLUGIN.version = "0.4.3"
--- Plugin homepage
PLUGIN.homepage = "https://github.com/version-fox/vfox-golang"
--- Plugin license, please choose a correct license according to your needs.
PLUGIN.license = "Apache 2.0"
--- Plugin description
PLUGIN.description = "Golang plugin, https://go.dev/dl/"

--- !!! OPTIONAL !!!
--[[
NOTE:
    Minimum compatible vfox version.
    If the plugin is not compatible with the current vfox version,
    vfox will not load the plugin and prompt the user to upgrade vfox.
 --]]
PLUGIN.minRuntimeVersion = "0.4.0"
--- .go-version is written by goenv (goenv local <version>). The plugin reads it
--- when vfox changes into a project directory.
PLUGIN.legacyFilenames = {
    ".go-version",
}
--[[
NOTE:
    If configured, vfox will check for updates to the plugin at this address,
    otherwise it will check for updates at the global registry.

    If you want use the global registry to distribute your plugin, you can remove this field.

    If you develop a plugin based on the template, which will automatically generate a manifest file by CI,
    you can set this address to the manifest file address, so that the plugin can be updated automatically.

 --]]
PLUGIN.manifestUrl = "https://github.com/version-fox/vfox-golang/releases/download/manifest/manifest.json"
--[[
NOTE:
    Hints shown by `vfox use` and `vfox doctor` when a command of this SDK
    (go, gofmt, ...) is shadowed by another executable earlier in PATH.
    Each entry matches part of the shadowing executable's path
    (case-insensitive) and explains how to hand `go` back to vfox or adopt
    the other installation instead. Detecting the shadowing itself is done
    by vfox; the plugin only explains the usual culprits.
    Optional: older vfox versions ignore this field.
 --]]
PLUGIN.shadowHints = {
    {
        match = "mise",
        message = "mise's Go comes first. Put vfox first in PATH. To keep using mise's Go, adopt it with `vfox link --detect golang`. To remove all Go versions installed by mise, use `mise uninstall --all go`.",
    },
    {
        match = "asdf",
        message = "An asdf shim comes first. Put vfox first in PATH. To keep using asdf's Go, adopt it with `vfox link --detect golang`. To remove the shim, run `asdf uninstall golang <version>` for each installed version.",
    },
    {
        match = "homebrew",
        message = "Homebrew's Go comes first. `brew uninstall go` hands `go` back to vfox; `vfox link --detect golang` adopts Homebrew's Go instead.",
    },
    {
        match = "/usr/local/bin",
        message = "Another Go in /usr/local/bin (Homebrew on Intel, or a manual symlink) comes first. Put vfox first in PATH. To keep using that installation, link it with `vfox link golang@<version> <path>`, using the Go root directory as the path.",
    },
    {
        match = "/usr/local/go",
        message = "The official Go in /usr/local/go comes first. Remove it, or adopt it with `vfox link --detect golang`.",
    },
    {
        match = "/usr/bin",
        message = "The system package manager's Go comes first. Remove the system golang package, or adopt it with `vfox link --detect golang`.",
    },
    {
        match = "goenv",
        message = "goenv's Go comes first. `goenv uninstall <version>` hands `go` back to vfox; `vfox link --detect golang` adopts goenv's Go instead.",
    },
    {
        match = "gvm",
        message = "gvm's Go comes first. `gvm uninstall <version>` hands `go` back to vfox; `vfox link --detect golang` adopts gvm's Go instead.",
    },
    {
        match = "snap",
        message = "snap's Go comes first. `snap remove go` hands `go` back to vfox; `vfox link --detect golang` adopts snap's Go instead.",
    },
    {
        match = "scoop",
        message = "Scoop's Go comes first. `scoop uninstall go` hands `go` back to vfox; `vfox link --detect golang` adopts Scoop's Go instead.",
    },
    {
        match = "chocolatey",
        message = "Chocolatey's Go comes first. `choco uninstall golang` hands `go` back to vfox; `vfox link --detect golang` adopts it instead.",
    },
    {
        match = "program files",
        message = "A machine-wide Go under Program Files comes first. Uninstall it, or adopt it with `vfox link --detect golang`.",
    },
}
-- Some things that need user to be attention!
PLUGIN.notes = {}
