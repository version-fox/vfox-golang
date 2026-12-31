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

--- Reports the Go release that identifies an installation, for `vfox use`
--- and `vfox doctor`. The first line of GOROOT's VERSION file names the
--- release, including a distribution's build label when there is one.
---
--- Reading one file keeps the hook fast and side-effect free: it starts no
--- process, uses no network and writes nothing.

local function trim(value)
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function readRelease(dir)
    if type(dir) ~= "string" or dir == "" then
        return nil
    end
    local file = io.open(dir .. "/VERSION", "r")
    if file == nil then
        return nil
    end
    local line = file:read("*l")
    file:close()
    if line == nil then
        return nil
    end
    -- A UTF-8 BOM is not part of the release name. read("*l") keeps the CR of
    -- a CRLF line, which trim removes.
    line = trim(line:gsub("^\239\187\191", ""))
    if line == "" then
        return nil
    end
    return line
end

function PLUGIN:Fingerprint(ctx)
    local go = readRelease(ctx and ctx.path)
    if go == nil then
        return nil
    end
    return {
        facts = {
            go = go,
        },
    }
end
