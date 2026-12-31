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

--- Quotes `value` as one word of the command line that os.execute runs, as in hooks/post_install.lua.
--- @param value string
--- @return string
local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

--- Go writes its module cache with read-only folders. In the default GOPATH, `packages` inside the release,
--- those folders stop vfox deleting the release on Linux and macOS: uninstall ends with "permission denied"
--- and leaves the data behind, and running it again meets the same folders. Giving the owner write
--- permission below `packages` first lets the deletion go through.
---
--- Only the `packages` of the release being removed is touched, and only when it is a real directory: a
--- shared `VFOX_GOLANG_GOPATH`, the `~/go` of a linked Go, and a `packages` that is a link to one of those
--- are left as they are. Windows does not have the problem, so nothing runs there.
---
--- A failed uninstall can also leave a `.v-<version>.removing*` directory next to `v-<version>`, and vfox
--- tries deleting it again when the same version is installed and uninstalled once more. The hook is not
--- called for a leftover on its own, so the same write permission is given to those directories of the
--- same version here, again only when they are real directories and not links.
function PLUGIN:PreUninstall(ctx)
    if RUNTIME.osType == "windows" then
        return
    end
    local path = ctx.main and ctx.main.path
    if not path or path == "" then
        return
    end
    path = path:gsub("/+$", "")
    local packages = quote(path .. "/packages")
    local command = "test -d " .. packages .. " && test ! -L " .. packages .. " && chmod -R u+w " .. packages
    command = command .. " 2>/dev/null"
    local parent, version = path:match("^(.*)/v%-([^/]+)/[^/]+$")
    if parent and version then
        local removing = quote(parent .. "/.v-" .. version .. ".removing")
        command = command
            .. "; for d in "
            .. removing
            .. '*; do test -d "$d" && test ! -L "$d" && chmod -R u+w "$d" 2>/dev/null; done'
    end
    os.execute(command)
end
