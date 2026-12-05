local json = {}

local escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }

local function isArray(tbl)
    local n = 0
    for k in pairs(tbl) do
        if type(k) ~= 'number' then return false end
        n = n + 1
    end
    return n == #tbl
end

local function encode(value)
    local kind = type(value)
    if kind == 'nil' then return 'null' end
    if kind == 'boolean' then return tostring(value) end
    if kind == 'number' then
        if value % 1 == 0 then return ('%d'):format(value) end
        return ('%.14g'):format(value)
    end
    if kind == 'string' then
        return '"' .. value:gsub('[%c"\\]', function(c) return escapes[c] or ('\\u%04x'):format(c:byte()) end) .. '"'
    end
    if kind == 'table' then
        local parts = {}
        if isArray(value) then
            for i = 1, #value do parts[i] = encode(value[i]) end
            return '[' .. table.concat(parts, ',') .. ']'
        end
        for k, v in pairs(value) do
            parts[#parts + 1] = encode(tostring(k)) .. ':' .. encode(v)
        end
        table.sort(parts)
        return '{' .. table.concat(parts, ',') .. '}'
    end
    error('cannot encode ' .. kind)
end

json.encode = encode

local unescapes = { ['"'] = '"', ['\\'] = '\\', ['/'] = '/', b = '\b', f = '\f', n = '\n', r = '\r', t = '\t' }

local function skip(s, i)
    return s:find('%S', i) or #s + 1
end

local decode

local function decodeString(s, i)
    local out = {}
    i = i + 1
    while true do
        local c = s:sub(i, i)
        if c == '' then error('unterminated string') end
        if c == '"' then return table.concat(out), i + 1 end
        if c == '\\' then
            local n = s:sub(i + 1, i + 1)
            if n == 'u' then
                out[#out + 1] = utf8.char(tonumber(s:sub(i + 2, i + 5), 16))
                i = i + 6
            else
                out[#out + 1] = unescapes[n] or n
                i = i + 2
            end
        else
            out[#out + 1] = c
            i = i + 1
        end
    end
end

decode = function(s, i)
    i = skip(s, i or 1)
    local c = s:sub(i, i)
    if c == '{' then
        local obj = {}
        i = skip(s, i + 1)
        if s:sub(i, i) == '}' then return obj, i + 1 end
        while true do
            local key
            key, i = decodeString(s, skip(s, i))
            i = skip(s, i)
            if s:sub(i, i) ~= ':' then error('expected colon at ' .. i) end
            obj[key], i = decode(s, i + 1)
            i = skip(s, i)
            local d = s:sub(i, i)
            if d == '}' then return obj, i + 1 end
            if d ~= ',' then error('expected comma at ' .. i) end
            i = i + 1
        end
    elseif c == '[' then
        local arr = {}
        i = skip(s, i + 1)
        if s:sub(i, i) == ']' then return arr, i + 1 end
        while true do
            arr[#arr + 1], i = decode(s, i)
            i = skip(s, i)
            local d = s:sub(i, i)
            if d == ']' then return arr, i + 1 end
            if d ~= ',' then error('expected comma at ' .. i) end
            i = i + 1
        end
    elseif c == '"' then
        return decodeString(s, i)
    elseif s:sub(i, i + 3) == 'true' then
        return true, i + 4
    elseif s:sub(i, i + 4) == 'false' then
        return false, i + 5
    elseif s:sub(i, i + 3) == 'null' then
        return nil, i + 4
    end
    local num = s:match('^-?%d+%.?%d*[eE]?[-+]?%d*', i)
    if num and num ~= '' then
        return tonumber(num), i + #num
    end
    error('unexpected character at ' .. i)
end

function json.decode(s)
    local value = decode(s, 1)
    return value
end

return json
