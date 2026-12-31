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

-- Fingerprint reads the release from the first line of GOROOT's VERSION file.
-- The fixtures under tests/fixtures/fingerprint are real files, read through
-- RUNTIME.pluginDirPath so the test runs from any directory. CRLF cannot be
-- kept in a fixture (the repository normalizes line endings to LF), so the
-- byte order mark with CRLF case stubs io.open.

local test = require("vfox.test")
local plugin = test.load()

if plugin.Fingerprint == nil then
    -- A vfox without the Fingerprint hook never loads hooks/fingerprint.lua, so
    -- there is nothing to call. The Test Plugin workflow pins a vfox that has it.
    print("SKIP: the Fingerprint hook needs a newer vfox")
    return
end

local FIX = (RUNTIME.pluginDirPath:gsub("\\", "/")) .. "/tests/fixtures/fingerprint"

local function release(dir)
    local result = plugin:Fingerprint({ path = dir, version = "1.25.4", sdkInfo = {} })
    if result == nil then
        return nil
    end
    assert(type(result) == "table", "result is not a table")
    assert(type(result.facts) == "table", "facts is not a table")
    local keys = {}
    for key in pairs(result.facts) do
        keys[#keys + 1] = key
    end
    assert(#keys == 1 and keys[1] == "go", "facts must hold only go")
    assert(type(result.facts.go) == "string", "go fact is not a string")
    return result.facts.go
end

local cases = 0
local function check(label, dir, expected)
    local got = release(dir)
    assert(got == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(got))
    cases = cases + 1
end

check("normal", FIX .. "/normal", "go1.25.4")
check("red hat", FIX .. "/redhat", "go1.27.5 (Red Hat 1.27.5-1.el9_9)")
check("empty", FIX .. "/empty", nil)

-- PowerShell 5.1 writes UTF-8 with a byte order mark, and read("*l") keeps the
-- CR of a CRLF line.
local real_open = io.open
io.open = function(path, mode)
    if path == FIX .. "/bom-crlf/VERSION" then
        return {
            read = function()
                return "\239\187\191go1.25.4\r"
            end,
            close = function() end,
        }
    end
    return real_open(path, mode)
end
check("bom and crlf", FIX .. "/bom-crlf", "go1.25.4")
io.open = real_open

check("whitespace", FIX .. "/whitespace", nil)
check("missing", FIX .. "/missing", nil)
check("no path", "", nil)

print(cases .. " cases passed")
