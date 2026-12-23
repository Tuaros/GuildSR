-- GuildSR - PUG režim: SR pre skupinu poskladanú z worldu
-- Všetko je iba lokálne (neposiela sa do guildy, nemení guildové body).
-- SR prichádzajú šepotom (!sr), importom zo softres.it alebo ich pridá vedúci ručne.
-- Hard reserve = item ide konkrétnemu hráčovi bez rollu.
local ADDON, ns = ...

local Pug = {}
ns.Pug = Pug

local MAX_HISTORY = 10

local function DB()
    GuildSRDB.pug = GuildSRDB.pug or { history = {} }
    GuildSRDB.pug.history = GuildSRDB.pug.history or {}
    return GuildSRDB.pug
end

function Pug:Active()
    return DB().active
end

function Pug:History()
    return DB().history
end

-- Mená v PUGu: bez realmu, prvé písmeno veľké (softres mená bývajú malými písmenami)
local function Norm(name)
    if type(name) ~= "string" then return nil end
    name = strtrim(ns.StripRealm(name) or name)
    if name == "" then return nil end
    return name:sub(1, 1):upper() .. name:sub(2)
end
Pug.Norm = Norm

-- Nájde kľúč hráča v SR zozname (toleruje krstné meno / veľké písmená)
function Pug:FindName(name)
    local s = self:Active()
    if not s or not name then return nil end
    if s.sr[name] then return name end
    for n in pairs(s.sr) do
        if ns.SameName(n, name) then return n end
    end
    return nil
end

function Pug:Start(inst, srCount)
    local db = DB()
    if db.active then self:End(true) end
    db.active = {
        id = tostring(ns.Now()), instance = inst, srCount = math.max(1, math.min(5, tonumber(srCount) or 1)),
        started = ns.Now(), status = "open", leader = ns.PlayerName(),
        sr = {}, srFrom = {}, hr = {}, awards = {},
    }
    ns:Print("PUG session started: " .. ns.Loot:InstanceName(inst) .. ".", "important")
    ns:Fire("GSR_STATE_CHANGED")
end

function Pug:End(silent)
    local db = DB()
    local s = db.active
    if not s then return end
    s.ended = ns.Now()
    table.insert(db.history, 1, s)
    while #db.history > MAX_HISTORY do table.remove(db.history) end
    db.active = nil
    if ns.Roll.current and ns.Roll.current.pug then ns.Roll:Cancel(true) end
    if not silent then ns:Print("PUG session ended. It is kept in the PUG history.", "important") end
    ns:Fire("GSR_STATE_CHANGED")
end

function Pug:SetLocked(locked)
    local s = self:Active()
    if not s then return end
    s.status = locked and "locked" or "open"
    ns:Fire("GSR_STATE_CHANGED")
end

function Pug:SetSR(name, items, from)
    local s = self:Active()
    if not s then return false, "no PUG session" end
    name = self:FindName(name) or Norm(name)
    if not name then return false, "bad name" end
    if #items == 0 then
        s.sr[name] = nil
        s.srFrom[name] = nil
    else
        s.sr[name] = items
        s.srFrom[name] = from or s.srFrom[name] or "leader"
    end
    ns:Fire("GSR_STATE_CHANGED")
    return true
end

-- Hard reserve: item ide hráčovi bez rollu (forName môže byť prázdne = "pre vedúceho / nikto nerolluje")
function Pug:AddHR(itemID, forName, note)
    local s = self:Active()
    if not s or not itemID then return end
    s.hr[itemID] = { name = Norm(forName) or s.leader, note = note }
    ns:Fire("GSR_STATE_CHANGED")
end

function Pug:RemoveHR(itemID)
    local s = self:Active()
    if not s then return end
    s.hr[itemID] = nil
    ns:Fire("GSR_STATE_CHANGED")
end

function Pug:HRFor(itemID)
    local s = self:Active()
    return s and s.hr[itemID]
end

-- SR hráči pre item (bonus 0 - v PUGu nie sú body)
function Pug:Holders(itemID)
    local s = self:Active()
    local out = {}
    if not s then return out end
    for name, items in pairs(s.sr) do
        for _, id in ipairs(items) do
            if id == itemID then out[name] = 0 end
        end
    end
    return out
end

function Pug:RecordAward(itemID, name, how)
    local s = self:Active()
    if not s then return end
    table.insert(s.awards, { item = itemID, winner = name, how = how, t = ns.Now(), status = "awarded" })
    ns:Fire("GSR_STATE_CHANGED")
