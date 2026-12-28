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

local test = require("vfox.test")
local plugin = test.load()

-- Give EnvKeys a controlled home, a previous GOPATH and the files present in the selected Go.
local env = { GOPATH = "/previous/sdk/packages", HOME = "/home/me", USERPROFILE = "C:\\Users\\Me" }
os.getenv = function(name)
    return env[name]
end
local files = {}
local receipt = "/shared root/cache/golang/v-linked/.vfox-receipt.json"
RUNTIME.pluginDirPath = "/shared root/plugin/golang"
io.open = function(path)
    if files[path] then
        return {
            read = function()
                return files[path]
            end,
            close = function() end,
        }
    end
end

local function check(osType, value, expected, bins, version, root)
    RUNTIME.osType = osType
    env.VFOX_GOLANG_GOPATH = value
    local paths, gopath, goroot = {}, nil, nil
    root = root or "/sdk/go"
    local main = version and { name = "golang", version = version, path = root }
    for _, item in ipairs(plugin:EnvKeys({ path = root, main = main })) do
        if item.key == "PATH" then
            paths[#paths + 1] = item.value
        end
        if item.key == "GOPATH" then
            gopath = item.value
        end
        if item.key == "GOROOT" then
            goroot = item.value
        end
    end
    assert(gopath == expected, tostring(gopath))
    assert(goroot == root)
    assert(paths[1] == root .. "/bin")
    assert(#paths == #bins + 1)
    for i, bin in ipairs(bins) do
        assert(paths[i + 1] == bin, paths[i + 1])
    end
end

-- An empty link target must not add the user's bin directory. Its commands could make vfox accept the link.
check("linux", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" })

-- PostInstall creates packages/bin for releases installed by the plugin.
files["/sdk/go/bin/go"] = true
files["/sdk/go/packages/bin"] = true
check("linux", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" })
check("linux", "", "/sdk/go/packages", { "/sdk/go/packages/bin" })
-- One path, or several: the separator is the one of the platform, and each bin directory is on the PATH.
check("linux", "/shared/go", "/shared/go", { "/shared/go/bin" })
check("linux", "/shared/go:/other/go", "/shared/go:/other/go", { "/shared/go/bin", "/other/go/bin" })
check("windows", "C:\\Go Work;D:\\Go", "C:\\Go Work;D:\\Go", { "C:\\Go Work/bin", "D:\\Go/bin" })
-- A slash at the end of a path does not double in the bin directory.
check("linux", "/shared/go/", "/shared/go/", { "/shared/go/bin" })
check("windows", "D:\\Go\\", "D:\\Go\\", { "D:\\Go/bin" })

-- A release without packages/bin still owns its GOPATH, even before the first go install.
files["/sdk/go/packages/bin"] = nil
check("linux", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" }, "1.24.0")

-- A linked Go may be read-only. Keep the SDK on PATH and put packages under the user's home.
files[receipt] = '{"origin":"linked"}'
check("linux", nil, "/home/me/go", { "/home/me/go/bin" }, "linked")
-- A user setting overrides shared storage. Ignore a stale receipt at the old location.
files["/shared root/config.yaml"] = "storage:\n    sdkPath: /shared SDKs\n"
check("linux", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" }, "linked")
files["/shared SDKs/golang/v-linked/.vfox-receipt.json"] = files[receipt]
check("linux", nil, "/home/me/go", { "/home/me/go/bin" }, "linked")
files["/home/me/.vfox/config.yaml"] = "storage:\n  sdkPath: '/my SDKs/' # local\n"
check("linux", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" }, "linked")
files["/my SDKs/golang/v-linked/.vfox-receipt.json"] = files[receipt]
check("linux", nil, "/home/me/go", { "/home/me/go/bin" }, "linked")
files["/home/me/.vfox/config.yaml"] = 'storage:\n  sdkPath: ""\nother:\n  sdkPath: /ignore\n'
check("linux", nil, "/home/me/go", { "/home/me/go/bin" }, "linked")
files["/home/me/.vfox/config.yaml"] = nil
files["/shared root/config.yaml"] = nil

-- Empty settings use the default cache. Quoted strings that look like null are paths.
local config = "/home/me/.vfox/config.yaml"
for _, value in ipairs({ "null", "Null", "NULL", "~", "  # not set", "null # unset", "''" }) do
    files[config] = "storage:\n  sdkPath: " .. value .. "\n"
    check("linux", nil, "/home/me/go", { "/home/me/go/bin" }, "linked")
end

-- Use a version with no receipt in the default cache, so falling back cannot pass the test.
for _, pair in ipairs({
    { "'/Sam''s tools'", "/Sam's tools" },
    { [['/path/sdks' # Bob's disk]], "/path/sdks" },
    { [["/path/sdks" # the "big" disk]], "/path/sdks" },
    { [['/Bob''s #1' # Bob's disk]], "/Bob's #1" },
    { [["/a \"quoted\" #1" # the "big" disk]], '/a "quoted" #1' },
    { [["D:\\SDKs\\" # "current"]], "D:/SDKs" },
    { "/my tools # local", "/my tools" },
    { '"null"', "null" },
    { [["/tools \U0001F680abc"]], "/tools 🚀abc" },
    { [["/\u76EE\u5F55"]], "/目录" },
    { [["/caf\xE9\U00000041"]], "/caféA" },
    { [["D:\\Users\\U0001F680"]], "D:/Users/U0001F680" },
}) do
    local path = pair[2] .. "/golang/v-custom/.vfox-receipt.json"
    files[config] = "storage:\n  sdkPath: " .. pair[1] .. "\n"
    files[path] = files[receipt]
    check("linux", nil, "/home/me/go", { "/home/me/go/bin" }, "custom")
    files[path] = nil
end
files[config] = nil

env.HOME = "/home/me/"
check("darwin", "", "/home/me/go", { "/home/me/go/bin" }, "linked")
check("linux", "/custom", "/custom", { "/custom/bin" }, "linked")
env.HOME = ""
check("linux", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" }, "linked")

-- vfox asks for the Windows registry environment before moving the global link.
local root = "C:\\Users\\Me\\.vfox\\sdks\\golang"
local packages = root .. "/packages"
RUNTIME.pluginDirPath = "D:\\shared root\\plugin\\golang"
local windowsReceipt = "D:/shared root/cache/golang/v-linked/.vfox-receipt.json"
files["D:/shared root/cache/golang/v-1.24.0/.vfox-receipt.json"] = '{"origin":"installed"}'
files[windowsReceipt] = '{"origin":"linked"}'
check("windows", nil, "C:\\Users\\Me/go", { "C:\\Users\\Me/go/bin" }, "linked", root)
-- The global link may not exist yet on a first use, including in an older vfox home.
local legacy = "C:\\Users\\Me\\.version-fox\\sdks\\golang"
check("windows", nil, "C:\\Users\\Me/go", { "C:\\Users\\Me/go/bin" }, "linked", legacy)
files["C:/Users/Me/.version-fox/config.yaml"] = "storage:\r\n    sdkPath: D:\\My SDKs\r\n"
files["D:/My SDKs/golang/v-moved/.vfox-receipt.json"] = files[windowsReceipt]
check("windows", nil, "C:\\Users\\Me/go", { "C:\\Users\\Me/go/bin" }, "moved", legacy)
files["C:/Users/Me/.version-fox/config.yaml"] = 'storage:\n  sdkPath: "D:\\\\My SDKs"\n'
check("windows", nil, "C:\\Users\\Me/go", { "C:\\Users\\Me/go/bin" }, "moved", legacy)
files["C:/Users/Me/.version-fox/config.yaml"] = nil

files[root .. "/bin/go.exe"] = true
check("windows", nil, packages, { packages .. "/bin" }, "1.24.0", root)
files[packages .. "/bin"] = true
check("windows", nil, "C:\\Users\\Me/go", { "C:\\Users\\Me/go/bin" }, "linked", root)
check("windows", nil, packages, { packages .. "/bin" }, "1.24.0", root)

-- Checking a replacement for an existing link must still reject an empty target.
check("windows", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" }, "linked")
files[windowsReceipt] = "bad receipt"
check("windows", nil, packages, { packages .. "/bin" }, "linked", root)
files[windowsReceipt] = '{"origin":"linked"}'
env.USERPROFILE = nil
check("windows", nil, packages, { packages .. "/bin" }, "linked", root)
