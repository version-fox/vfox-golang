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

-- Detect finds the Go installations that are already on the machine, for
-- `vfox link --detect golang`. The test VM disables io.popen, so every
-- directory listing comes from the stub below; only the VERSION files are
-- real fixtures under tests/fixtures/detect, read through
-- RUNTIME.pluginDirPath so the test runs from any directory.

local test = require("vfox.test")
local plugin = test.load()

if plugin.Detect == nil then
    -- A vfox without `vfox link` never loads hooks/detect.lua, so there is
    -- nothing to call. The Test Plugin workflow pins a vfox that has it.
    print("SKIP: the Detect hook needs vfox 1.1.0 or later")
    return
end

local FIX = (RUNTIME.pluginDirPath:gsub("\\", "/")) .. "/tests/fixtures/detect"
local fakeChildren = {
    [FIX .. "/mise/installs/go"] = {
        "1",
        "1.21",
        "latest",
        "1.21.5",
        "1.28rc1",
        "1.20",
        "1.19",
        "broken-noversion",
        "broken-nobinary",
        "broken-version",
    },
    [FIX .. "/mise/installs/go/1/bin"] = { "go" },
    [FIX .. "/mise/installs/go/1.21/bin"] = { "go" },
    [FIX .. "/mise/installs/go/latest/bin"] = { "go" },
    [FIX .. "/mise/installs/go/1.21.5/bin"] = { "go" },
    [FIX .. "/mise/installs/go/1.28rc1/bin"] = { "go" },
    [FIX .. "/mise/installs/go/1.20/bin"] = { "go" },
    [FIX .. "/mise/installs/go/1.19/bin"] = { "go" },
    [FIX .. "/mise/installs/go/broken-noversion/bin"] = { "go" },
    [FIX .. "/mise/installs/go/broken-version/bin"] = { "go" },
    [FIX .. "/asdf/installs/golang"] = { "1.22.0" },
    [FIX .. "/asdf/installs/golang/1.22.0/go/bin"] = { "go" },
    [FIX .. "/official/bin"] = { "go" },
    [FIX .. "/redhat/bin"] = { "go" },
    [FIX .. "/home/sdk"] = { "go1.22.2" },
    [FIX .. "/home/sdk/go1.22.2/bin"] = { "go" },
    [FIX .. "/home/.goenv/versions"] = { "1.21.0" },
    [FIX .. "/home/.goenv/versions/1.21.0/bin"] = { "go" },
    [FIX .. "/windows-goroot/bin"] = { "go.exe" },
    [FIX .. "/localappdata/mise/installs/go"] = { "1", "latest", "1.20.0" },
    [FIX .. "/localappdata/mise/installs/go/1/bin"] = { "go.exe" },
    [FIX .. "/localappdata/mise/installs/go/latest/bin"] = { "go.exe" },
    [FIX .. "/localappdata/mise/installs/go/1.20.0/bin"] = { "go.exe" },
    [FIX .. "/winhome/scoop/apps/go"] = { "current", "1.27.5" },
    [FIX .. "/winhome/scoop/apps/go/current/bin"] = { "go.exe" },
    [FIX .. "/winhome/scoop/apps/go/1.27.5/bin"] = { "go.exe" },
}
local seenCommands = {}
local function unescapePosixPath(path)
    return path:gsub("\\(.)", "%1")
end

local function quotedPath(command)
    local path = command:match('^ls %-1 "(.*)" 2>/dev/null$') or command:match('^dir /b "(.*)" 2>nul$')
    return path and unescapePosixPath(path)
