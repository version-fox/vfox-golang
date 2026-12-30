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

require("utils")
require("os")

-- The Linux Go archives before 1.21 need the glibc loader. On musl the
-- interpreter named in bin/go may already be present through gcompat.
local loaders = {
    amd64 = { musl = "x86_64", glibc = "/lib64/ld-linux-x86-64.so.2" },
    arm64 = { musl = "aarch64", glibc = "/lib/ld-linux-aarch64.so.1" },
    ["386"] = { musl = "i386", glibc = "/lib/ld-linux.so.2" },
    arm = { musl = "armhf", glibc = "/lib/ld-linux-armhf.so.3" },
    ppc64le = { musl = "powerpc64le", glibc = "/lib64/ld64.so.2" },
    s390x = { musl = "s390x", glibc = "/lib/ld64.so.1" },
}

local function present(path)
    local file = io.open(path, "rb")
    if not file then
        return false
    end
    file:close()
    return true
end

local function checkLoader(release)
    local minor = tonumber(release.version:match("^1%.(%d+)"))
    if RUNTIME.osType ~= "linux" or not minor or minor >= 21 then
        return release
    end
    local loader = loaders[RUNTIME.archType]
    if not loader or RUNTIME.envType == "gnu" or present(loader.glibc) then
        return release
    end

    -- Older vfox does not set envType. Only refuse a release on a known musl system.
    if RUNTIME.envType == "musl" or present("/lib/ld-musl-" .. loader.musl .. ".so.1") then
        error(("Go %s needs glibc. On Alpine, install gcompat or use Go 1.21 or newer."):format(release.version), 0)
    end
    return release
end

--- @class PreInstallContext
--- @field version string User-input version

--- Returns some pre-installed information, such as version number, download address, local files, etc.
--- If checksum is provided, vfox will automatically check it for you.
--- @param ctx PreInstallContext
--- @return table Version information
function PLUGIN:PreInstall(ctx)
    local version = ctx.version
    local mirror = os.getenv("VFOX_GOLANG_MIRROR")
    local releases = getReleases(mirror)
    if version == "latest" then
        if releases[1] ~= nil then
            return checkLoader(releases[1])
        end
    else
        for _, release in ipairs(releases) do
            if release.version == version then
                return checkLoader(release)
            end
        end
    end
    -- Not an empty result: vfox takes it for an install, reports success and installs nothing.
    error(
        ("No Go release found for %q on %s/%s. `vfox search golang` lists the releases."):format(
            version,
            RUNTIME.osType,
            RUNTIME.archType
        ),
        0
    )
end
