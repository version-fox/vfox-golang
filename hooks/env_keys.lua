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

local function exists(path)
    local handle = io.open(path, "r")
    if handle == nil then
        return false
    end
    handle:close()
    return true
end

local function defaultGopath(root)
    local packages = root .. "/packages"
    local windows = RUNTIME.osType == "windows"
    -- PostInstall creates packages/bin. A Go adopted with vfox link may be read-only and lack that directory.
    -- Check for Go itself before adding the user's bin, or commands there can make an empty link target look valid.
    if not exists(packages .. "/bin") and exists(root .. (windows and "/bin/go.exe" or "/bin/go")) then
        local home = os.getenv(windows and "USERPROFILE" or "HOME")
        if home and home ~= "" then
            return home:gsub("[/\\]+$", "") .. "/go"
        end
    end
    return packages
end

--- @class EnvKeysContext
--- @field path string SDK installation directory

--- Each SDK may have different environment variable configurations.
--- This allows plugins to define custom environment variables (including PATH settings)
--- Note: Be sure to distinguish between environment variable settings for different platforms!
--- @param ctx EnvKeysContext Context information
function PLUGIN:EnvKeys(ctx)
    local mainPath = ctx.path
    -- Do not inherit GOPATH: it may have been exported by a previous vfox SDK.
    local gopath = os.getenv("VFOX_GOLANG_GOPATH")
    if gopath == nil or gopath == "" then
        gopath = defaultGopath(mainPath)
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
