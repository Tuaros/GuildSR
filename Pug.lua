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
    local s = DB().active
    -- zabudnutá session (12 h od začiatku) sa ukončí sama, aby neprevzala ďalší guild raid
    if s and ns.Now() - (s.started or 0) > 12 * 3600 then
        Pug:End(true)
        ns:Print("Your PUG session (" .. ns.Loot:InstanceName(s.instance) .. ") was ended automatically after 12 hours.", "important")
        return nil
    end
    -- v guild raide: ak som v inštancii otvoreného guild raidu (a PUG je na inú inštanciu), PUG sa nepoužije
    if s then
        local here = ns.Loot.CurrentInstance and ns.Loot:CurrentInstance()
        if here and not ns.Loot:SameZone(here, s.instance) and ns.OpenRaids then
            for _, r in ipairs(ns:OpenRaids()) do
                if ns.Loot:SameZone(r.instance, here) then return nil end
            end
        end
    end
    return s
end

-- pripomienka po prihlásení, že beží PUG session
ns:On("GSR_READY", function()
    C_Timer.After(10, function()
        local s = DB().active
        if s then
            ns:Print("A PUG session is still active (" .. ns.Loot:InstanceName(s.instance) .. "). Rolls and !sr whispers use the PUG until you press End in the PUG tab.", "important")
        end
    end)
end)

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
    self:Broadcast()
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
    self:Broadcast(true)
    if ns.UI.selectedRaid == "pug" then ns.UI.selectedRaid = nil end
    if ns.Roll.current and ns.Roll.current.pug then ns.Roll:Cancel(true) end
    if not silent then ns:Print("PUG session ended. It is kept in the PUG history.", "important") end
    ns:Fire("GSR_STATE_CHANGED")
    C_Timer.After(2, function() Pug:SendReports() end)
end

---------------------------------------------------------------------------
-- Report PUG-u pre data ownera guildy: po skončení PUG-u ho addon pošle šepotom priamo
-- data ownerovi, keď sú obaja online (nič sa neposiela cez iných hráčov).
---------------------------------------------------------------------------
local function Compact(s)
    return { id = s.id, instance = s.instance, srCount = s.srCount, multiSR = s.multiSR, started = s.started,
        ended = s.ended, leader = s.leader, sr = s.sr, hr = s.hr, awards = s.awards }
end

-- ownerOnline: vieme, že data owner je práve online (napr. prišla od neho správa)
function Pug:SendReports(ownerOnline)
    if not IsInGuild() then return end
    local owner = ns:Leader()
    if not owner then return end
    local me = ns.PlayerName()
    for _, s in ipairs(DB().history) do
        if s.ended and not s.reported and ns.SameName(s.leader or me, me) then
            if ns.SameName(owner, me) then
                s.reported = true -- som data owner, report mám sám
            else
                local r = ns.roster[owner]
                if ownerOnline or (r and r.online and (not s.reportTry or ns.Now() - s.reportTry > 60)) then
                    s.reportTry = ns.Now()
                    local sess = s
                    -- nedoručené (data owner sa medzitým odhlásil): skúsiť znova pri ďalšej príležitosti
                    ns.Comm:Send("PUGREP", { s = Compact(s) }, "WHISPER", owner, nil, function() sess.reportTry = nil end)
                end
            end
        end
    end
end

-- data owner: uložené reporty PUG-ov od členov guildy
function Pug:Reports()
    GuildSRDB.pugReports = GuildSRDB.pugReports or {}
    return GuildSRDB.pugReports
end

