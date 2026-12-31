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

--- Reads the project's .go-version file, the one `goenv local <version>` writes.
--- With the default `specified` strategy the text is returned as the version and
--- no request is made; `latest_installed` and `latest_available` resolve a
--- partial version such as `1.25` or `1` to the newest matching release, as
--- vfox-nodejs does for .nvmrc. The hook runs at every prompt, so only
--- `latest_available` (and `latest_installed` without a match) may fetch the
--- release list.

--- The text of a version file as UTF-8 without a byte order mark. Windows
--- PowerShell 5.1 writes UTF-16 for `>` and `Out-File`, and UTF-8 with a mark
--- for `-Encoding UTF8`. Versions are ASCII, so other code units become "?" and
--- can never turn into a digit or a newline.
local function decode_text(content)
    if content:sub(1, 3) == "\239\187\191" then
        return content:sub(4)
    end
    local first, second = content:byte(1, 2)
    if not ((first == 0xFF and second == 0xFE) or (first == 0xFE and second == 0xFF)) then
        return content
    end
    local little = first == 0xFF
    content = content:sub(3)
    local chars = {}
    for position = 1, #content - 1, 2 do
        local low, high = content:byte(position, position + 1)
        local unit = little and (low + high * 256) or (low * 256 + high)
        chars[#chars + 1] = unit < 128 and string.char(unit) or "?"
    end
    return table.concat(chars)
end

--- The first line of the file, trimmed, without a leading "go". nil when the
--- file cannot be read or holds no version (an empty file or `system`).
local function read_request(filepath)
    local file = io.open(filepath, "rb")
    if file == nil then
        return nil
    end
    local content = file:read("*a") or ""
    file:close()
    local line = decode_text(content):match("^[^\r\n]*") or ""
    line = line:gsub("^%s+", ""):gsub("%s+$", "")
    line = line:gsub("^go%s*", "")
    if line == "" or line:lower() == "system" then
        return nil
    end
    return line
end

--- The numbers a release starts with: "1.25" is { 1, 25 }, "1" is { 1 } and
--- "1.25.x" is { 1, 25 }. nil for anything else, such as "1.25rc1" or text.
local function version_prefix(query)
    local prefix = {}
    local wildcard = false
    for part in string.gmatch(query .. ".", "([^.]*)%.") do
        if part == "x" or part == "X" or part == "*" then
            wildcard = true
        elseif wildcard or not part:match("^%d+$") then
            return nil
        else
            prefix[#prefix + 1] = tonumber(part)
        end
    end
    if #prefix == 0 then
        return nil
    end
    return prefix
end

--- Splits a Go release or version name into numbers and a suffix after the
--- numbers: "1.25.5" -> { 1, 25, 5 }, ""; "1.26rc1" -> { 1, 26 }, "rc1".
local function version_key(text)
    local numbers, suffix = {}, ""
    for part in string.gmatch(text, "[^.]+") do
        local number, rest = part:match("^(%d+)(.*)$")
        if number == nil then
            return nil, nil
        end
        numbers[#numbers + 1] = tonumber(number)
        if rest ~= "" then
            suffix = rest
            break
        end
    end
    if #numbers == 0 then
        return nil, nil
    end
    return numbers, suffix
end

local function starts_with(numbers, prefix)
    if numbers == nil or #numbers < #prefix then
        return false
    end
    for i, number in ipairs(prefix) do
        if numbers[i] ~= number then
            return false
        end
    end
    return true
end

--- A release is newer than a pre-release with the same numbers, and rc is newer
--- than beta. Any other suffix compares by its word and number.
local function suffix_rank(suffix)
    if suffix == "" then
        return 3, 0, ""
    end
    local word, number = suffix:match("^(%a+)(%d*)$")
    if word == nil then
        return 0, 0, suffix
    end
    return (word == "rc" and 2 or 1), tonumber(number) or 0, word
end

--- Whether release a is newer than release b.
local function newer(a, b)
    local an, as = version_key(a)
    local bn, bs = version_key(b)
    if an == nil then
        return false
    end
    if bn == nil then
        return true
    end
    for i = 1, math.max(#an, #bn) do
        local left, right = an[i] or 0, bn[i] or 0
        if left ~= right then
            return left > right
        end
    end
    local ar, anum, aword = suffix_rank(as)
    local br, bnum, bword = suffix_rank(bs)
    if ar ~= br then
        return ar > br
    end
    if anum ~= bnum then
        return anum > bnum
    end
    return aword > bword
end

--- The newest release in versions that starts with prefix, or nil.
local function newest_matching(versions, prefix)
    local newest = nil
    for _, version in ipairs(versions or {}) do
        local numbers = version_key(version)
        if starts_with(numbers, prefix) and (newest == nil or newer(version, newest)) then
            newest = version
        end
    end
    return newest
end

local function is_full_release(query)
    return query:match("^%d+%.%d+%.%d+$") ~= nil
end

local function resolve(strategy, query, ctx, plugin)
    local prefix = version_prefix(query)
    if prefix == nil or strategy == "specified" then
        return query
    end

    local function available_versions()
        local ok, releases = pcall(plugin.Available, plugin, {})
        if not ok or type(releases) ~= "table" then
            return nil
        end
        local versions = {}
        for _, release in ipairs(releases) do
            if type(release) == "table" and type(release.version) == "string" then
                versions[#versions + 1] = release.version
            end
        end
        return versions
    end

    local function latest_available()
        if is_full_release(query) then
            return query
        end
        local versions = available_versions()
        if versions == nil then
            return newest_matching(ctx.getInstalledVersions(), prefix) or query
        end
        return newest_matching(versions, prefix) or query
    end

    if strategy == "latest_installed" then
        local installed = newest_matching(ctx.getInstalledVersions(), prefix)
        if installed ~= nil then
            return installed
        end
        return latest_available()
    end
    if strategy == "latest_available" then
        return latest_available()
    end
    return query
end

function PLUGIN:ParseLegacyFile(ctx)
    local query = read_request(ctx.filepath)
    if query == nil then
        return {}
    end
    return { version = resolve(ctx.strategy or "specified", query, ctx, self) }
end
