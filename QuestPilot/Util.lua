local _, Q = ...
local U = {}
Q.Util = U

function U.Safe(value)
    return not (_G.issecretvalue and _G.issecretvalue(value))
end

function U.Number(n)
    return U.Safe(n) and type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

function U.ID(n)
    return U.Number(n) and n > 0 and n < 2147483647 and n == math.floor(n)
end

function U.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h end
    return nil
end

function U.Copy(t, depth)
    if type(t) ~= "table" then return t end
    depth = (depth or 0) + 1
    if depth > 16 then return nil end
    local out = {}
    for k, v in pairs(t) do out[k] = U.Copy(v, depth) end
    return out
end

function U.Keys(t)
    local result = {}
    for k in pairs(t or {}) do result[#result + 1] = k end
    table.sort(result, function(a, b) return tostring(a) < tostring(b) end)
    return result
end

function U.Text(value)
    if not U.Safe(value) or type(value) ~= "string" then return "" end
    -- gsub also returns a replacement count. Do not leak it into a UI method's
    -- optional color/format arguments when Text is the last call argument.
    local sanitized=value:gsub("|", "||"):gsub("[%z\1-\8\11\12\14-\31]", "")
    return sanitized
end

function U.Location(p)
    return type(p) == "table" and U.ID(p.mapID) and U.Number(p.x) and U.Number(p.y)
        and p.x >= 0 and p.x <= 1 and p.y >= 0 and p.y <= 1
end

function U.HasFlag(mask, flag)
    if not U.Number(mask) or not U.Number(flag) or flag <= 0 then return false end
    return math.floor(mask / flag) % 2 >= 1
end

function U.MaskMatches(mask, id)
    if not U.Number(mask) or mask == 0 then return true end
    if not U.ID(id) or id > 32 then return nil end
    return U.HasFlag(mask, 2 ^ (id - 1))
end

-- Forever ChrRaces 1.60.1: Skyborne IDs 95/96 use bits 32/33.
-- Confirmed by QuestieDB 1.1.9 Enum.raceMaskById, not raceID - 1.
-- Keep unknown/custom IDs uncertain; do not use the 32-bit bit library here.
function U.RaceMatches(mask,id)
    if not U.Number(mask) or mask==0 then return true end
    if id==95 then return U.HasFlag(mask,4294967296) end
    if id==96 then return U.HasFlag(mask,8589934592) end
    if not U.ID(id) or id>8 then return nil end
    return U.MaskMatches(mask,id)
end

-- Parse only a flat numeric map from the provider. Never execute its Lua strings.
function U.NumberMap(input)
    if type(input) == "table" then return U.Copy(input) end
    if type(input) ~= "string" or #input > 250000 then return nil end
    input = input:gsub("%-%-[^\r\n]*", "")
    local body = input:match("^%s*return%s*{(.*)}%s*;?%s*$")
    if not body then return nil end
    local result, count = {}, 0
    while body:match("%S") do
        local a, b, rest = body:match("^%s*%[%s*(%d+)%s*%]%s*=%s*(%d+)%s*[,;]?%s*(.*)$")
        if not a then return nil end
        count = count + 1
        if count > 15000 then return nil end
        result[tonumber(a)] = tonumber(b)
        body = rest
    end
    return result
end

local escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
local function quote(s)
    return '"' .. s:gsub('[%z\1-\31\\"]', function(c)
        return escapes[c] or string.format("\\u%04x", string.byte(c))
    end) .. '"'
end

function U.JSON(value, depth)
    depth = depth or 0
    assert(depth < 20, "JSON nesting limit")
    if value == nil then return "null" end
    local kind = type(value)
    if kind == "string" then return quote(value) end
    if kind == "boolean" then return value and "true" or "false" end
    if kind == "number" then assert(U.Number(value), "Non-finite number"); return tostring(value) end
    assert(kind == "table", "Unsupported JSON type")
    local n, isArray = 0, true
    for k in pairs(value) do
        n = n + 1
        if type(k) ~= "number" or k < 1 or k ~= math.floor(k) then isArray = false end
    end
    isArray = isArray and n > 0 and n == #value
    local parts = {}
    if isArray then
        for i = 1, n do parts[i] = U.JSON(value[i], depth + 1) end
        return "[" .. table.concat(parts, ",") .. "]"
    end
    for _, k in ipairs(U.Keys(value)) do
        parts[#parts + 1] = quote(tostring(k)) .. ":" .. U.JSON(value[k], depth + 1)
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

function U.Now() return U.Call(_G.GetTime) or os.clock() end
function U.Timestamp() return U.Call(_G.time) or 0 end
