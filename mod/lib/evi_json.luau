--!strict
-- Minimal pure-Luau JSON encoder/decoder for enRAGE VI persistence and tests.
-- Supports nil, booleans, finite numbers, strings, arrays and string-keyed objects.

local Json = {}

local ESCAPES: { [string]: string } = {
    ["\""] = "\\\"",
    ["\\"] = "\\\\",
    ["\b"] = "\\b",
    ["\f"] = "\\f",
    ["\n"] = "\\n",
    ["\r"] = "\\r",
    ["\t"] = "\\t",
}

local function escape_string(s: string): string
    if string.find(s, '[%z\1-\31"\\]') == nil then
        return s
    end
    return (string.gsub(s, '[%z\1-\31"\\]', function(ch: string): string
        local mapped = ESCAPES[ch]
        if mapped ~= nil then
            return mapped
        end
        return string.format("\\u%04x", string.byte(ch))
    end))
end

local function is_array(t: { [any]: any }): boolean
    local count = 0
    local max_index = 0
    for k, _ in pairs(t) do
        if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
            return false
        end
        count += 1
        if k > max_index then
            max_index = k
        end
    end
    return count > 0 and max_index == count
end

local function encode_value(value: any, depth: number): string
    if depth > 32 then
        error("evi_json: nesting too deep")
    end
    local t = type(value)
    if t == "nil" then
        return "null"
    elseif t == "boolean" then
        return if value then "true" else "false"
    elseif t == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            return "0"
        end
        if math.floor(value) == value and math.abs(value) <= 9007199254740992 then
            return string.format("%.0f", value)
        end
        return string.format("%.15g", value)
    elseif t == "string" then
        return '"' .. escape_string(value) .. '"'
    elseif t == "table" then
        if is_array(value) then
            local parts: { string } = {}
            local n = #value
            for i = 1, n do
                parts[i] = encode_value(value[i], depth + 1)
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys: { string } = {}
        for k, _ in pairs(value) do
            if type(k) ~= "string" and type(k) ~= "number" then
                error("evi_json: unsupported object key type " .. typeof(k))
            end
            keys[#keys + 1] = tostring(k)
        end
        table.sort(keys)
        local parts: { string } = {}
        for i, key in ipairs(keys) do
            local v = value[key]
            if v == nil then
                v = value[tonumber(key) :: number]
            end
            parts[i] = '"' .. escape_string(key) .. '":' .. encode_value(v, depth + 1)
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    error("evi_json: cannot encode " .. t)
end

function Json.encode(value: any): string
    return encode_value(value, 0)
end

local function utf8_from_codepoint(cp: number): string
    if cp < 0 or cp > 0x10FFFF then
        return "?"
    elseif cp <= 0x7F then
        return string.char(cp)
    elseif cp <= 0x7FF then
        return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + (cp % 0x40))
    elseif cp <= 0xFFFF then
        return string.char(
            0xE0 + math.floor(cp / 0x1000),
            0x80 + (math.floor(cp / 0x40) % 0x40),
            0x80 + (cp % 0x40)
        )
    end
    return string.char(
        0xF0 + math.floor(cp / 0x40000),
        0x80 + (math.floor(cp / 0x1000) % 0x40),
        0x80 + (math.floor(cp / 0x40) % 0x40),
        0x80 + (cp % 0x40)
    )
end

