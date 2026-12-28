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

-- vfox asks for the Windows registry environment before switching sdks/golang,
-- then asks about the previous version after switching. Read the requested
-- version's receipt in the shared root that holds the plugin and the cache.
local function isLinked(ctx)
    local version = ctx.main and ctx.main.version
    if not RUNTIME.pluginDirPath or not version or not version:match("^[%w._+-]+$") then
        return false
    end
    local root, name = RUNTIME.pluginDirPath:gsub("\\", "/"):match("^(.*)/plugin/([^/]+)/?$")
    if not root then
        return false
    end
    local path = root .. "/cache/" .. name:lower() .. "/v-" .. version .. "/.vfox-receipt.json"
    local file = io.open(path, "r")
    if not file then
        return false
    end
    local data = file:read("*a")
    file:close()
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
    if isLinked(ctx) then
        local home = os.getenv(RUNTIME.osType == "windows" and "USERPROFILE" or "HOME")
        if home and home ~= "" then
            return home:gsub("[/\\]+$", "") .. "/go"
        end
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
