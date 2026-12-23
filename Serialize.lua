-- GuildSR - serializácia (pre addon správy) a JSON export (pre Discord bota / web)
local ADDON, ns = ...

local Ser = {}
ns.Ser = Ser

-- Formát: N<číslo>;  S<dĺžka>:<text>  T  F  Z(nil)  { kľúč hodnota ... }
local function enc(v, out)
    local t = type(v)
    if t == "number" then
        out[#out + 1] = "N" .. tostring(v) .. ";"
    elseif t == "string" then
        out[#out + 1] = "S" .. #v .. ":" .. v
    elseif t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif t == "table" then
        out[#out + 1] = "{"
        for k, val in pairs(v) do
            local kt, vt = type(k), type(val)
            if (kt == "string" or kt == "number") and (vt == "string" or vt == "number" or vt == "boolean" or vt == "table") then
                enc(k, out)
                enc(val, out)
            end
        end
        out[#out + 1] = "}"
    else
        out[#out + 1] = "Z"
    end
end

function Ser.Encode(v)
    local out = {}
    enc(v, out)
    return table.concat(out)
end

local function dec(s, pos, depth)
    depth = (depth or 0) + 1
    if depth > 40 then error("too deep") end
    local c = s:sub(pos, pos)
    if c == "N" then
        local e = s:find(";", pos, true)
        if not e then error("number") end
        return tonumber(s:sub(pos + 1, e - 1)), e + 1
    elseif c == "S" then
        local colon = s:find(":", pos, true)
        if not colon then error("string") end
        local len = tonumber(s:sub(pos + 1, colon - 1))
        -- dĺžka musí byť celé nezáporné číslo (inak by sa čítanie vrátilo späť a zacyklilo)
        if not len or len < 0 or len % 1 ~= 0 or colon + len > #s then error("string len") end
        return s:sub(colon + 1, colon + len), colon + len + 1
    elseif c == "T" then
        return true, pos + 1
    elseif c == "F" then
        return false, pos + 1
    elseif c == "Z" then
        return nil, pos + 1
    elseif c == "{" then
        local t = {}
        pos = pos + 1
        while s:sub(pos, pos) ~= "}" do
            if pos > #s then error("unterminated table") end
            local k, v
            local before = pos
            k, pos = dec(s, pos, depth)
            v, pos = dec(s, pos, depth)
            if pos <= before then error("no progress") end
            if k == nil then error("nil key") end
            t[k] = v
        end
        return t, pos + 1
    end
    error("bad tag '" .. c .. "' at " .. pos)
end

function Ser.Decode(s)
    if type(s) ~= "string" or s == "" then return nil end
    local ok, v = pcall(dec, s, 1)
    if ok then return v end
    return nil
end

---------------------------------------------------------------------------
-- JSON (iba export)
---------------------------------------------------------------------------
local escMap = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }

local function jsonStr(s)
    local r = s:gsub('[%c"\\]', function(c)
        return escMap[c] or string.format("\\u%04x", c:byte())
    end)
    return '"' .. r .. '"'
end

local function isArray(t)
    local n = #t
    if n == 0 then return next(t) == nil end
    local count = 0
    for _ in pairs(t) do count = count + 1 end
    return count == n
end

local function jenc(v, out)
    local t = type(v)
    if t == "string" then
        out[#out + 1] = jsonStr(v)
    elseif t == "number" then
        out[#out + 1] = (v ~= v or v == math.huge or v == -math.huge) and "null" or tostring(v)
    elseif t == "boolean" then
        out[#out + 1] = tostring(v)
    elseif t == "table" then
        if isArray(v) then
            out[#out + 1] = "["
            for i = 1, #v do
                if i > 1 then out[#out + 1] = "," end
                jenc(v[i], out)
            end
            out[#out + 1] = "]"
        else
            out[#out + 1] = "{"
            local first = true
            for k, val in pairs(v) do
                if type(val) ~= "function" then
                    if not first then out[#out + 1] = "," end
                    first = false
                    out[#out + 1] = jsonStr(tostring(k))
                    out[#out + 1] = ":"
                    jenc(val, out)
                end
            end
            out[#out + 1] = "}"
        end
    else
        out[#out + 1] = "null"
    end
end

function Ser.ToJSON(v)
    local out = {}
    jenc(v, out)
    return table.concat(out)
end