local function decoder(text: string)
    local pos = 1
    local len = #text

    local function fail(msg: string): never
        error(string.format("evi_json: %s at byte %d", msg, pos))
    end

    local function skip_ws()
        local next_pos = string.find(text, "[^ \t\r\n]", pos)
        if next_pos == nil then
            pos = len + 1
        else
            pos = next_pos
        end
    end

    local parse_value: (number) -> any

    local function parse_string(): string
        if string.sub(text, pos, pos) ~= '"' then
            fail("expected string")
        end
        pos += 1
        local out: { string } = {}
        while pos <= len do
            local stop = string.find(text, '["\\]', pos)
            if stop == nil then
                fail("unterminated string")
            end
            if stop > pos then
                out[#out + 1] = string.sub(text, pos, stop - 1)
            end
            local ch = string.sub(text, stop, stop)
            if ch == '"' then
                pos = stop + 1
                return table.concat(out)
            end
            -- backslash escape
            pos = stop + 1
            local esc = string.sub(text, pos, pos)
            if esc == '"' or esc == "\\" or esc == "/" then
                out[#out + 1] = esc
                pos += 1
            elseif esc == "b" then
                out[#out + 1] = "\b"
                pos += 1
            elseif esc == "f" then
                out[#out + 1] = "\f"
                pos += 1
            elseif esc == "n" then
                out[#out + 1] = "\n"
                pos += 1
            elseif esc == "r" then
                out[#out + 1] = "\r"
                pos += 1
            elseif esc == "t" then
                out[#out + 1] = "\t"
                pos += 1
            elseif esc == "u" then
                local hex = string.sub(text, pos + 1, pos + 4)
                local code = tonumber(hex, 16)
                if code == nil then
                    fail("bad unicode escape")
                end
                out[#out + 1] = utf8_from_codepoint(code)
                pos += 5
            else
                fail("bad escape")
            end
        end
        fail("unterminated string")
    end

    local function parse_number(): number
        local stop = string.find(text, "[,}%] \t\r\n]", pos)
        local last = if stop == nil then len else stop - 1
        local raw = string.sub(text, pos, last)
        local n = tonumber(raw)
        if n == nil then
            fail("bad number")
        end
        pos = last + 1
        return n
    end

    local function parse_array(): { any }
        pos += 1 -- [
        local arr: { any } = {}
        skip_ws()
        if string.sub(text, pos, pos) == "]" then
            pos += 1
            return arr
        end
        while true do
            skip_ws()
            arr[#arr + 1] = parse_value(0)
            skip_ws()
            local ch = string.sub(text, pos, pos)
            if ch == "," then
                pos += 1
            elseif ch == "]" then
                pos += 1
                return arr
            else
                fail("expected ',' or ']'")
            end
        end
    end

    local function parse_object(): { [string]: any }
        pos += 1 -- {
        local obj: { [string]: any } = {}
        skip_ws()
        if string.sub(text, pos, pos) == "}" then
            pos += 1
            return obj
        end
        while true do
            skip_ws()
            local key = parse_string()
            skip_ws()
            if string.sub(text, pos, pos) ~= ":" then
                fail("expected ':'")
            end
            pos += 1
            skip_ws()
            obj[key] = parse_value(0)
            skip_ws()
            local ch = string.sub(text, pos, pos)
            if ch == "," then
                pos += 1
            elseif ch == "}" then
                pos += 1
                return obj
            else
                fail("expected ',' or '}'")
            end
        end
    end

    parse_value = function(depth: number): any
        if depth > 64 then
            fail("too deep")
        end
        skip_ws()
        if pos > len then
            fail("unexpected end")
        end
        local ch = string.sub(text, pos, pos)
        if ch == '"' then
            return parse_string()
        elseif ch == "{" then
            return parse_object()
        elseif ch == "[" then
            return parse_array()
        elseif ch == "t" then
            if string.sub(text, pos, pos + 3) ~= "true" then
                fail("bad literal")
            end
            pos += 4
            return true
        elseif ch == "f" then
            if string.sub(text, pos, pos + 4) ~= "false" then
                fail("bad literal")
            end
            pos += 5
            return false
        elseif ch == "n" then
            if string.sub(text, pos, pos + 3) ~= "null" then
                fail("bad literal")
            end
            pos += 4
            return nil
        elseif ch == "-" or (ch >= "0" and ch <= "9") then
            return parse_number()
        end
        fail("unexpected character '" .. ch .. "'")
    end

    local value = parse_value(0)
    skip_ws()
    if pos <= len then
        fail("trailing data")
    end
    return value
end

function Json.decode(text: string): any
    if type(text) ~= "string" then
        error("evi_json: decode expects a string")
    end
    return decoder(text)
end

return Json
