-- ~/.config/hypr/lua/lib/json.lua
-- Minimal JSON decoder (objects, arrays, strings, numbers, true/false/null)
-- for reading the settings store (lib/settings.lua) (`null` becomes nil), and a
-- small encoder for the catalogs exported to ~/.cache/atol.

local M = {}

local escapes = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

local function skip(s, i)
    return s:find("[^ \t\r\n]", i) or #s + 1
end

local parse

local function parse_string(s, i)
    local out, j = {}, i + 1
    while true do
        local c = s:sub(j, j)
        if c == "" then error("unterminated string at " .. i) end
        if c == '"' then return table.concat(out), j + 1 end
        if c == "\\" then
            local e = s:sub(j + 1, j + 1)
            if e == "u" then
                local code = tonumber(s:sub(j + 2, j + 5), 16)
                out[#out + 1] = utf8.char(code)
                j = j + 6
            else
                out[#out + 1] = escapes[e] or e
                j = j + 2
            end
        else
            out[#out + 1] = c
            j = j + 1
        end
    end
end

-- Decoded arrays carry this metatable, so an empty JSON list stays a list
-- (lib/settings.lua replaces lists whole instead of merging them).
local ARRAY = {}

parse = function(s, i)
    i = skip(s, i)
    local c = s:sub(i, i)
    if c == "{" then
        local obj = {}
        i = skip(s, i + 1)
        if s:sub(i, i) == "}" then return obj, i + 1 end
        while true do
            local key
            key, i = parse_string(s, skip(s, i))
            i = skip(s, i)
            if s:sub(i, i) ~= ":" then error("expected ':' at " .. i) end
            obj[key], i = parse(s, i + 1)
            i = skip(s, i)
            local d = s:sub(i, i)
            if d == "}" then return obj, i + 1 end
            if d ~= "," then error("expected ',' or '}' at " .. i) end
            i = i + 1
        end
    elseif c == "[" then
        local arr = setmetatable({}, ARRAY)
        i = skip(s, i + 1)
        if s:sub(i, i) == "]" then return arr, i + 1 end
        while true do
            arr[#arr + 1], i = parse(s, i)
            i = skip(s, i)
            local d = s:sub(i, i)
            if d == "]" then return arr, i + 1 end
            if d ~= "," then error("expected ',' or ']' at " .. i) end
            i = i + 1
        end
    elseif c == '"' then
        return parse_string(s, i)
    elseif s:sub(i, i + 3) == "true" then
        return true, i + 4
    elseif s:sub(i, i + 4) == "false" then
        return false, i + 5
    elseif s:sub(i, i + 3) == "null" then
        return nil, i + 4
    else
        local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", i)
        if not num or num == "" then error("unexpected '" .. c .. "' at " .. i) end
        return tonumber(num), i + #num
    end
end

-- Minimal encoder: strings, numbers, booleans, arrays and objects (keys
-- sorted). An empty table encodes as [].
local function encode(v)
    local t = type(v)
    if t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c)
            return string.format("\\u%04x", c:byte())
        end) .. '"'
    elseif t == "number" or t == "boolean" then
        return tostring(v)
    elseif t == "table" then
        if #v > 0 or next(v) == nil or getmetatable(v) == ARRAY then
            local out = {}
            for _, x in ipairs(v) do out[#out + 1] = encode(x) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys)
        local out = {}
        for _, k in ipairs(keys) do out[#out + 1] = encode(k) .. ":" .. encode(v[k]) end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return "null"
end

M.encode = encode

-- True for a table decoded from a JSON list, or any non-empty sequence.
function M.is_array(v)
    return type(v) == "table" and (getmetatable(v) == ARRAY or #v > 0)
end

-- Writes `value` as JSON to path through a temp file and a rename, so a
-- reader watching the file never sees it half written. Creates the parent
-- directory. Returns true, or false + message.
function M.write(path, value)
    local tmp = path .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then
        os.execute("mkdir -p '" .. path:match("^(.*)/"):gsub("'", "'\\''") .. "'")
        f = io.open(tmp, "w")
    end
    if not f then return false, "cannot write " .. tmp end
    f:write(encode(value))
    f:close()
    local ok, err = os.rename(tmp, path)
    if not ok then return false, err end
    return true
end

function M.decode(s)
    local ok, value = pcall(parse, s, 1)
    if ok then return value end
    return nil, value
end

-- Decoded file contents, or nil + error message.
function M.read(path)
    local f = io.open(path, "r")
    if not f then return nil, "cannot open " .. path end
    local text = f:read("a")
    f:close()
    return M.decode(text)
end

return M
