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

local json = require("json")

local function readFile(path)
    local file = io.open(path, "r")
    if not file then
        return nil
    end
    local data = file:read("*a")
    file:close()
    return data
end

-- vfox writes non-BMP characters as YAML \U escapes. JSON can decode the
-- quoted path once \x and \U are expressed as \u escapes. Match escaped
-- backslashes too, so a Windows directory such as \\Users stays literal.
local function jsonEscape(kind, digits)
    if kind == "x" then
        return "\\u00" .. digits
    end
    if kind == "U" and #digits >= 8 then
        local code = tonumber(digits:sub(1, 8), 16)
        if code <= 0xFFFF then
            return string.format("\\u%04x", code) .. digits:sub(9)
        elseif code <= 0x10FFFF then
            code = code - 0x10000
            return string.format("\\u%04x\\u%04x", 0xD800 + math.floor(code / 1024), 0xDC00 + code % 1024)
                .. digits:sub(9)
        end
    end
end

-- Skip doubled apostrophes and backslash escapes before looking for the
-- closing quote. The comment after the value may contain more quotes.
local function quotedPath(value, quote)
    local i = 2
    while i <= #value do
        local c = value:sub(i, i)
        if (quote == '"' and c == "\\") or (quote == "'" and value:sub(i, i + 1) == "''") then
            i = i + 2
        elseif c == quote then
            if quote == "'" then
                local single = value:sub(2, i - 1)
                return single:gsub("''", "'")
            end
            local encoded = value:sub(1, i):gsub("\\(.)(%x*)", jsonEscape)
            return json.decode(encoded)
        else
            i = i + 1
        end
    end
end

local function pathValue(value)
    local quote = value:sub(1, 1)
    if quote == "'" or quote == '"' then
        return quotedPath(value, quote)
    end
    local plain = value:gsub("%s+#.*", ""):gsub("%s+$", "")
    if not plain:match("^#") and plain ~= "~" and plain ~= "null" and plain ~= "Null" and plain ~= "NULL" then
        return plain
    end
end

-- EnvKeys does not expose the install root. Read the storage block emitted
-- by vfox config and vfox migrate. Ignore sdkPath keys in other sections.
local function sdkPath(config)
    local storage = false
    for line in config:gmatch("[^\r\n]+") do
        if line:match("^[^%s#]") then
            storage = line:match("^storage:") ~= nil
        elseif storage then
            local value = line:match("^%s+sdkPath:%s+(.+)")
            if value then
                local path = pathValue(value)
                if path and path ~= "" then
                    return path:gsub("\\", "/"):gsub("/+$", "")
                end
            end
        end
    end
    return nil
end

local function installRoot(shared, home)
    -- vfox prefers the legacy user directory. User settings override shared settings.
    local base = home:gsub("\\", "/"):gsub("/+$", "")
    local user = readFile(base .. "/.version-fox/config.yaml") or readFile(base .. "/.vfox/config.yaml")
    local configured = user and sdkPath(user)
    if not configured and shared ~= base .. "/.vfox" and shared ~= base .. "/.version-fox" then
        configured = sdkPath(readFile(shared .. "/config.yaml") or "")
    end
    return configured or shared .. "/cache"
end

-- vfox asks for the Windows registry environment before switching sdks/golang,
-- then asks about the previous version after switching. Read the requested
-- version's receipt even if the global link still names a different version.
local function isLinked(ctx, home)
    local version = ctx.main and ctx.main.version
    if not RUNTIME.pluginDirPath or not version or not version:match("^[%w._+-]+$") then
        return false
    end
    local root, name = RUNTIME.pluginDirPath:gsub("\\", "/"):match("^(.*)/plugin/([^/]+)/?$")
    if not root then
        return false
    end
    local path = installRoot(root, home) .. "/" .. name:lower() .. "/v-" .. version .. "/.vfox-receipt.json"
    local data = readFile(path)
    if not data then
        return false
    end
    local ok, receipt = pcall(json.decode, data)
    if not ok or type(receipt) ~= "table" or receipt.origin ~= "linked" then
        return false
    end

    -- During link --force an old receipt may still exist. A command in the
    -- user's go/bin must not make an empty replacement directory look valid.
    local scope = ctx.path:gsub("\\", "/"):match("/([^/]+)/sdks/[^/]+$")
    if scope == ".vfox" or scope == ".version-fox" then
        return true
    end
    local go = io.open(ctx.path .. (RUNTIME.osType == "windows" and "/bin/go.exe" or "/bin/go"), "r")
    if not go then
        return false
    end
    go:close()
    return true
end

local function defaultGopath(ctx)
    local home = os.getenv(RUNTIME.osType == "windows" and "USERPROFILE" or "HOME")
    if home and home ~= "" and isLinked(ctx, home) then
        return home:gsub("[/\\]+$", "") .. "/go"
    end
    return ctx.path .. "/packages"
end

--- @class EnvKeysContext
--- @field path string SDK installation directory
--- @field main? table Requested runtime, including its version

--- Each SDK may have different environment variable configurations.
--- This allows plugins to define custom environment variables (including PATH settings)
--- Note: Be sure to distinguish between environment variable settings for different platforms!
--- @param ctx EnvKeysContext Context information
function PLUGIN:EnvKeys(ctx)
    local mainPath = ctx.path
    -- Do not inherit GOPATH: it may have been exported by a previous vfox SDK.
    local gopath = os.getenv("VFOX_GOLANG_GOPATH")
    if gopath == nil or gopath == "" then
        gopath = defaultGopath(ctx)
    end
    local result = {
        {
            key = "GOROOT",
            value = mainPath,
        },
        {
            key = "GOPATH",
            value = gopath,
        },
        {
            key = "PATH",
            value = mainPath .. "/bin",
        },
    }
    local separator = RUNTIME.osType == "windows" and ";" or ":"
    for path in gopath:gmatch("[^" .. separator .. "]+") do
        table.insert(result, { key = "PATH", value = path:gsub("[/\\]+$", "") .. "/bin" })
    end
    return result
end