end
io.popen = function(command)
    seenCommands[#seenCommands + 1] = command
    local dir = quotedPath(command)
    local names = (dir and fakeChildren[dir]) or {}
    local i = 0
    return {
        lines = function()
            return function()
                i = i + 1
                return names[i]
            end
        end,
        close = function() end,
    }
end

local fakeEnv = {}
local realGetenv = os.getenv
os.getenv = function(name)
    local value = fakeEnv[name]
    if value ~= nil then
        return value
    end
    return realGetenv(name)
end

local function detect()
    local found = {}
    for _, item in ipairs(plugin:Detect({})) do
        assert(
            type(item.version) == "string"
                and item.version:match("^[A-Za-z0-9][A-Za-z0-9._+%-]*$")
                and item.version ~= "latest",
            "bad version " .. tostring(item.version)
        )
        assert(type(item.path) == "string" and item.path ~= "", "path missing")
        assert(type(item.note) == "string" and item.note ~= "", "note missing")
        found[item.version .. "\0" .. item.path] = true
    end
    return found
end

local function expect(found, version, path)
    assert(found[version .. "\0" .. path], "missing " .. version .. " at " .. path)
end

RUNTIME.osType = "linux"
fakeEnv = {
    HOME = FIX .. "/home",
    MISE_DATA_DIR = FIX .. "/mise",
    ASDF_DATA_DIR = FIX .. "/asdf",
    GOROOT = FIX .. "/official",
}
local found = detect()
expect(found, "1.21.5", FIX .. "/mise/installs/go/1.21.5")
expect(found, "1.28rc1", FIX .. "/mise/installs/go/1.28rc1")
expect(found, "1.20", FIX .. "/mise/installs/go/1.20")
expect(found, "1.22.0", FIX .. "/asdf/installs/golang/1.22.0/go")
expect(found, "1.22.1", FIX .. "/official")
expect(found, "1.22.2", FIX .. "/home/sdk/go1.22.2")
expect(found, "1.21.0", FIX .. "/home/.goenv/versions/1.21.0")
-- mise's aliases and a two-part alias pointing at a patch release are skipped.
for _, alias in ipairs({ "1", "1.21", "latest" }) do
    assert(found["1.21.5\0" .. FIX .. "/mise/installs/go/" .. alias] == nil, "mise alias reported: " .. alias)
end
assert(found["1.19.3\0" .. FIX .. "/mise/installs/go/1.19"] == nil, "mise alias 1.19 reported")
for key in pairs(found) do
    assert(key:find("broken", 1, true) == nil, "broken fixture reported: " .. key)
end
assert(seenCommands[1]:sub(1, 7) == 'ls -1 "', "linux must list directories with ls")

-- Homebrew's versioned directory can include a formula revision that is not part of Go's version.
local function expectBrew(prefix)
    local cellar = prefix .. "/Cellar/go"
    local root = cellar .. "/1.22.1_1/libexec"
    fakeChildren[cellar] = { "1.22.1_1" }
    fakeChildren[root .. "/bin"] = { "go" }
    local realOpen = io.open
    io.open = function(path, mode)
        return realOpen(path == root .. "/VERSION" and FIX .. "/official/VERSION" or path, mode)
    end
    local result = detect()
    io.open = realOpen
    expect(result, "1.22.1", root)
end

fakeEnv.HOMEBREW_PREFIX = ""
expectBrew("/home/linuxbrew/.linuxbrew")
expectBrew(fakeEnv.HOME .. "/.linuxbrew")
fakeEnv.HOMEBREW_PREFIX = FIX .. "/custom prefix"
expectBrew(fakeEnv.HOMEBREW_PREFIX)
expectBrew("/opt/homebrew")
expectBrew("/usr/local")

local function expectNoBrewOpt(optPath)
    fakeChildren[optPath .. "/bin"] = { "go" }
    local realOpenOpt = io.open
    io.open = function(path, mode)
        return realOpenOpt(path == optPath .. "/VERSION" and FIX .. "/official/VERSION" or path, mode)
    end
    local result = detect()
    io.open = realOpenOpt
    assert(result["1.22.1\0" .. optPath] == nil, "moving Homebrew opt path reported: " .. optPath)
end
expectNoBrewOpt("/opt/homebrew/opt/go/libexec")
expectNoBrewOpt("/usr/local/opt/go/libexec")

-- On macOS the Cellar keg is still found and the opt link is skipped.
RUNTIME.osType = "darwin"
fakeEnv = {
    HOME = FIX .. "/home",
    MISE_DATA_DIR = FIX .. "/missing-mise",
    ASDF_DATA_DIR = FIX .. "/missing-asdf",
}
expectBrew("/opt/homebrew")
expectNoBrewOpt("/opt/homebrew/opt/go/libexec")
expectNoBrewOpt("/usr/local/opt/go/libexec")
RUNTIME.osType = "linux"

-- The Rocky Linux Go package appends the Red Hat build to the release.
fakeEnv.GOROOT = FIX .. "/redhat"
expect(detect(), "1.27.5", FIX .. "/redhat")

-- The io.popen stub records this shell-looking name without executing it.
-- Verify that detection still finds it and escapes every special character.
local maliciousName = "go1.22.4-$(touch marker)" .. "\\" .. '"' .. string.char(96)
local maliciousPath = FIX .. "/home/sdk/" .. maliciousName
local function escapePosixPath(path)
    local specialChars = '[\\"$' .. string.char(96) .. "]"
    return path:gsub(specialChars, "\\%0")
end
local expectedCommand = 'ls -1 "' .. escapePosixPath(maliciousPath .. "/bin") .. '" 2>/dev/null'
fakeChildren[FIX .. "/home/sdk"] = { maliciousName }
fakeChildren[maliciousPath .. "/bin"] = { "go" }
local realOpen = io.open
io.open = function(path, mode)
    if path == maliciousPath .. "/VERSION" then
        return {
            read = function()
                return "go1.22.4"
            end,
            close = function() end,
        }
    end
    return realOpen(path, mode)
end
fakeEnv = {
    HOME = FIX .. "/home",
    MISE_DATA_DIR = FIX .. "/missing-mise",
    ASDF_DATA_DIR = FIX .. "/missing-asdf",
}
local maliciousFound = detect()
io.open = realOpen
expect(maliciousFound, "1.22.4", maliciousPath)
local escapedCommandFound = false
for _, command in ipairs(seenCommands) do
    if command == expectedCommand then
        escapedCommandFound = true
    end
end
assert(escapedCommandFound, "unsafe characters in a directory path must be escaped for the shell")

RUNTIME.osType = "windows"
fakeEnv = {
    USERPROFILE = FIX .. "/winhome",
    MISE_DATA_DIR = FIX .. "/mise",
    ASDF_DATA_DIR = FIX .. "/asdf",
    GOROOT = FIX .. "/windows-goroot",
    LOCALAPPDATA = FIX .. "/localappdata",
}
local winFound = detect()
-- The Unix fixtures have bin/go but no bin/go.exe, so Windows skips them.
expect(winFound, "1.22.3", FIX .. "/windows-goroot")
expect(winFound, "1.20.0", FIX .. "/localappdata/mise/installs/go/1.20.0")
expect(winFound, "1.27.5", FIX .. "/winhome/scoop/apps/go/1.27.5")
for _, alias in ipairs({ "1", "latest" }) do
    assert(
        winFound["1.20.0\0" .. FIX .. "/localappdata/mise/installs/go/" .. alias] == nil,
        "Windows mise alias reported: " .. alias
    )
end
assert(winFound["1.27.5\0" .. FIX .. "/winhome/scoop/apps/go/current"] == nil, "Scoop current reported")
local sawDir = false
for _, command in ipairs(seenCommands) do
    if command:sub(1, 8) == 'dir /b "' then
        sawDir = true
    end
end
assert(sawDir, "windows must list directories with dir /b")

-- PLUGIN.shadowHints explains the usual culprits when another executable
-- shadows the plugin's go, for `vfox use` and `vfox doctor`.
assert(type(PLUGIN.shadowHints) == "table" and #PLUGIN.shadowHints >= 5, "shadowHints missing")
local hintsByMatch = {}
for _, hint in ipairs(PLUGIN.shadowHints) do
    assert(type(hint.match) == "string" and hint.match ~= "", "hint match missing")
    assert(type(hint.message) == "string" and hint.message ~= "", "hint message missing")
    hintsByMatch[hint.match] = hint.message
end
for _, manager in ipairs({ "mise", "asdf" }) do
    local hint = hintsByMatch[manager]
    assert(hint and hint:find("`vfox link --detect golang`", 1, true), manager .. " link hint missing")
end
assert(hintsByMatch["homebrew"], "homebrew hint missing")

-- Both managers can have several versions installed. The manual link
-- needs the plugin name as well as the version.
local commands = {
    mise = "mise uninstall --all go",
    asdf = "asdf uninstall golang <version>",
    ["/usr/local/bin"] = "vfox link golang@<version> <path>",
}
for match, command in pairs(commands) do
    local hint = hintsByMatch[match]
    assert(hint and hint:find("`" .. command .. "`", 1, true), match .. " hint missing " .. command)
    -- Linking an installation leaves the shadowing executable first in PATH.
    assert(hint:find("Put vfox first in PATH.", 1, true), match .. " hint must give a separate PATH instruction")
end
