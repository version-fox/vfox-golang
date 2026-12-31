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

-- PreUninstall runs a shell command, and a test run does not let a hook run one. So os.execute is replaced before
-- the plugin is loaded, by a function that keeps the command; the E2E tests (tests/e2e) run it for real.
local commands = {}
os.execute = function(command)
    commands[#commands + 1] = command
    return 0
end

local test = require("vfox.test")
local plugin = test.load()

--- The commands PreUninstall runs for a release installed in `path`, on `osType`.
local function run(osType, path)
    RUNTIME.osType = osType
    commands = {}
    plugin:PreUninstall({
        main = { name = "golang", version = "1.24.0", path = path },
        sdkInfo = { golang = { name = "golang", version = "1.24.0", path = path } },
    })
    return commands
end

local cases = 0
local function check(osType, path, expected)
    local got = run(osType, path)
    assert(#got == #expected, osType .. " " .. path .. ": ran " .. #got .. " commands, not " .. #expected)
    for i, command in ipairs(expected) do
        assert(got[i] == command, osType .. " " .. path .. ":\n  expected " .. command .. "\n  got      " .. got[i])
    end
    cases = cases + 1
end

local function chmod(packages, removing)
    local command = "test -d '"
        .. packages
        .. "' && test ! -L '"
        .. packages
        .. "' && chmod -R u+w '"
        .. packages
        .. "' 2>/dev/null"
    if removing then
        command = command
            .. "; for d in "
            .. removing
            .. '*; do test -d "$d" && test ! -L "$d" && chmod -R u+w "$d" 2>/dev/null; done'
    end
    return { command }
end

-- The packages directory of the release being removed, and nothing outside it: a shared VFOX_GOLANG_GOPATH or
-- the ~/go of a linked Go is never named. The test for a link keeps a packages that points at one of those out.
-- The .v-<version>.removing* directories of the same version, left by a failed uninstall, get the same
-- permission, so that vfox can delete them when it tries again.
check(
    "linux",
    "/home/me/.vfox/cache/golang/v-1.24.0/golang-1.24.0",
    chmod(
        "/home/me/.vfox/cache/golang/v-1.24.0/golang-1.24.0/packages",
        "'/home/me/.vfox/cache/golang/.v-1.24.0.removing'"
    )
)
check(
    "darwin",
    "/Users/me/.vfox/cache/golang/v-1.24.0/golang-1.24.0",
    chmod(
        "/Users/me/.vfox/cache/golang/v-1.24.0/golang-1.24.0/packages",
        "'/Users/me/.vfox/cache/golang/.v-1.24.0.removing'"
    )
)

-- A space in the path, and a quote in it, stay one word for the shell, as in PostInstall.
check("linux", "/home/John Doe/.vfox/sdk", chmod("/home/John Doe/.vfox/sdk/packages"))
check("linux", "/home/it's here/sdk", {
    "test -d '/home/it'\\''s here/sdk/packages' && test ! -L '/home/it'\\''s here/sdk/packages' && chmod -R u+w '/home/it'\\''s here/sdk/packages' 2>/dev/null",
})

-- The same in the layout vfox installs into, so the removing directories are named too, still one word
-- for the shell before the glob.
check(
    "linux",
    "/home/it's here/.vfox/cache/golang/v-1.24.0/golang-1.24.0",
    chmod(
        "/home/it'\\''s here/.vfox/cache/golang/v-1.24.0/golang-1.24.0/packages",
        "'/home/it'\\''s here/.vfox/cache/golang/.v-1.24.0.removing'"
    )
)

-- Windows does not have the problem: no command runs there.
check("windows", "C:\\Users\\me\\.vfox\\cache\\golang\\v-1.24.0\\golang-1.24.0", {})

print(cases .. " cases passed")
