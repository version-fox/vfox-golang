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

-- goenv local 1.25.5 writes .go-version. ParseLegacyFile reads its first line,
-- accepts a leading "go" and the byte order marks PowerShell writes, and
-- resolves a partial version according to ctx.strategy. The default strategy
-- must never request the release list.
local test = require("vfox.test")

local JSON_URL = "https://go.dev/dl/?mode=json"
local PAGE_URL = "https://go.dev/dl/"

local function read(name)
    local file = assert(io.open(RUNTIME.pluginDirPath .. "/tests/fixtures/" .. name, "rb"))
    local content = file:read("*a")
    file:close()
    return content
end

local requested = {}
local offline = false
local plugin = test.load({
    os = "linux",
    arch = "amd64",
    http = function(request)
        requested[#requested + 1] = request.url
        if offline then
            return nil, "offline"
        end
        if request.url == JSON_URL then
            return { status_code = 200, body = read("dl.json"), headers = {} }
        elseif request.url == PAGE_URL then
            return { status_code = 200, body = read("dl.html"), headers = {} }
        end
        return nil, "unexpected request for " .. request.url
    end,
})

assert(PLUGIN.legacyFilenames[1] == ".go-version", "metadata must register .go-version")

local function write_file(content)
    local path = os.tmpname()
    local file = assert(io.open(path, "wb"))
    file:write(content)
    file:close()
    return path
end

local function parse(content, strategy, installed)
    local path = write_file(content)
    local before = #requested
    local result = plugin:ParseLegacyFile({
        filepath = path,
        filename = ".go-version",
        strategy = strategy or "specified",
        installedVersions = installed or {},
    })
    os.remove(path)
    return result, #requested - before
end

-- A full version is returned as written, with no index request.
local result, requests = parse("1.25.5\n")
assert(result.version == "1.25.5", tostring(result.version))
assert(requests == 0, "specified must not touch the network")

-- CRLF and a leading "go" are accepted.
result, requests = parse("go1.25.5\r\n")
assert(result.version == "1.25.5", tostring(result.version))
assert(requests == 0)

-- Under specified, a partial version is returned as written; vfox only finds an
-- installed release of exactly that name.
result, requests = parse("1.25\n")
assert(result.version == "1.25", tostring(result.version))
assert(requests == 0)

-- latest_installed resolves a prefix to the newest installed release, comparing
-- the parts as numbers (1.25.10 is newer than 1.25.9).
local installed = { "1.25.9", "1.25.10", "1.24.9", "1.27rc1" }
result, requests = parse("1.25\n", "latest_installed", installed)
assert(result.version == "1.25.10", tostring(result.version))
assert(requests == 0, "an installed match must not touch the network")

result, requests = parse("go1\n", "latest_installed", installed)
assert(result.version == "1.27rc1", tostring(result.version))
assert(requests == 0)

result, requests = parse("1.25.9\n", "latest_installed", installed)
assert(result.version == "1.25.9", tostring(result.version))
assert(requests == 0)

-- latest_available reads the releases go.dev lists for a prefix, and a full
-- release needs no request.
result, requests = parse("1.26\n", "latest_available", {})
assert(result.version == "1.26.10", tostring(result.version))
assert(requests > 0, "a prefix under latest_available reads the index")

result, requests = parse("1.25.5\n", "latest_available", {})
assert(result.version == "1.25.5", tostring(result.version))
assert(requests == 0, "a full release under latest_available needs no index")

-- A failed request falls back to the newest installed match.
offline = true
result, requests = parse("1.25\n", "latest_available", installed)
offline = false
assert(result.version == "1.25.10", tostring(result.version))
assert(requests > 0)

-- Windows PowerShell 5.1 writes UTF-8 with a byte order mark, or UTF-16.
result = parse("\239\187\1911.25.5\r\n")
assert(result.version == "1.25.5", "UTF-8 BOM: " .. tostring(result.version))
result = parse("\255\2541\000.\0002\0005\000.\0005\000\r\000\n\000")
assert(result.version == "1.25.5", "UTF-16 LE: " .. tostring(result.version))
result = parse("\254\255\0001\000.\0002\0005\000.\0005")
assert(result.version == "1.25.5", "UTF-16 BE: " .. tostring(result.version))

-- An empty file, blank text and system select nothing. The hook returns no
-- version field, which vfox reads back as an empty string.
local function has_no_version(value)
    return value == nil or value == ""
end
for _, content in ipairs({ "", " \r\n\t\n", "\239\187\191", "system\n", "go system\n" }) do
    result = parse(content)
    assert(
        has_no_version(result.version),
        "want no version for " .. string.format("%q", content) .. ", got " .. tostring(result.version)
    )
end

-- A file that is not there selects nothing and does not raise.
result = plugin:ParseLegacyFile({
    filepath = RUNTIME.pluginDirPath .. "/tests/fixtures/no-such-.go-version",
    filename = ".go-version",
    strategy = "specified",
    installedVersions = {},
})
assert(has_no_version(result.version), tostring(result.version))
