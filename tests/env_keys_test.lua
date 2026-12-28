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
io.open = function(path)
    if files[path] then
        return { close = function() end }
    end
end

local function check(osType, value, expected, bins)
    RUNTIME.osType = osType
    env.VFOX_GOLANG_GOPATH = value
    local paths, gopath, goroot = {}, nil, nil
    for _, item in ipairs(plugin:EnvKeys({ path = "/sdk/go" })) do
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
    assert(goroot == "/sdk/go")
    assert(paths[1] == "/sdk/go/bin")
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

-- A linked Go may be read-only. Keep the SDK on PATH and put packages under the user's home.
files["/sdk/go/packages/bin"] = nil
check("linux", nil, "/home/me/go", { "/home/me/go/bin" })
env.HOME = "/home/me/"
check("darwin", "", "/home/me/go", { "/home/me/go/bin" })
check("linux", "/custom", "/custom", { "/custom/bin" })
env.HOME = ""
check("linux", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" })

check("windows", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" })
files["/sdk/go/bin/go"] = nil
files["/sdk/go/bin/go.exe"] = true
check("windows", nil, "C:\\Users\\Me/go", { "C:\\Users\\Me/go/bin" })
env.USERPROFILE = nil
check("windows", nil, "/sdk/go/packages", { "/sdk/go/packages/bin" })