end

-- Členovia skupiny (mená)
function Pug:GroupNames()
    local out = {}
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do table.insert(out, m.name) end
    return out
end

---------------------------------------------------------------------------
-- Oznámenia do raidu
---------------------------------------------------------------------------
local SendChat = function(msg, ch)
    local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    fn(msg, ch)
end

function Pug:Say(text, warn)
    local ch = ns.Comm:GroupChannel()
    if not ch then ns:Print(text) return end
    if warn and ch == "RAID" and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        SendChat(text, "RAID_WARNING")
    else
        SendChat(text, ch)
    end
end

function Pug:PostRules()
    local s = self:Active()
    if not s then return end
    local me = ns.PlayerName()
    self:Say(string.format("SR run: %s - %d SR per player. Whisper %s: !sr [item]", ns.Loot:InstanceName(s.instance), s.srCount, me), true)
    self:Say("[GuildSR] Loot: SR rolls first, then /roll 100 main spec, /roll 99 off spec. !sr list = your SR, !sr remove <item>.")
    local hr = {}
    for id, e in pairs(s.hr) do
        local _, link = ns.ItemInfo(id)
        table.insert(hr, (link or ("item " .. id)) .. (e.name and (" (" .. e.name .. ")") or ""))
    end
    if #hr > 0 then
        local line = "[GuildSR] Hard reserved (no roll): "
        for i, txt in ipairs(hr) do
            if #line + #txt > 240 then
                self:Say(line)
                line = "[GuildSR] Hard reserved: "
            end
            line = line .. txt .. (i < #hr and ", " or "")
        end
        self:Say(line)
    end
end

function Pug:Remind()
    local s = self:Active()
    if not s then return end
    local n = 0
    for _, name in ipairs(self:GroupNames()) do
        if not self:FindName(name) and not ns.SameName(name, ns.PlayerName()) then
            ns.SendWhisper(string.format("[GuildSR] SR run %s: whisper me !sr [item] to soft-reserve (%d SR). !sr help for more.",
                ns.Loot:InstanceName(s.instance), s.srCount), name)
            n = n + 1
        end
    end
    ns:Print(n > 0 and ("Reminder sent to " .. n .. " players without SR.") or "Everyone in the group has an SR.", "important")
end

---------------------------------------------------------------------------
-- Šepot !sr v PUG režime
---------------------------------------------------------------------------
local function ItemText(id)
    local _, link = ns.ItemInfo(id)
    return link or (ns.Loot:ItemName(id) or ("item " .. id))
end

local function SRLine(s, name)
    local parts = {}
    for _, id in ipairs(s.sr[name] or {}) do table.insert(parts, ItemText(id)) end
    return string.format("%s: %s [%d/%d]%s", ns.Loot:InstanceName(s.instance),
        #parts > 0 and table.concat(parts, ", ") or "no SR", #(s.sr[name] or {}), s.srCount,
        s.status == "locked" and " (locked)" or "")
end

-- Vráti itemID alebo nil + chyba. V PUGu sa prijme aj link itemu, ktorý nie je v tabuľke.
local function FindItem(s, text)
    local linkID = tonumber(text:match("item:(%d+)"))
    if linkID then return linkID end
    local query = strtrim(text):lower()
    local exact, partial = {}, {}
    for _, e in ipairs(ns.Loot:GetItems(s.instance)) do
        local nm = (ns.Loot:ItemName(e.id) or ""):lower()
        if nm == query then table.insert(exact, e.id)
        elseif query ~= "" and nm:find(query, 1, true) then table.insert(partial, e.id) end
    end
    local list = #exact > 0 and exact or partial
    if #list == 0 then return nil, "no item matches \"" .. text .. "\". Shift-click the item link instead." end
    if #list > 1 then
        local names = {}
        for i = 1, math.min(4, #list) do table.insert(names, ns.Loot:ItemName(list[i]) or tostring(list[i])) end
        return nil, "more items match: " .. table.concat(names, ", ") .. ". Be more specific."
    end
    return list[1]
end

function Pug:HandleWhisper(rest, sender, reply)
    local s = self:Active()
    local lower = rest:lower()
    if lower == "" or lower == "help" or lower == "?" then
        reply("SR: !sr <item name or link> | !sr remove <item> | !sr clear | !sr list")
        return
    end
    local key = self:FindName(sender) or Norm(sender)
    if lower == "list" then reply(SRLine(s, key)) return end
    if s.status == "locked" then reply("SRs are locked. " .. SRLine(s, key)) return end
    if lower == "clear" then
        self:SetSR(key, {}, "whisper")
        reply("your SR was cleared.")
        return
    end
    local removeText = rest:match("^[rR][eE][mM][oO][vV][eE]%s+(.+)$") or rest:match("^[dD][eE][lL]%s+(.+)$")
    if removeText then
        local id, err = FindItem(s, removeText)
        if not id then reply(err) return end
        local new, found = {}, false
        for _, x in ipairs(s.sr[key] or {}) do if x == id then found = true else table.insert(new, x) end end
        if not found then reply(ItemText(id) .. " is not in your SR.") return end
        self:SetSR(key, new, "whisper")
        reply("removed. " .. SRLine(s, key))
        return
    end
    local pieces = {}
    if rest:find("item:") then
        for id in rest:gmatch("item:(%d+)") do table.insert(pieces, "item:" .. id) end
    else
        for part in rest:gmatch("[^,;]+") do
            part = strtrim(part)
            if part ~= "" then table.insert(pieces, part) end
        end
    end
    local cur = ns.DeepCopy(s.sr[key] or {})
    local added = false
    for _, piece in ipairs(pieces) do
        local id, err = FindItem(s, piece)
        if not id then
            reply(err)
        else
            local has = false
            for _, x in ipairs(cur) do if x == id then has = true end end
            local hr = s.hr[id]
            if has then
                reply(ItemText(id) .. " is already in your SR.")
            elseif hr then
                reply(ItemText(id) .. " is hard reserved" .. (hr.name and (" for " .. hr.name) or "") .. " - pick another item.")
            elseif #cur >= s.srCount then
                reply(string.format("your SR is full (%d/%d). Use !sr remove <item> first. %s", #cur, s.srCount, SRLine(s, key)))
            else
                table.insert(cur, id)
                added = true
            end
        end
    end
    if added then
        self:SetSR(key, cur, "whisper")
        reply("OK! " .. SRLine(s, key))
        ns:Print(key .. " (PUG) SR: " .. SRLine(s, key))
    end
end

---------------------------------------------------------------------------
-- Import zo softres.it: "Gargul export" (base64 + zlib + JSON) alebo CSV
---------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64MAP = {}
for i = 1, #B64 do B64MAP[B64:byte(i)] = i - 1 end
B64MAP[("-"):byte()] = 62
B64MAP[("_"):byte()] = 63

local function Base64Decode(str)
    str = str:gsub("[^%w%+/%-_=]", "")
    local out, buf, bits = {}, 0, 0
    for i = 1, #str do
        local c = str:byte(i)
        if c == 61 then break end -- '='
        local v = B64MAP[c]
        if v then
            buf = buf * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local byte = math.floor(buf / 2 ^ bits) % 256
                out[#out + 1] = string.char(byte)
                buf = buf % 2 ^ bits
            end
        end
    end
    return table.concat(out)
end

-- Malý JSON dekóder (stačí na softres export)
local function JsonDecode(str)
    local pos = 1
    local function ws() pos = str:find("[^%s]", pos) or (#str + 1) end
    local value
    local function err(msg) error("JSON: " .. msg .. " at " .. pos) end
    local function parseString()
        pos = pos + 1
        local out = {}
        while true do
            local c = str:sub(pos, pos)
            if c == "" then err("unterminated string") end
            if c == '"' then pos = pos + 1 break end
            if c == "\\" then
                local n = str:sub(pos + 1, pos + 1)
                local map = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
                if n == "u" then
                    local code = tonumber(str:sub(pos + 2, pos + 5), 16) or 63
                    if code < 128 then out[#out + 1] = string.char(code)
                    elseif code < 2048 then
                        out[#out + 1] = string.char(192 + math.floor(code / 64), 128 + code % 64)
                    else
                        out[#out + 1] = string.char(224 + math.floor(code / 4096), 128 + math.floor(code / 64) % 64, 128 + code % 64)
                    end
                    pos = pos + 6
                else
                    out[#out + 1] = map[n] or n
                    pos = pos + 2
                end
            else
                out[#out + 1] = c
                pos = pos + 1
            end
        end
        return table.concat(out)
    end
    function value()
        ws()
        local c = str:sub(pos, pos)
        if c == "{" then
            pos = pos + 1
            local t = {}
            ws()
            if str:sub(pos, pos) == "}" then pos = pos + 1 return t end
            while true do
                ws()
                if str:sub(pos, pos) ~= '"' then err("key expected") end
                local k = parseString()
                ws()
                if str:sub(pos, pos) ~= ":" then err(": expected") end
                pos = pos + 1
                t[k] = value()
                ws()
                local d = str:sub(pos, pos)
                pos = pos + 1
                if d == "}" then return t end
                if d ~= "," then err(", expected") end
            end
        elseif c == "[" then
            pos = pos + 1
            local t = {}
            ws()
            if str:sub(pos, pos) == "]" then pos = pos + 1 return t end
            while true do
                t[#t + 1] = value()
                ws()
                local d = str:sub(pos, pos)
                pos = pos + 1
                if d == "]" then return t end
                if d ~= "," then err(", expected") end
            end
        elseif c == '"' then
            return parseString()
        elseif str:sub(pos, pos + 3) == "true" then pos = pos + 4 return true
        elseif str:sub(pos, pos + 4) == "false" then pos = pos + 5 return false
        elseif str:sub(pos, pos + 3) == "null" then pos = pos + 4 return nil
        else
            local num = str:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
            if not num or num == "" then err("unexpected character") end
            pos = pos + #num
            return tonumber(num)
        end
    end
    return value()
end

local function ImportGargul(text)
    local LibDeflate = LibStub and LibStub:GetLibrary("LibDeflate", true)
    if not LibDeflate then return nil, "LibDeflate is missing." end
    local raw = Base64Decode(text)
    local inflated = LibDeflate:DecompressZlib(raw)
    if not inflated then return nil, "Could not unpack the data. Copy the whole 'Gargul Export' text from softres.it." end
    local ok, data = pcall(JsonDecode, inflated)
    if not ok or type(data) ~= "table" or type(data.softreserves) ~= "table" then
        return nil, "Unknown data. Use the 'Gargul Export' button on softres.it."
    end
    local sr, hr = {}, {}
    for _, e in pairs(data.softreserves) do
        local name = Norm(e.name)
        if name and type(e.items) == "table" then
            for _, it in pairs(e.items) do
                local id = tonumber(type(it) == "table" and it.id or it)
                if id then
                    sr[name] = sr[name] or {}
                    table.insert(sr[name], id)
                end
            end
        end
    end
    for _, e in pairs(data.hardreserves or {}) do
        local id = tonumber(e.id)
        if id then hr[id] = { name = Norm(e["for"]), note = e.note } end
    end
    return sr, hr
end

local function SplitCSV(line)
    local out, cur, inq = {}, {}, false
    for i = 1, #line do
        local c = line:sub(i, i)
        if c == '"' then inq = not inq
        elseif c == "," and not inq then out[#out + 1] = table.concat(cur) cur = {}
        else cur[#cur + 1] = c end
    end
    out[#out + 1] = table.concat(cur)
    return out
end

local function ImportCSV(text)
    local cols, sr = nil, {}
    for line in text:gmatch("[^\r\n]+") do
        local seg = SplitCSV(line)
        if not cols then
            cols = {}
            for i, h in ipairs(seg) do cols[strtrim(h):lower()] = i end
            if not (cols.itemid or cols.item) or not cols.name then return nil, "CSV needs ItemId and Name columns." end
        else
            local id = tonumber(seg[cols.itemid or cols.item])
            local name = Norm(seg[cols.name])
            if id and name then
                sr[name] = sr[name] or {}
                table.insert(sr[name], id)
            end
        end
    end
    return sr, {}
end

-- Vráti počet hráčov, počet HR alebo nil + chybu
function Pug:Import(text)
    local s = self:Active()
    if not s then return nil, "Start a PUG session first." end
    text = strtrim(text or "")
    if text == "" then return nil, "Paste the export from softres.it first." end
    local sr, hr
    if text:find(",") and text:find("\n") then
        sr, hr = ImportCSV(text)
    else
        local ok, a, b = pcall(ImportGargul, text)
        if not ok then return nil, "Import failed: " .. tostring(a) end
        sr, hr = a, b
    end
    if not sr then return nil, hr end
    local players = 0
    for name, items in pairs(sr) do
        local key = self:FindName(name) or name
        s.sr[key] = items
        s.srFrom[key] = "softres"
        players = players + 1
    end
    local nhr = 0
    for id, e in pairs(hr or {}) do
        s.hr[id] = { name = e.name or s.leader, note = e.note }
        nhr = nhr + 1
    end
    ns:Fire("GSR_STATE_CHANGED")
    return players, nhr
end