ns.Comm:Register("PUGREP", function(d, sender, channel, rawSender)
    if channel ~= "WHISPER" or type(d) ~= "table" or type(d.s) ~= "table" then return end
    if not ns:Leader() or not ns:IsSource() or not ns.roster[sender] then return end
    local s = d.s
    if type(s.id) ~= "string" or not ns.LootData[s.instance] then return end
    s.from = sender
    s.got = ns.Now()
    s.awards = type(s.awards) == "table" and s.awards or {}
    s.sr = type(s.sr) == "table" and s.sr or {}
    local list = Pug:Reports()
    local dup = false
    for i, x in ipairs(list) do
        if x.id == s.id and ns.SameName(x.from or "", sender) then list[i] = s dup = true end
    end
    if not dup then
        table.insert(list, 1, s)
        while #list > 50 do table.remove(list) end
        ns:Print(string.format("PUG report from %s: %s %s - %d awarded. See the PUG tab.", sender,
            ns.Loot:InstanceName(s.instance), date("%d.%m.", s.started or 0), #s.awards), "important")
        ns:Fire("GSR_STATE_CHANGED")
    end
    ns.Comm:Send("PUGREPACK", { id = s.id }, "WHISPER", rawSender or sender)
end)

ns.Comm:Register("PUGREPACK", function(d, sender, channel)
    if channel ~= "WHISPER" or type(d) ~= "table" or type(d.id) ~= "string" then return end
    if not ns:Leader() or not ns.SameName(sender, ns:Leader()) then return end
    for _, s in ipairs(DB().history) do
        if s.id == d.id then s.reported = true end
    end
end)

-- data owner prišiel online / prihlásil sa: poslať neodoslané reporty
local lastRosterTry = 0
ns:On("GSR_ROSTER", function()
    if GetTime() - lastRosterTry < 30 then return end
    lastRosterTry = GetTime()
    Pug:SendReports()
end)

function Pug:SetLocked(locked)
    local s = self:Active()
    if not s then return end
    s.status = locked and "locked" or "open"
    self:Broadcast()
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

-- Koľkokrát má hráč item v SR (pri "multi SR" = počet rollov, počíta sa najvyšší)
function Pug:Counts(itemID)
    local s = self:Active()
    local out = {}
    if not s then return out end
    for name, items in pairs(s.sr) do
        for _, id in ipairs(items) do
            if id == itemID then out[name] = (out[name] or 0) + 1 end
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
    self:Say("[GuildSR] Loot: SR rolls first, then /roll 100 main spec, /roll 99 off spec, /roll 98 gold (to sell). !sr list = your SR, !sr remove <item>.")
    if s.multiSR then
        self:Say("[GuildSR] You may SR the same item more times: each SR = one more /roll, your highest roll counts.")
    end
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
    local parts, cnt, order = {}, {}, {}
    for _, id in ipairs(s.sr[name] or {}) do
        if not cnt[id] then table.insert(order, id) end
        cnt[id] = (cnt[id] or 0) + 1
    end
    for _, id in ipairs(order) do table.insert(parts, ItemText(id) .. (cnt[id] > 1 and (" x" .. cnt[id]) or "")) end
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
            if has and not s.multiSR then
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
            -- veľké celé čísla (Discord ID) ako text: Lua 5.1 by ich zaokrúhlil
            if #num >= 15 and num:match("^%-?%d+$") then return num end
            return tonumber(num)
        end
    end
    return value()
end
ns.JsonDecode = JsonDecode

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
    local meta = type(data.metadata) == "table" and data.metadata or {}
    return sr, hr, { instances = meta.instances, max = tonumber(meta.maxReservesPerPlayer) }
end

-- softres.it názov inštancie ("barrowdeeps") -> kľúč v GuildSR
local function MatchInstance(name)
    if type(name) ~= "string" then return nil end
    local q = name:lower():gsub("[^%a]", "")
    for _, key in ipairs(ns.Loot:Instances()) do
        local nm = ns.Loot:InstanceName(key):lower():gsub("[^%a]", ""):gsub("^the", "")
        if q == nm or q:find(nm, 1, true) or nm:find(q, 1, true) or q == key:lower() then return key end
    end
    return nil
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
    local idCol, nameCol
    for line in text:gmatch("[^\r\n]+") do
        local seg = SplitCSV(line)
        if not cols then
            cols = {}
            for i, h in ipairs(seg) do cols[strtrim(h):lower():gsub("%s+", "")] = i end
            -- softres.it CSV: "Item ID" + "Raider Name" (starší formát: ItemId + Name)
            idCol = cols.itemid or cols.item
            nameCol = cols.raidername or cols.name
            if not idCol or not nameCol then return nil, "CSV needs 'Item ID' and 'Raider Name' columns." end
        else
            local id = tonumber(seg[idCol])
            local name = Norm(seg[nameCol])
            if id and name then
                sr[name] = sr[name] or {}
                table.insert(sr[name], id)
            end
        end
    end
    return sr, {}, {}
end

-- Vráti počet hráčov, počet HR alebo nil + chybu
-- defaults = { inst, srCount, rollTime, multi } - keď ešte session nebeží, import ju spustí sám
function Pug:Import(text, defaults)
    local s = self:Active()
    text = strtrim(text or "")
    if text == "" then return nil, "Paste the export from softres.it first." end
    local sr, hr, meta
    if text:find(",") and text:find("\n") then
        sr, hr, meta = ImportCSV(text)
    else
        local ok, a, b, c = pcall(ImportGargul, text)
        if not ok then return nil, "Import failed: " .. tostring(a) end
        sr, hr, meta = a, b, c
    end
    if not sr then return nil, hr end
    -- inštancia a počet SR zo softres (Gargul export ich obsahuje)
    meta = meta or {}
    local inst = type(meta.instances) == "table" and MatchInstance(meta.instances[1])
    if not s then
        defaults = defaults or {}
        local count = meta.max or defaults.srCount or 1
        for _, items in pairs(sr) do count = math.max(count, #items) end
        self:Start(inst or defaults.inst or ns.Loot:Instances()[1], count)
        s = self:Active()
        s.rollTime = defaults.rollTime
        s.multiSR = defaults.multi or nil
    end
    if inst and inst ~= s.instance then
        s.instance = inst
        ns:Print("PUG instance set to " .. ns.Loot:InstanceName(inst) .. " (from softres.it).", "important")
    end
    if meta.max and meta.max > s.srCount then s.srCount = math.min(5, meta.max) end
    C_Timer.After(0.5, function() Pug:Broadcast() end)
    local players = 0
    for name, items in pairs(sr) do
        local key = self:FindName(name) or name
        -- rovnaký item viackrát (softres "extra reserve") -> raz
        -- rovnaký item viackrát (softres "extra reserve") -> viac rollov (best of N)
        local seen, clean = {}, {}
        for _, id in ipairs(items) do
            if seen[id] then s.multiSR = true end
            seen[id] = true
            table.insert(clean, id)
        end
        if #clean > s.srCount then s.srCount = math.min(5, #clean) end
        s.sr[key] = clean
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

---------------------------------------------------------------------------
-- Hráči s GuildSR v PUGu: SR cez záložku My SR
--   vedúci -> skupina:  PUGINFO {inst, n, st, id}         (o session)
--   hráč   -> skupina:  PUGREQ                            (je tu PUG?)
--   hráč   -> vedúci:   PUGSR {items}                     (moje SR)
--   vedúci -> hráč:     PUGACK {items, err}               (uložené SR / chyba)
---------------------------------------------------------------------------
Pug.remote = nil

function Pug:Broadcast(ended)
    local s = self:Active()
    local ch = ns.Comm:GroupChannel()
    if not ch then return end
    if ended then
        ns.Comm:Send("PUGINFO", { ended = true }, ch)
    elseif s then
        ns.Comm:Send("PUGINFO", { inst = s.instance, n = s.srCount, st = s.status, id = s.id, m = s.multiSR or nil }, ch)
    end
end

-- Falošný "raid" pre stránku My SR (id = "pug")
function Pug:RemoteRaid()
    local me = ns.PlayerName()
    local s = self:Active()
    if s then
        local key = self:FindName(me)
        return { id = "pug", pug = true, multi = s.multiSR, instance = s.instance, srCount = s.srCount, status = s.status,
            sr = { [me] = key and s.sr[key] or nil }, created = s.started, date = s.started, leader = me,
            attendance = {}, awarded = {}, drops = {}, awards = {} }
    end
    local r = self.remote
    if r then
        return { id = "pug", pug = true, multi = r.multi, instance = r.inst, srCount = r.n or 1, status = r.st or "open",
            sr = { [me] = r.mySR }, created = r.started, date = r.started, leader = r.leader,
            attendance = {}, awarded = {}, drops = {}, awards = {} }
    end
    return nil
end

function Pug:AckText()
    local r = self.remote
    if self:Active() then return "|cff4ade80Saved.|r" end
    if not r then return "" end
    if r.err then return "|cfff87171" .. r.err .. "|r" end
    if r.waiting then return "|cfffacc15Sent - waiting for " .. r.leader .. "...|r" end
    if r.mySR then return "|cff4ade80Confirmed by " .. r.leader .. "|r" end
    return ""
end

-- Overenie a uloženie SR od hráča (rovnaké pravidlá ako šepot)
local function ApplyPlayerSR(s, name, items)
    if s.status == "locked" then return nil, "SRs are locked." end
    if type(items) ~= "table" then return nil, "bad list" end
    local seen, clean = {}, {}
    for _, id in ipairs(items) do
        id = tonumber(id)
        if id and (s.multiSR or not seen[id]) then
            if s.hr[id] then return nil, ItemText(id) .. " is hard reserved." end
            seen[id] = true
            table.insert(clean, id)
        end
    end
    if #clean > s.srCount then return nil, "maximum " .. s.srCount .. " SR." end
    Pug:SetSR(name, clean, "addon")
    return clean
end

function Pug:SubmitMySR(items)
    local s = self:Active()
    local me = ns.PlayerName()
    if s then
        local ok, err = ApplyPlayerSR(s, me, items)
        if ok then ns:Print("PUG SR saved (" .. #ok .. ").", "important") else ns:Print(err, "important") end
        return
    end
    local r = self.remote
    if not r then ns:Print("No PUG session in your group.", "important") return end
    r.waiting, r.err = true, nil
    ns.Comm:Send("PUGSR", { items = items }, "WHISPER", r.leader)
    ns:Print("SR sent to " .. r.leader .. " (PUG).", "important")
    ns:Fire("GSR_STATE_CHANGED")
end

ns.Comm:Register("PUGINFO", function(d, sender, _, rawSender)
    if type(d) ~= "table" then return end
    if Pug:Active() then return end
    if not ns.Roll.IsGroupLead(sender) then return end
    if d.ended then
        if Pug.remote and ns.SameName(Pug.remote.leader, sender) then
            Pug.remote = nil
            if ns.UI.selectedRaid == "pug" then ns.UI.selectedRaid = nil end
        end
    else
        local r = Pug.remote
        if not r or r.id ~= d.id then
            r = { started = ns.Now() }
            Pug.remote = r
            ns:Print(sender .. " runs a PUG with GuildSR: " .. ns.Loot:InstanceName(d.inst) .. ". Pick your SR in the My SR tab (or whisper !sr [item]).", "important")
        end
        r.inst, r.n, r.st, r.id, r.leader, r.multi = d.inst, tonumber(d.n) or 1, d.st, d.id, rawSender or sender, d.m and true or false
        if type(d.mySR) == "table" then r.mySR = d.mySR end
    end
    ns:Fire("GSR_STATE_CHANGED")
end)

ns.Comm:Register("PUGREQ", function(_, sender, _, rawSender)
    local s = Pug:Active()
    if not s then return end
    local key = Pug:FindName(sender)
    ns.Comm:Send("PUGINFO", { inst = s.instance, n = s.srCount, st = s.status, id = s.id, m = s.multiSR or nil, mySR = key and s.sr[key] or nil }, "WHISPER", rawSender or sender)
end)

ns.Comm:Register("PUGSR", function(d, sender, _, rawSender)
    local s = Pug:Active()
    if not s or type(d) ~= "table" then return end
    -- iba hráči v mojej skupine
    local inGroup = false
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do if ns.SameName(m.name, sender) then inGroup = true end end
    if not inGroup then return end
    local ok, err = ApplyPlayerSR(s, sender, d.items)
    if ok then ns:Print(sender .. " (PUG) SR via addon: " .. SRLine(s, Pug:FindName(sender) or sender)) end
    ns.Comm:Send("PUGACK", { items = ok, err = err }, "WHISPER", rawSender or sender)
end)

ns.Comm:Register("PUGACK", function(d, sender)
    local r = Pug.remote
    if not r or type(d) ~= "table" or not ns.SameName(r.leader, sender) then return end
    r.waiting = nil
    if d.err then
        r.err = d.err
        ns:Print("PUG SR rejected by " .. sender .. ": " .. d.err, "important")
    else
        r.err = nil
        r.mySR = d.items or {}
        ns:Print("PUG SR confirmed by " .. sender .. ".", "important")
    end
    ns:Fire("GSR_STATE_CHANGED")
end)

-- Pri zmene skupiny: vedúci pošle info (noví hráči), ostatní sa spýtajú, či tu beží PUG
local rosterTimer
ns:On("GROUP_ROSTER_UPDATE", function()
    if rosterTimer then return end
    rosterTimer = C_Timer.NewTimer(4, function()
        rosterTimer = nil
        if not IsInGroup() then Pug.remote = nil ns:Fire("GSR_STATE_CHANGED") return end
        -- vedúci PUGu odišiel zo skupiny
        if Pug.remote and not ns.LootMaster:UnitOf(Pug.remote.leader) then
            Pug.remote = nil
            ns:Fire("GSR_STATE_CHANGED")
        end
        if Pug:Active() then
            Pug:Broadcast()
        elseif not Pug.remote then
            local ch = ns.Comm:GroupChannel()
            if ch then ns.Comm:Send("PUGREQ", {}, ch) end
        end
    end)
end)
