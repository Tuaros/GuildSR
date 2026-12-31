-- GuildSR - komunikácia medzi addonmi (addon správy cez GUILD / RAID kanál)
--
-- Správy:
--   HELLO {rev,orev}    - po prihlásení: "mám verziu dát X" (orev = počet zmien od officerov)
--   FULL  {state,force} - officer pošle celé dáta (iba od officera sa prijmú, komprimované)
--   OP    {op...}       - jedna zmena (pozri Ops.lua)
--   ROLL / ROLLEND      - informácia o prebiehajúcom rolle (pre okno u hráčov)
local ADDON, ns = ...

local Comm = {}
ns.Comm = Comm

local PREFIX = "GuildSR"
local CHUNK = 230
-- Odosielanie: tri pruhy a vlastné počítadlo limitu hry (10 správ naraz, potom ~1 za sekundu na prefix).
--   urgent - rolly, break, zmeny dát (OP, v pôvodnom poradí) a ohlásenie FULLFOR
--   normal - ostatné malé správy (ACK, HELLO, CD...)
--   bulk   - veľké správy (FULL, BACKUP, SUSYNC, RAIDDATA): po celých správach, najmenšia prvá,
--            dve veľké sa nestriedajú (príjemca by ich nestihol poskladať), 3 "tokeny" nechá pre ostatné
local urgent = {}   -- časti správ
local normal = {}   -- časti správ
local bulk = {}     -- celé správy { parts, pos, lazy, kind, channel, target, onDone, onFail }
local bulkCur       -- veľká správa, ktorá sa práve posiela
local sending = false
local BULK = { FULL = true, SUSYNC = true, RAIDDATA = true, BACKUP = true }
local URGENT = { ROLL = true, ROLLEND = true, BREAK = true, OP = true, FULLFOR = true }
local SMALL_BULK = 20   -- malá veľká správa (napr. SUSYNC) smie predbehnúť rozposielanú veľkú
local BURST, RESERVE = 10, 3
local tokens, tokT = BURST, GetTime()
local function refill()
    local now = GetTime()
    tokens = math.min(BURST, tokens + (now - tokT))
    tokT = now
end
Comm.lanes = { urgent = urgent, normal = normal, bulk = bulk } -- pre testy
-- tieto správy sa prijmú iba z guild kanála (odosielateľ je určite člen guildy)
local GUILD_ONLY = { OP = true, HELLO = true, SUREQ = true, SUSYNC = true, REQSR = true, FULLFOR = true,
    RAIDREQ = true, RAIDDATA = true, BACKREQ = true, LEADREQ = true, LEADOK = true, LEADREADY = true, FRESHREQ = true }
-- FULL príde buď celej guilde, alebo šepotom iba tomu, kto ho potrebuje
local GUILD_OR_WHISPER = { FULL = true, ACK = true, SUACK = true, BACKUP = true }
-- od hráča z iného realmu (cross-realm skupina) iba toto
local FOREIGN_OK = { PUGINFO = true, PUGREQ = true, PUGSR = true, PUGACK = true, VER = true, VERR = true, RCINFO = true, BREAK = true, CD = true, CDREQ = true, HSPOS = true, HSHOT = true }
local LD = LibStub and LibStub:GetLibrary("LibDeflate", true)
local inbox = {}
local msgCounter = 0

local SUCCESS = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0

-- výsledok odoslania: "ok", "throttle" (limit hry), "retry" (dočasná chyba) alebo "fail" (nemá zmysel opakovať)
local R = Enum and Enum.SendAddonMessageResult or {}
local FAIL = { [R.InvalidPrefix or 1] = true, [R.InvalidMessage or 2] = true, [R.InvalidChatType or 4] = true,
    [R.NotInGroup or 5] = true, [R.TargetRequired or 6] = true, [R.InvalidChannel or 7] = true,
    [R.NotInGuild or 10] = true, [R.TargetOffline or 12] = true }
local THROTTLE = { [R.AddonMessageThrottle or 3] = true, [R.ChannelThrottle or 8] = true }
local function rawSend(text, channel, target)
    local ok, r = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel, target)
    if not ok then return "fail" end
    if r == nil or r == true or r == SUCCESS then return "ok" end
    if type(r) == "number" and FAIL[r] then return "fail" end
    if type(r) == "number" and THROTTLE[r] then return "throttle" end
    return "retry"
end
Comm._rawSend = rawSend

local Chunks -- dopredu

local function call(fn, ...) if fn then pcall(fn, ...) end end

-- zahodiť celú správu (všetky jej časti) z pruhu urgent / normal
local function dropMessage(q, mid)
    local failFn, doneFn
    for i = #q, 1, -1 do
        if q[i].mid == mid then
            failFn = failFn or q[i].onFail
            doneFn = doneFn or q[i].onDone
            table.remove(q, i)
        end
    end
    call(doneFn, false)
    call(failFn)
end

local function removeBulk(m, ok)
    for i = #bulk, 1, -1 do if bulk[i] == m then table.remove(bulk, i) end end
    if bulkCur == m then bulkCur = nil end
    call(m.onDone, ok and true or false)
    if not ok then call(m.onFail) end
end

local pump
local function later(sec)
    C_Timer.After(math.max(0.05, sec), pump)
end

-- spoločné spracovanie výsledku odoslania jednej časti; vráti true, ak sa časť odoslala
local function handleResult(res, item, isWhisper)
    if res == "ok" then
        tokens = tokens - 1
        return "ok"
    elseif res == "throttle" then
        -- limit hry: počkať, kým sa obnoví (nepočíta sa do pokusov, iba poistka proti nekonečnu)
        tokens = 0
        item.thr = (item.thr or 0) + 1
        if item.thr > 300 then return "fail" end
        return "wait"
    elseif res == "retry" then
        item.tries = (item.tries or 0) + 1
        if item.tries > (isWhisper and 3 or 30) then return "fail" end
        return "wait"
    end
    return "fail"
end

-- vybrať veľkú správu: rozposielaná veľká pokračuje, malá ju smie predbehnúť, inak najmenšia
local function pickBulk()
    local function left(m) return m.parts and (#m.parts - m.pos + 1) or math.huge end
    if bulkCur then
        for _, m in ipairs(bulk) do
            if m ~= bulkCur and m.parts and left(m) <= SMALL_BULK then return m end
        end
        for _, m in ipairs(bulk) do if m == bulkCur then return m end end
        bulkCur = nil
    end
    local best
    for _, m in ipairs(bulk) do
        if not best or left(m) < left(best) then best = m end
    end
    return best
end

local function pumpInner()
    refill()
    local q = (#urgent > 0 and urgent) or (#normal > 0 and normal) or nil
    if q then
        local item = q[1]
        if item.lazy then
            -- obsah (napr. roll s aktuálnym časom) sa vytvorí až tesne pred odoslaním
            local okb, data = pcall(item.lazy)
            table.remove(q, 1)
            if okb and data ~= nil then
                local parts = Chunks(item.kind, data, item.channel, item.target, item.onDone, item.onFail)
                for i = #parts, 1, -1 do table.insert(q, 1, parts[i]) end
            else
                call(item.onDone, false)
            end
            return pump()
        end
        if tokens < 1 then return later(1 - tokens) end
        local r = handleResult(rawSend(item.text, item.channel, item.target), item, item.channel == "WHISPER")
        if r == "ok" then
            table.remove(q, 1)
            call(item.onDone, true)
            return later(0.1)
        elseif r == "wait" then
            return later(1.2)
        end
        dropMessage(q, item.mid)
        return later(0.1)
    end
    -- veľké správy
    if #bulk == 0 then sending = false return end
    if tokens < RESERVE + 1 then return later(math.min(1, RESERVE + 1 - tokens)) end -- nové urgentné správy nečakajú dlho
    local m = pickBulk()
    if not m then sending = false return end
    if InCombatLockdown() then
        -- počas boja počkajú; rozposielané veľké správy po 2 min zahodiť (príjemca by ich aj tak zahodil)
        for i = #bulk, 1, -1 do
            local x = bulk[i]
            if x and x.parts and x.pos > 1 then
                x.pausedAt = x.pausedAt or GetTime()
                if GetTime() - x.pausedAt > 120 then removeBulk(x, false) end
            end
        end
        return later(0.5)
    end
    for _, x in ipairs(bulk) do x.pausedAt = nil end
    if not m.parts then
        local okb, data = pcall(m.lazy)
        if not okb or data == nil then removeBulk(m, false) return pump() end
        m.parts, m.pos = Chunks(m.kind, data, m.channel, m.target), 1
        return pump()
    end
    local item = m.parts[m.pos]
    local r = handleResult(rawSend(item.text, item.channel, item.target), m, item.channel == "WHISPER")
    if r == "ok" then
        m.pos = m.pos + 1
        m.tries, m.thr = 0, 0 -- počítadlá pokusov platia pre jednu časť
        if #m.parts > SMALL_BULK and not bulkCur then bulkCur = m end
        if m.pos > #m.parts then removeBulk(m, true) end
        return later(0.1)
    elseif r == "wait" then
        return later(1.2)
    end
    removeBulk(m, false)
    return later(0.1)
end

-- chyba v jednej správe nesmie zastaviť posielanie všetkých ďalších (inak až /reload)
function pump()
    local ok, err = pcall(pumpInner)
    if ok then return end
    if #urgent > 0 then table.remove(urgent, 1)
    elseif #normal > 0 then table.remove(normal, 1)
    elseif #bulk > 0 then removeBulk(pickBulk() or bulk[1], false) end
    ns:Print("Message send error (dropped one message): " .. tostring(err))
    later(1)
end

-- zakódovať (a pri veľkých správach skomprimovať) celú správu
local function Encode(kind, data)
    local payload = ns.Ser.Encode({ k = kind, d = data, p = ns.PROTOCOL, v = ns.VERSION })
    if LD and (BULK[kind] or #payload > 1500) then
        payload = "~" .. LD:EncodeForWoWAddonChannel(LD:CompressDeflate(payload))
    end
    return payload
end
Comm.Encode = Encode

-- rozdelí správu na časti; data = { __payload = "..." } je už hotová (zakódovaná) správa
function Chunks(kind, data, channel, target, onDone, onFail)
    local payload = (type(data) == "table" and type(data.__payload) == "string") and data.__payload or Encode(kind, data)
    msgCounter = (msgCounter + 1) % 100000
    local id = string.format("%xg%x", time() % 4096, msgCounter)
    local n = math.max(1, math.ceil(#payload / CHUNK))
    local out = {}
    for i = 1, n do
        local part = payload:sub((i - 1) * CHUNK + 1, i * CHUNK)
        table.insert(out, { text = id .. ";" .. i .. ";" .. n .. ";" .. part, channel = channel, target = target,
            mid = id, onDone = (i == n) and onDone or nil, onFail = (i == 1) and onFail or nil })
    end
    return out
end
function Comm.PartCount(payload) return math.max(1, math.ceil(#payload / CHUNK)) end

local function kick()
    if not sending then
        sending = true
        pump()
    end
end

local function laneOf(kind) return URGENT[kind] and urgent or normal end

function Comm:Send(kind, data, channel, target, onDone, onFail)
    if not channel then
        if not IsInGuild() then return end
        channel = "GUILD"
    end
    if BULK[kind] then
        table.insert(bulk, { parts = Chunks(kind, data, channel, target), pos = 1, kind = kind, channel = channel,
            target = target, onDone = onDone, onFail = onFail })
    else
        local q = laneOf(kind)
        for _, item in ipairs(Chunks(kind, data, channel, target, onDone, onFail)) do table.insert(q, item) end
    end
    kick()
end

-- Obsah sa vytvorí až pri odoslaní (celé dáta: aby obsahovali aj zmeny počas čakania vo fronte).
-- build môže vrátiť nil = nič neposielať (onDone dostane false)
function Comm:SendLazy(kind, build, channel, target, onDone, onFail)
    if not channel then
        if not IsInGuild() then return end
        channel = "GUILD"
    end
    if BULK[kind] then
        table.insert(bulk, { lazy = build, kind = kind, channel = channel, target = target, onDone = onDone, onFail = onFail })
    else
        table.insert(laneOf(kind), { lazy = build, kind = kind, channel = channel, target = target, onDone = onDone, onFail = onFail })
    end
    kick()
end

function Comm:GroupChannel()
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

---------------------------------------------------------------------------
-- Príjem
---------------------------------------------------------------------------
local handlers = {}
Comm.handlers = handlers -- moduly (napr. schovávačka) si pridajú vlastné správy
Comm.versions = {}
Comm.oldWarned = {}
Comm.awaitAck = {}

ns:On("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= PREFIX then return end
    if ns.IsSecret(text) or ns.IsSecret(sender) then return end
    local rawSender = sender
    sender = ns.Short(sender)
    -- vlastné správy ignorovať (krstné aj celé meno)
    local rawName = ns.StripRealm(rawSender)
    if sender == ns.PlayerName() or rawName == ns.StripRealm(UnitName("player")) or (ns.myName and rawName == ns.myName) then return end
    local id, i, n, part = text:match("^(%w+);(%d+);(%d+);(.*)$")
    if not id then return end
    i, n = tonumber(i), tonumber(n)
    if not i or not n or n < 1 or n > 3000 or i < 1 or i > n then return end
    -- veľké správy (celé dáta) posiela iba officer cez guild / šepot; od ostatných max. 40 častí
    -- (kým nie je načítaný roster, veľké správy z guild kanála iba odložíme a overíme neskôr)
    local early = channel == "GUILD" and not Comm:RosterReady()
    local trusted = (channel == "GUILD" or channel == "WHISPER") and (ns:IsOfficer(sender) or early)
        or (channel == "GUILD" and ns:IsSource() and ns.roster[sender] ~= nil) -- data owner: údaje o raide od člena
        or (channel == "WHISPER" and ns:IsSource() and ns.roster[sender] ~= nil) -- data owner: PUG report od člena
    if n > 40 and not trusted then return end
    local key = sender .. ":" .. id
    local box = inbox[key]
    if not box then
        box = { n = n, parts = {}, got = 0, t = GetTime(), last = GetTime() }
        inbox[key] = box
    end
    if box.n ~= n then return end
    if not box.parts[i] then
        box.parts[i] = part
        box.got = box.got + 1
        box.last = GetTime() -- veľká správa môže prichádzať dlho: zahodí sa až keď 2 min nič nepríde
    end
    if box.got < box.n then return end
    inbox[key] = nil
    Comm:Deliver(table.concat(box.parts), sender, channel, rawSender, box.t, early)
end)

-- Spracovanie celej (poskladanej) správy
function Comm:Deliver(payload, sender, channel, rawSender, startedAt, early)
    if early then
        if Comm:RosterReady() then
            early = false
        elseif payload:sub(1, 1) == "~" or #payload > 40 * CHUNK then
            -- veľká / komprimovaná správa pred načítaním rostra: rozbaliť až keď vieme, kto je officer
            if #Comm.earlyRaw < 10 then
                table.insert(Comm.earlyRaw, { payload, sender, channel, rawSender, startedAt })
            end
            return
        end
    end
    local trusted = (channel == "GUILD" or channel == "WHISPER") and ns:IsOfficer(sender)
        or ((channel == "GUILD" or channel == "WHISPER") and ns:IsSource() and ns.roster[sender] ~= nil)
    if payload:sub(1, 1) == "~" then
        -- komprimované dáta rozbaliť iba od officera (ochrana pred "komprimačnou bombou")
        if not LD or not trusted then return end
        local okd, raw = pcall(function()
            local dec = LD:DecodeForWoWAddonChannel(payload:sub(2))
            return dec and LD:DecompressDeflate(dec)
        end)
        if not okd or type(raw) ~= "string" then return end
        payload = raw
    end
    local msg = ns.Ser.Decode(payload)
    if type(msg) ~= "table" or type(msg.k) ~= "string" then return end
    if GUILD_ONLY[msg.k] and channel ~= "GUILD" then return end
    if GUILD_OR_WHISPER[msg.k] and channel ~= "GUILD" and channel ~= "WHISPER" then return end
    -- cross-realm: rovnaké krstné meno ako officer z nášho realmu nesmie dostať jeho práva
    -- (guild kanál je v poriadku - píšu doň iba členovia guildy, aj z prepojených realmov)
    local function norm(x) return x and (x:gsub("[%s%-']", "")):lower() or nil end
    local realm = norm(rawSender:match("%-(.+)$"))
    local myRealm = norm(GetNormalizedRealmName and GetNormalizedRealmName())
    if channel ~= "GUILD" and realm and myRealm and myRealm ~= "" and realm ~= myRealm and not FOREIGN_OK[msg.k] then
        -- hráč z iného realmu: roll okno iba v PUG-u (vedúci skupiny)
        local pugRoll = (msg.k == "ROLL" and type(msg.d) == "table" and msg.d.pug)
            or (msg.k == "ROLLEND" and ns.Roll and ns.Roll.current and ns.Roll.current.pug)
        if not pugRoll then return end
    end
    -- niekto má novšiu verziu -> ja mám starú
    if msg.v and ns.VersionLess(ns.VERSION, msg.v) and (not ns.outdated or ns.VersionLess(ns.outdated, msg.v)) then
        Comm.newerWarned = true
        Comm:ShowOutdated(msg.v)
    end
    Comm.versions[sender] = msg.v
    if GuildSRDB.ui.debugComm then
        local d = msg.d
        local what = type(d) == "table" and d.op and (" op=" .. tostring(d.op)) or ""
        ns:Print(string.format("|cff888888<- %s from %s (%s, v%s)%s|r", tostring(msg.k), tostring(rawSender), tostring(channel), tostring(msg.v), what))
    end
    if msg.v and ns.VersionLess(msg.v, ns.VERSION) and ns:IsOfficer() and not Comm.oldWarned[sender]
        and Comm:OldWarnDue(sender, msg.v) then
        Comm.oldWarned[sender] = true
        ns:Print(string.format("|cffff8040%s uses an old GuildSR (v%s, you have v%s) - they were notified.|r", sender, tostring(msg.v), ns.VERSION), "important")
        -- upozorniť aj jeho (staré verzie túto správu vypíšu do chatu)
        Comm:Send("NACK", { outdated = true, latest = ns.VERSION,
            err = "your GuildSR is OUTDATED (v" .. tostring(msg.v) .. "). Please update to v" .. ns.VERSION .. "." }, "WHISPER", rawSender)
    end
    -- po prihlásení ešte nemusí byť načítaný guild roster -> nevieme, kto je officer.
    -- Správy odložíme a spracujeme, keď roster príde (inak by sa dáta od officera zahodili).
    if not Comm:RosterReady() then
        if #Comm.early < 60 then table.insert(Comm.early, { msg.k, msg.d, sender, channel, rawSender, startedAt }) end
        return
    end
    local h = handlers[msg.k]
    if h then h(msg.d, sender, channel, rawSender, startedAt) end
end

Comm.early = {}
Comm.earlyRaw = {}
function Comm:RosterReady()
    if not IsInGuild() then return true end
    return next(ns.roster) ~= nil
end

ns:On("GSR_ROSTER", function()
    if not Comm:RosterReady() then return end
    local raws = Comm.earlyRaw
    Comm.earlyRaw = {}
    for _, m in ipairs(raws) do pcall(Comm.Deliver, Comm, m[1], m[2], m[3], m[4], m[5], false) end
    if #Comm.early == 0 then return end
    local list = Comm.early
    Comm.early = {}
    for _, m in ipairs(list) do
        local h = handlers[m[1]]
        if h then pcall(h, m[2], m[3], m[4], m[5], m[6]) end
    end
end)

-- staré nedokončené správy upratať
C_Timer.NewTicker(60, function()
    local now = GetTime()
    for k, box in pairs(inbox) do
        if now - (box.last or box.t) > 120 then inbox[k] = nil end
    end
end)

handlers.OP = function(op, sender, channel, rawSender)
    if type(op) ~= "table" then return end
    local ok, err = ns:ApplyOp(op, sender)
    if err == "duplicate" then ok = true end -- už ju mám: aj tak potvrdiť
    -- signup od hráča: officer potvrdí šepotom, aby ho hráč už neposielal znova
    if ok and op.op == "signup" and op.uid and ns:IsSource() and not ns:IsSource(sender) then
        Comm:Send("SUACK", { id = op.id, uid = op.uid }, "WHISPER", rawSender or sender)
    end
    -- staré SR / signup poslané znova, officer medzitým zmenil: hráčovi dať vedieť, nech ho už neposiela
    if err == "stale" then
        if ns:IsSource() then
            if op.op == "sr" then
                Comm:Send("NACK", { id = op.id, stale = true }, "WHISPER", rawSender or sender)
            elseif op.op == "signup" then
                Comm:Send("SUACK", { id = op.id, uid = op.uid, stale = true }, "WHISPER", rawSender or sender)
            end
        end
        return
    end
    if err == "duplicate" then
        if op.op == "sr" and ns:IsSource() then
            Comm:Send("ACK", { id = op.id, n = type(op.items) == "table" and #op.items or 0 }, "WHISPER", rawSender or sender)
        end
        return
    end
    if type(op) == "table" and op.op == "sr" and ns:IsSource() then
        if ok then
            Comm:Send("ACK", { id = op.id, n = type(op.items) == "table" and #op.items or 0 }, "WHISPER", rawSender or sender)
        elseif err ~= "drop already listed" then
            ns:Print(string.format("|cffff4040Rejected SR from %s:|r %s", tostring(rawSender or sender), tostring(err)), "important")
        end
    elseif not ok and GuildSRDB.ui.debugComm then
        ns:Print("|cff888888   rejected: " .. tostring(err) .. "|r")
    end
    -- raid leader / officer mi zmenil SR: dať vedieť a zobraziť nové SR
    if ok and op.op == "sr" and op.name and ns.SameName(op.name, ns.PlayerName()) and not ns.SameName(sender, ns.PlayerName()) then
        local r = ns:GetRaid(op.id)
        local names = {}
        for _, id in ipairs(type(op.items) == "table" and op.items or {}) do table.insert(names, ns.ItemColored(id)) end
        if ns.UI and ns.UI.DropSel then ns.UI:DropSel(op.id, ns.PlayerName()) end
        local chr = ns:CharDB()
        chr.pendingSR[op.id] = nil
        if chr.pendingSRAt then chr.pendingSRAt[op.id] = nil end
        Comm.awaitAck[op.id] = nil
        local msg = string.format("%s changed your SR (%s): %s", sender, r and ns.Loot:InstanceName(r.instance) or "?",
            #names > 0 and table.concat(names, ", ") or "cleared")
        ns:Print(msg, "important")
        ns:Chat(msg)
    end
    if ok and op.op == "sr" and ns:IsOfficer() and GuildSRDB.ui.notifySR ~= false then
        local r = ns:GetRaid(op.id)
        local names = {}
        for _, id in ipairs(op.items or {}) do table.insert(names, ns.ItemColored(id)) end
        ns:Print(string.format("%s set SR%s (%s): %s", sender,
            (ns.Short(op.name) and ns.Short(op.name) ~= sender) and (" for " .. ns.Short(op.name)) or "",
            r and ns.Loot:InstanceName(r.instance) or "?",
            #names > 0 and table.concat(names, ", ") or "|cff888888cleared|r"))
    end
    if not ok and ns:IsSource() and op and op.op == "sr" then
        -- dáme hráčovi vedieť, prečo jeho SR neprešlo
        Comm:Send("NACK", { err = err, id = op.id }, "WHISPER", rawSender or sender)
    end
end

handlers.ACK = function(d, sender)
    if type(d) ~= "table" or type(d.id) ~= "string" then return end
    if not ns:IsSource(sender) then return end
    local chr = ns:CharDB()
    chr.ackSR = chr.ackSR or {}
    chr.ackSR[d.id] = sender
    -- officer potvrdil -> netreba posielať znova
    local p = chr.pendingSR[d.id]
    if p and (tonumber(d.n) or -1) == #p then chr.pendingSR[d.id] = nil end
    if Comm.awaitAck[d.id] then
        Comm.awaitAck[d.id] = nil
        ns:Print("|cff40ff40Your SR was received by " .. sender .. ".|r", "important")
    end
    ns:Fire("GSR_STATE_CHANGED")
end

handlers.SUACK = function(d, sender)
    if type(d) ~= "table" or type(d.id) ~= "string" or not ns:IsSource(sender) then return end
    local mine = ns:CharDB().mySignups
    local su = mine and mine[d.id]
    if su and su.uid and su.uid == d.uid then
        if d.stale then mine[d.id] = nil else su.acked = true end
    end
end

-- Po odoslaní SR čakáme na potvrdenie od officera
function Comm:ExpectAck(raidId)
    local chr = ns:CharDB()
    chr.ackSR = chr.ackSR or {}
    chr.ackSR[raidId] = nil
    self.awaitAck[raidId] = GetTime()
    C_Timer.After(15, function()
        if Comm.awaitAck[raidId] then
            Comm.awaitAck[raidId] = nil
            ns:Print("|cffff8040No officer confirmed your SR yet.|r It is saved and will be re-sent when an officer comes online. If an officer is online, whisper them: !sr <item>", "important")
            ns:Fire("GSR_STATE_CHANGED")
        end
    end)
end

-- Officer: požiadať všetkých o opätovné poslanie SR
function Comm:RequestSR()
    if not ns:IsSource() and not ns:ManagesOpenRaid() then
        ns:Print(ns:Leader() and ("Only the data owner (" .. ns:Leader() .. ") or the raid lead of an open raid can do this.") or "Officers only.", "important")
        return
    end
    self:Send("REQSR", { t = ns.Now() })
    self:RequestRaids()
    -- spolu s tým aj odpovede z herného kalendára pre najbližší raid (ak udalosť existuje)
    local nextRaid = ns.Signups and ns.Signups:Next()
    if nextRaid and ns:IsSource() then ns.Signups:SyncCalendar(nextRaid, true) end
    ns:Print("Asked all online members with GuildSR to re-send their SRs.", "important")
end

handlers.REQSR = function(d, sender)
    if not ns:IsSource(sender) and not ns:ManagesOpenRaid(sender) then return end
    ns.Signups:ResendMine()
    local me = ns.PlayerName()
    local pending = ns:CharDB().pendingSR
    local acked = ns:CharDB().ackSR or {}
    for _, r in ipairs(ns:OpenRaids()) do
        local items = pending[r.id] or r.sr[me]
        -- už potvrdené SR (nič nečaká na potvrdenie) netreba posielať znova: menej správ a potvrdení
        -- (iba ak ich potvrdil práve ten, kto žiada - napr. zástupca môže SR chýbať)
        local confirmed = not pending[r.id] and acked[r.id] and ns.SameName(acked[r.id], sender)
        if items and #items > 0 and r.status == "open" and not confirmed then
            -- pôvodný čas výberu SR (neznámy = teraz; nie 0, to by obchádzalo zámok)
            local at = (ns:CharDB().pendingSRAt or {})[r.id] or (type(r.srAt) == "table" and tonumber(r.srAt[me])) or nil
            if ns:DoOp({ op = "sr", id = r.id, name = me, items = ns.DeepCopy(items), at = at }) then
                Comm:ExpectAck(r.id)
            end
        end
    end
end

function Comm:PrintVersions()
    local list = {}
    for n, v in pairs(self.versions) do table.insert(list, n .. " " .. tostring(v)) end
    table.sort(list)
    ns:Print("You: v" .. ns.VERSION .. ". Seen since login: " .. (#list > 0 and table.concat(list, ", ") or "nobody yet"))
    self:Send("VER", {})
end

handlers.VER = function(d, sender, channel, rawSender)
    Comm:Send("VERR", {}, "WHISPER", rawSender or sender)
end
handlers.VERR = function(d, sender)
    ns:Print("  " .. sender .. ": v" .. tostring(Comm.versions[sender]))
end

handlers.NACK = function(d, sender)
    if type(d) ~= "table" then return end
    if d.outdated then
        if d.latest and ns.VersionLess(ns.VERSION, d.latest) and (not ns.outdated or ns.VersionLess(ns.outdated, d.latest)) then
            Comm.newerWarned = true
            Comm:ShowOutdated(d.latest)
        end
        return
    end
    if d.stale and type(d.id) == "string" and ns:IsSource(sender) then
        -- officer medzitým zmenil moje SR - moje staré už neposielať
        local chr = ns:CharDB()
        chr.pendingSR[d.id] = nil
        if chr.pendingSRAt then chr.pendingSRAt[d.id] = nil end
        Comm.awaitAck[d.id] = nil
        ns:Print("An officer changed your SR in the meantime - their version is kept.", "important")
        ns:Fire("GSR_STATE_CHANGED")
        return
    end
    if d.err then
        ns:Print("|cffff4040SR rejected (" .. sender .. "):|r " .. tostring(d.err), "important")
    end
end

StaticPopupDialogs["GUILDSR_OUTDATED"] = {
    text = "|cff33ff99GuildSR|r\n\nA new version of GuildSR is out.\nYou have v%s, your guild already uses v%s.\n\nPlease update so your SRs, signups and points stay in sync:\nCurseForge app (Update) or curseforge.com - search GuildSR.\nAfter updating, restart the game.",
    button1 = OKAY,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- Upozornenie na novšiu verziu: okno iba raz pre každú novú verziu, potom už len riadok v chate
-- a červený text v okne addonu. Najnovšia videná verzia sa pamätá aj po reštarte.
function Comm:ShowOutdated(latest, quiet)
    latest = tostring(latest)
    if ns.outdated and not ns.VersionLess(ns.outdated, latest) and not quiet then return end
    ns.outdated = latest
    GuildSRDB.latestSeen = latest
    local msg = "|cffff4040GuildSR v" .. latest .. " is out (you have v" .. ns.VERSION .. ") - please update (CurseForge: GuildSR).|r"
    ns:Print(msg, "important")
    ns:Chat(msg)
    GuildSRDB.ui = GuildSRDB.ui or {}
    if not quiet and GuildSRDB.ui.outdatedPopup ~= latest then
        GuildSRDB.ui.outdatedPopup = latest
        StaticPopup_Show("GUILDSR_OUTDATED", ns.VERSION, latest)
    end
    ns:Fire("GSR_STATE_CHANGED")
end

-- officer: upozornenie "X má starú verziu" najviac raz za 12 h pre hráča a verziu (nie pri každom prihlásení)
function Comm:OldWarnDue(sender, v)
    GuildSRDB.oldWarnedAt = type(GuildSRDB.oldWarnedAt) == "table" and GuildSRDB.oldWarnedAt or {}
    local key = tostring(sender) .. "@" .. tostring(v) .. ">" .. ns.VERSION
    local now = time()
    if (GuildSRDB.oldWarnedAt[key] or 0) > now - 12 * 3600 then return false end
    GuildSRDB.oldWarnedAt[key] = now
    for k, t in pairs(GuildSRDB.oldWarnedAt) do if t < now - 7 * 86400 then GuildSRDB.oldWarnedAt[k] = nil end end
    return true
end

-- po prihlásení: pamätaná novšia verzia (ešte nik nie je online) / práve aktualizované
ns:On("GSR_READY", function()
    local seen = GuildSRDB.latestSeen
    if seen and ns.VersionLess(ns.VERSION, seen) then
        C_Timer.After(10, function() if not Comm.newerWarned then Comm.newerWarned = true Comm:ShowOutdated(seen, true) end end)
    elseif seen then
        GuildSRDB.latestSeen = nil
    end
    if GuildSRDB.lastVersion and GuildSRDB.lastVersion ~= ns.VERSION then
        C_Timer.After(12, function()
            ns:Print("|cff33ff99GuildSR updated to v" .. ns.VERSION .. ".|r What's new: see the changelog on CurseForge. Help (left bar) explains how everything works.", "important")
        end)
    end
    GuildSRDB.lastVersion = ns.VERSION
end)

---------------------------------------------------------------------------
-- Synchronizácia celých dát
---------------------------------------------------------------------------
Comm.fullBusy = false

-- Posledné prijaté/aplikované zmeny v tomto prihlásení (doplnok k uloženej st.opLog)
Comm.recent = {}
function Comm:Remember(op, sender)
    if self.replaying then return end
    local now = GetTime()
    table.insert(self.recent, { t = now, op = ns.DeepCopy(op), s = sender })
    while #self.recent > 300 or (self.recent[1] and now - self.recent[1].t > 900) do
        table.remove(self.recent, 1)
    end
end

-- Snapshot dát na poslanie (vytvorí sa až pri odoslaní)
local function Snapshot()
    local st = ns.DeepCopy(ns:S())
    -- log posielame iba posledných 100 záznamov (príjemca si staršie nechá)
    local log = {}
    for i = math.max(1, #st.log - 99), #st.log do table.insert(log, st.log[i]) end
    st.log = log
    st._hash, st._hashRev = nil, nil
    st.peerSync = nil
    return st
end

-- Celé dáta zakódované a skomprimované iba raz pre rovnakú verziu dát (aj pre viac príjemcov)
local fullCache = {}
function Comm:FullPayload(fix, handover, force)
    local key = table.concat({ tostring(ns:S().rev), tostring(ns:StateHash()), tostring(ns:EventsHash()), fix and "f" or "", handover and "h" or "", force and "F" or "" }, ":")
    local c = fullCache[key]
    if c and GetTime() - c.t < 120 then return c.payload end
    wipe(fullCache)
    local payload = Encode("FULL", { state = Snapshot(), fix = fix and true or nil, handover = handover and true or nil,
        force = (force ~= nil) and (force and true or false) or nil })
    fullCache[key] = { payload = payload, t = GetTime() }
    return payload
end

local function MyHello()
    local st = ns:S()
    -- h = odtlačok bez resetu/hesla (staršie verzie), h2 = úplný, ep = obdobie po resete guildy
    -- dočasné dáta od hráčov: iný odtlačok, aby mi data owner poslal svoje
    local h2 = st.peerSync and 0 or ns:StateHash(st)
    return { rev = st.rev, orev = st.orev or 0, h = ns:LegacyHash(st), h2 = h2, he = ns:EventsHash(st), ep = st.epoch, lt = st.lastOpT or 0 }
end
Comm.MyHello = MyHello

-- target = meno hráča: dáta iba jemu (šepot); bez target celej guilde.
-- fix = oprava rozídených dát (rovnaký počet zmien, iný obsah)
function Comm:BroadcastFull(force, target, fix, handover, onDone)
    -- officer (napr. zástupca) môže poslať svoje dáta raid leaderovi, ten si ich spojí
    local toLeader = target and ns:IsOfficer() and ns:Leader() and ns.SameName(target, ns:Leader()) and not force
    if not ns:IsSource() and not toLeader then
        ns:Print(ns:Leader() and ("Only the data owner (" .. ns:Leader() .. ") sends data.") or "Only officers can sync data.", "important")
        return
    end
    if force and not ns:CanForceSync() then
        ns:Print("Only the GM or the raid manager can overwrite the guild's data. Sending normally (only newer data is accepted).", "important")
        force = false
    end
    if target then
        self:SendLazy("FULL", function()
            local payload = Comm:FullPayload(fix, handover)
            -- staršie verzie (do 0.7.1) neposkladajú správu, ktorá prichádza dlhšie ako 5 minút (~290 častí)
            local v = Comm.versions[ns.Short(target)]
            if v and ns.VersionLess(v, "0.7.2") and Comm.PartCount(payload) > 200 then
                ns:Print("Data for " .. tostring(target) .. " not sent: too big for their GuildSR v" .. v .. " (they need v0.7.2+).")
                Comm.tooBig[ns.Short(target)] = GetTime()
                return nil
            end
            -- ohlásiť znova tesne pred odoslaním (mohol som byť dlho v boji)
            Comm:Send("FULLFOR", { to = { ns.Short(target) } })
            return { __payload = payload }
        end, "WHISPER", target, onDone)
        return
    end
    if self.fullBusy and not force then if onDone then onDone(false) end return end -- práve sa posiela
    if force then
        -- vynútené poslanie (napr. po obnove zálohy): tieto dáta sa stávajú najnovšími
        -- (aj pri neskoršom spájaní s officerom, ktorý bol offline)
        local st, now = ns:S(), ns.Now()
        st.lastOpT = math.max(st.lastOpT or 0, now)
        st.orev = (st.orev or 0) + 1
        for _, r in pairs(st.raids) do r.mt = math.max(tonumber(r.mt) or 0, now) end
        for _, p in pairs(st.players) do
            p.mt = type(p.mt) == "table" and p.mt or {}
            for _, k in ipairs({ "bonus", "miss", "mt" }) do
                for inst in pairs(type(p[k]) == "table" and p[k] or {}) do p.mt[inst] = now end
            end
        end
        st.cfgT = now
        ns:InvalidateHash()
    end
    self.fullBusy = true
    self:SendLazy("FULL", function() return { __payload = Comm:FullPayload(fix, nil, force and true or false) } end,
        nil, nil, function(ok)
            Comm.fullBusy = false
            if onDone then onDone(ok) end
        end)
    ns:Print("Sending data to the guild (rev " .. (ns:S().orev or 0) .. ").")
end

local helloResend = {}
local helloAgainFor = {}
local fullFor, fullSentTo, fullTimer = {}, {}, nil
Comm.fullExpected = {}  -- officer -> čas, kedy ohlásil (v guild kanáli), že mi pošle dáta šepotom

local function HelloAgain()
    if Comm.helloAgain then return end
    Comm.helloAgain = C_Timer.NewTimer(2 + math.random() * 6, function()
        Comm.helloAgain = nil
        Comm:Send("HELLO", MyHello())
    end)
end

local fullPending = {} -- komu sa dáta práve posielajú (aby sa neposlali dvakrát)
-- odtlačok dát aj s eventmi (či sa od posledného poslania niečo zmenilo)
local function DataKey() return tostring(ns:StateHash()) .. ":" .. tostring(ns:EventsHash()) end
Comm.tooBig = {}       -- stará verzia, ktorej celé dáta nevieme doručiť (neskúšať znova hneď)
Comm.fullPending = fullPending

local function FullDone(names, ok)
    for _, n in ipairs(names) do
        fullPending[n] = nil
        if ok then fullSentTo[n] = { t = GetTime(), h = DataKey() } end
    end
end

local FlushFullFor
local function QueueFull(name, raw, fix)
    if fullPending[name] and GetTime() - fullPending[name] < 900 then return end
    if Comm.tooBig[name] and GetTime() - Comm.tooBig[name] < 1800 then return end
    -- rovnakému hráčovi najviac raz za 2 minúty (officer data ownerovi raz za 10 min) - s novými zmenami skôr
    local last = fullSentTo[name]
    local window = ns:IsSource() and 120 or 600
    if last and GetTime() - last.t < window and last.h == DataKey() then return end
    fullFor[name] = { raw = raw or name, fix = fix }
    if fullTimer then return end
    -- počkať na ďalších (viac prihlásení naraz = jedno poslanie celej guilde); odpovie iba jeden officer
    fullTimer = C_Timer.NewTimer(10 + math.random() * 10, function() FlushFullFor() end)
end

function FlushFullFor()
    fullTimer = nil
    if Comm.fullBusy then
        -- celej guilde sa práve posiela: noví dostanú dáta v ďalšom kole (inak by dostali iba koniec)
        fullTimer = C_Timer.NewTimer(15, function() FlushFullFor() end)
        return
    end
    local list = {}
    for n in pairs(fullFor) do
        if not (fullPending[n] and GetTime() - fullPending[n] < 900) then table.insert(list, n) end
    end
    if #list == 0 then wipe(fullFor) return end
    local entries = {}
    for _, n in ipairs(list) do entries[n] = fullFor[n] end
    wipe(fullFor)
    -- ohlásenie v guild kanáli: príjemca prijme dáta šepotom iba po tomto ohlásení (a ostatní officeri neposielajú)
    Comm:Send("FULLFOR", { to = list })
    for _, n in ipairs(list) do fullPending[n] = GetTime() end
    local anyFix = false
    for _, n in ipairs(list) do if entries[n].fix then anyFix = true end end
    -- viac príjemcov naraz: jedno poslanie celej guilde (aj veľké dáta - staršie verzie by ich nedostali ani šepotom)
    if #list >= 2 and ns:IsSource() then
        Comm:BroadcastFull(false, nil, anyFix, nil, function(ok) FullDone(list, ok) end)
    else
        for _, n in ipairs(list) do
            Comm:BroadcastFull(false, entries[n].raw, entries[n].fix, nil, function(ok) FullDone({ n }, ok) end)
        end
    end
end

handlers.HELLO = function(d, sender, channel, rawSender)
    if type(d) ~= "table" then return end
    -- prihlásil sa officer: pošli mu moje nepotvrdené SR a signupy (mohol byť offline, keď som ich zadal).
    -- Officer svoje neposiela - officeri si dáta vymieňajú celé.
    if ns:IsSource(sender) and not ns:IsSource() and (not helloResend[sender] or GetTime() - helloResend[sender] > 60) then
        helloResend[sender] = GetTime()
        C_Timer.After(3 + math.random() * 6, function()
            ns.Signups:ResendMine()
            Comm:ResendMySR()
            -- moje zmeny eventov iba ak data owner má iné eventy ako ja
            if ns.Events and ns.Events.ResendMine and (not tonumber(d.he) or tonumber(d.he) ~= ns:EventsHash()) then
                ns.Events:ResendMine()
            end
        end)
    end
    -- prihlásil sa data owner: poslať mu reporty mojich skončených PUG-ov
    if ns:Leader() and ns.SameName(sender, ns:Leader()) and ns.Pug then
        C_Timer.After(5 + math.random() * 5, function() ns.Pug:SendReports(true) end)
    end
    if not tonumber(d.orev) then return end -- stará verzia addonu (nové dáta by aj tak nerozbalila)
    local h, h2 = tonumber(d.h), tonumber(d.h2)
    -- he = odtlačok eventov (iba verzie s eventmi; staršie ho neposielajú a eventy sa s nimi neporovnávajú)
    local he = tonumber(d.he)
    if h2 then
        if h2 == ns:StateHash() and (not he or he == ns:EventsHash()) then
            if ns:IsSource(sender) then
                Comm.sourceSynced = true
                if not ns:S().peerSync then Comm:MarkOwnerSync() end
                if ns:S().peerSync then HelloAgain() end -- mám dáta od hráčov: nech mi data owner pošle svoje
            end
            return
        end
    elseif not h or h == ns:LegacyHash() then
        return
    end
    -- druhá strana je po resete guildy pozadu (alebo má starú verziu, ktorá reset nepozná):
    -- jej dáta by sme aj tak zahodili, takže ju o ne nežiadame (iba jej pošleme naše)
    local myE, theirE = tonumber(ns:S().epoch) or 0, tonumber(d.ep) or 0
    local behind = theirE < myE
    -- tej istej odpovedi od toho istého hráča sa znova ozveme najviac raz za 10 minút
    -- (inak by sa dvaja, ktorých dáta sa nevedia zhodnúť, donekonečna striedali)
    local key = tostring(h2 or h) .. ":" .. tostring(he or "")
    local last = helloAgainFor[sender]
    local again = not behind and not (last and last.h == key and GetTime() - last.t < 600)
    if again then helloAgainFor[sender] = { h = key, t = GetTime() } end
    -- dáta sa líšia: officer pošle svoje (príjemca si ich spojí so svojimi, nič sa nestratí)
    if ns:IsSource() then
        QueueFull(sender, rawSender, true)
        -- druhý officer: aj on mi pošle svoje (obaja si dáta spoja)
        if again and (ns:IsSource(sender) or (ns:Leader() and ns:IsOfficer(sender))) then HelloAgain() end
    elseif ns:Leader() and ns:IsOfficer() and ns:IsSource(sender) then
        -- som officer (napr. zástupca) a raid leader má iné dáta: pošlem mu svoje (spojí si ich),
        -- a ozvem sa, aby mi poslal svoje
        if theirE >= myE then QueueFull(sender, rawSender, true) end
        if again then HelloAgain() end
    elseif ns:IsSource(sender) then
        if again then HelloAgain() end -- officer má iné dáta: ozvem sa, nech mi ich pošle
    end
end

---------------------------------------------------------------------------
-- "Request fresh data": officer požiada data ownera (obaja online). Data owner stiahne dáta
-- od všetkých online (ako Sync SRs), chvíľu počká a pošle officerovi aktuálne dáta.
-- Najviac raz za 3 minúty a nie počas boja alebo rollu.
---------------------------------------------------------------------------
function Comm:RequestFresh()
    local owner = ns:Leader()
    if not owner then ns:Print("No data owner is set.", "important") return end
    if ns.SameName(owner, ns.PlayerName()) then ns:Print("You are the data owner - use Sync SRs in the Raid tab.", "important") return end
    if not ns:IsOfficer() then return end
    local r = ns.roster[ns.Short(owner)]
    if r and r.online == false then
        ns:Print(owner .. " is offline - you can request data only when both of you are online.", "important") return
    end
    local v = Comm.versions[ns.Short(owner)]
    if v and ns.VersionLess(v, "0.6.0") then
        ns:Print(owner .. " uses an older GuildSR (v" .. v .. ") - ask them to update to v" .. ns.VERSION .. ".", "important") return
    end
    if Comm.freshAsked and GetTime() - Comm.freshAsked < 60 then ns:Print("Already asked - the data is on the way.", "important") return end
    local asked = GetTime()
    Comm.freshAsked = asked
    Comm:Send("FRESHREQ", {})
    ns:Print("Asked " .. owner .. " for fresh data. It can take a minute or two.", "important")
    C_Timer.After(600, function()
        if Comm.freshAsked == asked then
            Comm.freshAsked = nil
            ns:Print("No fresh data came from " .. owner .. " - they may have gone offline. Try again later.", "important")
        end
    end)
end

local freshLast, freshQueue, freshRunning = 0, {}, false
local function FreshRun(tries)
    -- počas boja alebo rollu (aj skončeného, kým nie je predmet pridelený) počkať, najviac ~5 minút
    local cur = ns.Roll and ns.Roll.current
    local busy = InCombatLockdown() or (cur and (not cur.finished
        or (cur.master and ns.SameName(cur.master, ns.PlayerName()) and GetTime() - (cur.endsAt or 0) < 60)))
    if busy and tries < 30 then C_Timer.After(10, function() FreshRun(tries + 1) end) return end
    freshLast = GetTime()
    Comm:RequestSR()
    C_Timer.After(30, function()
        for name, raw in pairs(freshQueue) do Comm:BroadcastFull(false, raw) end
        freshQueue, freshRunning = {}, false
    end)
end

handlers.FRESHREQ = function(d, sender, channel, rawSender)
    if not ns:Leader() or not ns:IsSource() or not ns:IsOfficer(sender) then return end
    freshQueue[sender] = rawSender or sender
    if freshRunning then return end
    if GetTime() - freshLast < 180 then
        -- nedávno som dáta sťahoval: pošlem rovno to, čo mám
        C_Timer.After(2, function()
            for name, raw in pairs(freshQueue) do Comm:BroadcastFull(false, raw) end
            freshQueue = {}
        end)
        return
    end
    freshRunning = true
    FreshRun(0)
end

handlers.BREAK = function(d, sender)
    if ns.RaidCheck then ns.RaidCheck:OnBreak(d, sender) end
end

handlers.RCINFO = function(d, sender)
    if ns.RaidCheck then ns.RaidCheck:OnInfo(d, sender) end
end
-- raid cooldowny (battle res, Ankh, Soulstone, Divine Intervention)
handlers.CD = function(d, sender, channel)
    if ns.Cooldowns then ns.Cooldowns:OnInfo(d, sender, channel or "?") end
end
handlers.CDREQ = function(_, _, channel)
    if ns.Cooldowns then ns.Cooldowns:OnRequest(channel) end
end

-- Kópia dát od data ownera (zálohu robí iba on): officer / GM si ju vyžiada, keď sú obaja online
function Comm:RequestBackup()
    local owner = ns:Leader()
    if not owner or not ns:IsOfficer() then return end
    local r = ns.roster[ns.Short(owner)]
    if r and r.online == false then ns:Print(owner .. " is offline - you can request the data only when both of you are online.", "important") return end
    Comm.backupAsked = GetTime()
    Comm:Send("BACKREQ", {})
    ns:Print("Asked " .. owner .. " for a copy of the data. A big guild's data can take a few minutes to arrive.", "important")
    -- veľké dáta môžu prichádzať niekoľko minút (posielajú sa pomaly, počas boja čakajú)
    local asked = Comm.backupAsked
    C_Timer.After(600, function()
        if Comm.backupAsked == asked then
            Comm.backupAsked = nil
            ns:Print("No copy came from " .. owner .. " - they may have gone offline. Try again later.", "important")
        end
    end)
end

local backupSentTo = {}
handlers.BACKREQ = function(d, sender, channel, rawSender)
    if not ns:Leader() or not ns:IsSource() or not ns:IsOfficer(sender) then return end
    if backupSentTo[sender] and GetTime() - backupSentTo[sender] < 60 then return end
    backupSentTo[sender] = GetTime()
    Comm:SendLazy("BACKUP", function() return { state = Snapshot() } end, "WHISPER", rawSender or sender)
end

handlers.BACKUP = function(d, sender, channel)
    if channel ~= "WHISPER" or type(d) ~= "table" or type(d.state) ~= "table" then return end
    local owner = ns:Leader()
    if not owner or not ns.SameName(sender, owner) then return end
    if not Comm.backupAsked or GetTime() - Comm.backupAsked > 900 then return end
    local st = d.state
    if type(st.raids) ~= "table" or type(st.players) ~= "table" then return end
    Comm.backupAsked = nil
    ns:Backup("copy from " .. sender, false, st, true)
    ns:Print("Copy of the data from " .. sender .. " saved (Officer -> Backups).", "important")
end

-- officer ohlásil (v guild kanáli), komu posiela dáta
handlers.FULLFOR = function(d, sender)
    if type(d) ~= "table" or type(d.to) ~= "table" or not ns:IsOfficer(sender) then return end
    local me = ns.PlayerName()
    for _, n in ipairs(d.to) do
        local name = type(n) == "string" and ns.Short(n)
        if name then
            fullFor[name] = nil
            fullSentTo[name] = { t = GetTime(), h = DataKey() }
            if ns.SameName(name, me) then Comm.fullExpected[sender] = GetTime() end
        end
    end
end

-- História bodov: z FULL prídu iba posledné záznamy, staršie si nechám
local function MergeLog(old, new)
    if type(new) ~= "table" then return old or {} end
    local first = new[1]
    local out = {}
    for _, e in ipairs(old or {}) do
        if not first or (tonumber(e.t) or 0) < (tonumber(first.t) or 0) then table.insert(out, e) end
    end
    for _, e in ipairs(new) do table.insert(out, e) end
    while #out > 1000 do table.remove(out, 1) end
    return out
end

handlers.FULL = function(d, sender, channel, rawSender, startedAt)
    if type(d) ~= "table" or type(d.state) ~= "table" then return end
    -- dáta prijímam od zdroja (raid leader); raid leader prijme aj od officera (zástupca) a spojí ich
    if not ns:IsSource(sender) and not (ns:IsSource() and ns:IsOfficer(sender))
        and not (ns:S().peerSync and ns:IsOfficer(sender)) then return end
    -- šepotom iba po ohlásení v guild kanáli (cudzí hráč s rovnakým menom ho nevie poslať).
    -- Overuje sa čas začiatku prenosu (veľké dáta môžu prichádzať dlho).
    if channel == "WHISPER" then
        local t = Comm.fullExpected[sender]
        if not t or (startedAt or GetTime()) - t > 180 then return end
        Comm.fullExpected[sender] = nil
    end
    local new = d.state
    if not tonumber(new.orev) or type(new.raids) ~= "table" or type(new.raidOrder) ~= "table"
        or type(new.players) ~= "table" then return end
    local mine = ns:S()
    -- reset guildy: dáta spred resetu sa ignorujú; po resete (ktorý mi ušiel) prevezmem nové celé
    local myE, theirE = tonumber(mine.epoch) or 0, tonumber(new.epoch) or 0
    if theirE < myE then return end
    local reset = theirE > myE
    if reset then
        ns:Backup("before guild reset", true, mine)
        mine = ns.DeepCopy(mine)
        ns.WipeGuild(mine, theirE)
        ns:Print("The guild data was reset by the data owner while you were offline.", "important")
    end
    -- odovzdanie data ownera: nový data owner prevezme dáta súčasného celé
    local handover = d.handover and channel == "WHISPER" and ns:Leader() and ns.SameName(sender, ns:Leader())
    local force = (d.force and channel == "GUILD" and ns:CanForceSync(sender)) or reset or handover
    -- mám dočasné dáta od hráčov: dáta data ownera ich nahradia celé
    local wasPeer = mine.peerSync and ns:IsOfficer(sender)
    if wasPeer then force = true end
    local ownerSeen = type(new.seenOps) == "table" and new.seenOps or nil
    if ns:IsSource(sender) then Comm.sourceSynced = true Comm.peerWant = nil end
    -- prepísané dáta (obnova zálohy / reset / odovzdanie): potvrdenia SR už nemusia platiť -> pri Sync SRs poslať znova
    if force then ns:CharDB().ackSR = {} end
    local theirHash = ns:StateHash(new)
    local theirEv = ns:EventsHash(new)
    local freshFromOwner = Comm.freshAsked and ns:Leader() and ns.SameName(sender, ns:Leader())
    if not force and theirHash == ns:StateHash(mine) and theirEv == ns:EventsHash(mine) then -- rovnaké dáta
        if freshFromOwner then Comm.freshAsked = nil ns:Print("Your data is already the same as " .. sender .. "'s.", "important") end
        return
    end
    local officerRaids = ns.DeepCopy(new.raids) -- čo má officer (pred spojením s mojimi dátami)
    if not ns.SameName(sender, ns.PlayerName()) and not reset then
        -- záloha pri prijatí dát najviac raz za hodinu (inak by bežné synchronizácie za večer vytlačili staršie zálohy)
        local last
        for _, b in ipairs(ns:Backups()) do
            if type(b.reason) == "string" and b.reason:find("^data from") then last = b break end
        end
        if not last or ns.Now() - (tonumber(last.t) or 0) > 3600 then ns:Backup("data from " .. sender) end
    end
    local oldRank, oldRankSet = mine.config.officerMaxRank, mine.rankSet
    new.log = reset and (type(new.log) == "table" and new.log or {}) or MergeLog(mine.log, new.log)
    new.opLog = nil
    new.config = type(new.config) == "table" and new.config or {}
    local merged
    if force then
        merged = new -- vynútené (GM / správca raidu): ich dáta platia celé
    else
        merged = ns:MergeStates(ns.DeepCopy(mine), new) -- spojiť: nič sa nestratí
    end
    -- hranicu officer ranku smie meniť iba GM (prevezme sa iba novšie nastavenie, ktoré urobil GM)
    if not ns:IsGM(sender) then
        local rs = type(new.rankSet) == "table" and new.rankSet or nil
        local fromGM = rs and tonumber(rs.v) and ns:IsGM(rs.by)
            and (tonumber(rs.t) or 0) > (type(oldRankSet) == "table" and tonumber(oldRankSet.t) or 0)
        merged.config = type(merged.config) == "table" and merged.config or {}
        if fromGM then
            merged.config.officerMaxRank = math.floor(tonumber(rs.v))
            merged.rankSet = rs
        else
            merged.config.officerMaxRank = oldRank
            merged.rankSet = oldRankSet
        end
    end
    ns:ReplaceState(merged)
    -- zmeny, ktoré prišli počas prenosu (snapshot ich ešte nemá), aplikovať znova.
    -- Čo snapshot už obsahuje (podľa id zmeny), sa preskočí.
    local seen = type(merged.seenOps) == "table" and merged.seenOps or {}
    local since = (startedAt or GetTime()) - 2
    Comm.replaying = true
    for _, e in ipairs(Comm.recent) do
        local uid = e.op.uid
        if e.t >= since and not (uid and seen[uid]) then pcall(ns.ApplyOp, ns, ns.DeepCopy(e.op), e.s) end
    end
    Comm.replaying = false
    ns:Fire("GSR_STATE_CHANGED")
    ns:Print("Data synced with " .. sender .. ".")
    -- moje SR a signupy, ktoré v dátach officera chýbajú, poslať znova
    Comm:ResendMySR(officerRaids)
    ns.Signups:ResendMine(officerRaids)
    -- moje zmeny eventov, ktoré data owner ešte nemá (ostatné z odloženia vymazať)
    if not ns:IsSource() and ns:IsSource(sender) and ns.Events and ns.Events.ResendMine then
        ns.Events:ResendMine(ownerSeen)
    end
    if ns:IsSource(sender) then Comm:MarkOwnerSync() end
    -- dočasné dáta od hráčov nahradené: ozvať sa znova (dáta data ownera mohli vzniknúť skôr, než dostal moje SR)
    if wasPeer then HelloAgain() end
    -- mal som niečo, čo officer nemal -> dať o sebe vedieť (officer si to vypýta a spojí)
    if ns:IsSource() and (ns:StateHash() ~= theirHash or ns:EventsHash() ~= theirEv) then HelloAgain() end
    if freshFromOwner then Comm.freshAsked = nil ns:Print("Fresh data from " .. sender .. " synced.", "important") end
    -- odovzdanie: potvrdiť súčasnému data ownerovi, aké dáta mám (porovná si ich so svojimi)
    if handover then Comm:Send("LEADOK", { from = sender, h = ns:StateHash() }) end
end

---------------------------------------------------------------------------
-- Zmena data ownera (GM): iba keď sú súčasný aj nový online a nový dostal všetky dáta.
--   GM -> LEADREQ (komu) -> súčasný data owner pošle novému celé dáta -> nový: LEADOK (odtlačok)
--   -> súčasný porovná so svojimi: LEADREADY -> GM zmení data ownera. Inak ostáva súčasný.
---------------------------------------------------------------------------
local function isOnline(name)
    if ns.SameName(name, ns.PlayerName()) then return true end
    local r = ns.roster[ns.Short(name)]
    return r ~= nil and r.online ~= false
end

function Comm:StartHandover(newName)
    if not ns:IsGM() then return end
    newName = ns.Short(newName)
    local cur = ns:Leader()
    if not cur then ns:DoOp({ op = "leader", name = newName }) return end
    if ns.SameName(cur, newName) then return end
    if not isOnline(cur) or not isOnline(newName) then
        ns:Print("The data owner can be changed only when both " .. cur .. " and " .. newName .. " are online.", "important")
        return
    end
    -- staršia verzia addonu odovzdanie nepozná
    for _, n in ipairs({ cur, newName }) do
        local v = not ns.SameName(n, ns.PlayerName()) and Comm.versions[ns.Short(n)]
        if v and ns.VersionLess(v, "0.5.13") then
            ns:Print(n .. " uses GuildSR v" .. v .. " - the data owner can be handed over only when both have v0.5.13 or newer.", "important")
            return
        end
    end
    local token = {}
    Comm.handover = { to = newName, from = cur, token = token }
    ns:Print("Handing the data over from " .. cur .. " to " .. newName .. ". This can take a few minutes - both must stay online.", "important")
    if ns.SameName(cur, ns.PlayerName()) then Comm:HandoverSend(newName) else Comm:Send("LEADREQ", { to = newName }) end
    C_Timer.After(900, function()
        if Comm.handover and Comm.handover.token == token then
            Comm.handover = nil
            ns:Print("Handover to " .. newName .. " did not finish (offline, or the data changed meanwhile). " .. cur .. " stays the data owner - try again.", "important")
        end
    end)
end

-- súčasný data owner: pošli novému celé dáta
function Comm:HandoverSend(to)
    if not ns:IsSource() then return end
    Comm.handoverTo = { name = ns.Short(to), t = GetTime() }
    Comm:BroadcastFull(false, to, nil, true)
end

handlers.LEADREQ = function(d, sender)
    if type(d) ~= "table" or not ns:IsGM(sender) or not ns:IsSource() then return end
    local to = ns.Short(d.to)
    if not to or not ns:IsOfficer(to) then return end
    Comm:HandoverSend(to)
end

local function handoverReady(to)
    local h = Comm.handover
    if not h or not ns.SameName(h.to, to) then return end
    Comm.handover = nil
    if ns:DoOp({ op = "leader", name = h.to }) then
        ns:Print(h.to .. " received all data and is now the data owner.", "important")
    end
end

handlers.LEADOK = function(d, sender)
    local ho = Comm.handoverTo
    if type(d) ~= "table" or not ho or not ns.SameName(ho.name, sender) or GetTime() - ho.t > 900 then return end
    if not ns:IsSource() then return end
    if tonumber(d.h) ~= ns:StateHash() then
        -- dáta sa medzitým zmenili: pošli ešte raz
        ho.tries = (ho.tries or 0) + 1
        if ho.tries <= 2 then ho.t = GetTime() Comm:BroadcastFull(false, sender, nil, true) end
        return
    end
    Comm.handoverTo = nil
    if ns:IsGM() then handoverReady(sender) else Comm:Send("LEADREADY", { to = sender }) end
end

handlers.LEADREADY = function(d, sender)
    if type(d) ~= "table" or not ns:Leader() or not ns.SameName(sender, ns:Leader()) then return end
    handoverReady(ns.Short(d.to))
end

-- Ak som poslal SR a žiadny officer ho nepotvrdil (neboli online), pošli znova.
-- pendingSR sa zmaže až potvrdením (ACK) od officera.
-- view: raidy z dát officera (po synchronizácii) - posielať iba to, čo v nich chýba
function Comm:ResendMySR(view)
    local me = ns.PlayerName()
    local pending = ns:CharDB().pendingSR
    for raidId, items in pairs(pending) do
        local r = ns:GetRaid(raidId)
        local onlyMissing = view ~= nil
        if view and type(view[raidId]) == "table" then
            local vr = view[raidId]
            r = { status = r and r.status or vr.status, sr = type(vr.sr) == "table" and vr.sr or {},
                srBy = type(vr.srBy) == "table" and vr.srBy or {}, srAt = type(vr.srAt) == "table" and vr.srAt or {} }
        elseif view and r then
            r = { status = r.status, sr = {}, srBy = {}, srAt = {} } -- officer tento raid nemá
        end
        if not r or r.status ~= "open" then
            pending[raidId] = nil
        elseif r.srBy and r.srBy[me] and not ns.SameName(r.srBy[me], me)
            and (tonumber(r.srAt and r.srAt[me]) or 0) > (tonumber((ns:CharDB().pendingSRAt or {})[raidId]) or 0) then
            pending[raidId] = nil -- officer mi SR zmenil neskôr, jeho verzia platí
        else
            local cur = r.sr[me] or {}
            local same = #cur == #items
            if same then
                for i = 1, #items do if cur[i] ~= items[i] then same = false end end
            end
            if onlyMissing and same then
                pending[raidId] = nil
            elseif ns:DoOp({ op = "sr", id = raidId, name = me, items = ns.DeepCopy(items),
                at = (ns:CharDB().pendingSRAt or {})[raidId] }) then
                Comm:ExpectAck(raidId)
            end
        end
    end
end

-- HELLO až keď je načítaný guild roster (potom vieme overiť officerov, ktorí odpovedia)
local function SendHello(tries)
    if not Comm:RosterReady() and tries < 15 then
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
        C_Timer.After(2, function() SendHello(tries + 1) end)
        return
    end
    Comm:Send("HELLO", MyHello())
    Comm:Send("SUREQ", { dig = ns.Signups:Digest() })
    C_Timer.After(15, function() Comm:RequestRaids() end)
end

ns:On("GSR_READY", function()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    C_Timer.After(5, function() SendHello(0) end)
end)

---------------------------------------------------------------------------
-- Signupy: synchronizácia nezávislá od rev (rev sa u hráčov môže rozísť)
--   SUREQ  - "pošlite mi signupy" (po prihlásení)
--   SUSYNC - officer pošle signupy otvorených raidov, hráč ich zlúči
---------------------------------------------------------------------------
local pendingSU
local suSentTo = {}
handlers.SUREQ = function(d, sender, channel, rawSender)
    if not ns:IsSource() or pendingSU then return end
    if suSentTo[sender] and GetTime() - suSentTo[sender] < 600 then return end
    -- odpovedať iba ak má hráč iné signupy ako ja (inak by každé prihlásenie spustilo prenos)
    local theirs = type(d) == "table" and type(d.dig) == "table" and d.dig or {}
    local mine, differs = ns.Signups:Digest(), false
    for id, v in pairs(mine) do if theirs[id] ~= v then differs = true end end
    if not differs then return end
    suSentTo[sender] = GetTime() -- rovnakému hráčovi najviac raz za 10 minút
    pendingSU = C_Timer.NewTimer(1 + math.random() * 4, function()
        pendingSU = nil
        local out, any = {}, false
        for _, r in ipairs(ns.Signups:Upcoming()) do
            if (r.signups and next(r.signups)) or (r.suDel and next(r.suDel)) then
                out[r.id] = { s = r.signups or {}, d = r.suDel or {} }
                any = true
            end
        end
        if any then Comm:Send("SUSYNC", { raids = out, v2 = true }) end
    end)
end

handlers.SUSYNC = function(d, sender)
    if type(d) ~= "table" or type(d.raids) ~= "table" then return end
    if not ns:IsSource(sender) then return end
    if pendingSU then pendingSU:Cancel() pendingSU = nil end -- iný officer už poslal
    if ns.Signups:Merge(d.raids) then ns:Fire("GSR_STATE_CHANGED") end
end

---------------------------------------------------------------------------
-- Raid, ktorý viedol zástupca (raid leader nebol online): leader si ho vypýta od hocikoho online
--   RAIDREQ  {raids = {id = mt}} - raid leader: "kto má novšie údaje o týchto raidoch?"
--   RAIDDATA {raid}              - ktokoľvek s novšou verziou (odpovie jeden)
---------------------------------------------------------------------------
function Comm:RequestRaids()
    if not ns:Leader() or not ns:IsSource() then return end
    local want, any = {}, false
    for id, r in pairs(ns:S().raids) do
        if r.status ~= "closed" then
            want[id] = tonumber(r.mt) or 0
            any = true
        end
    end
    if any then self:Send("RAIDREQ", { raids = want }) end
end

local pendingRaid = {}
handlers.RAIDREQ = function(d, sender)
    if type(d) ~= "table" or type(d.raids) ~= "table" or not ns:IsSource(sender) then return end
    -- odpovedajú iba officeri (neúplná kópia od bežného člena by prepísala raid, napr. bez výhier)
    if not ns:IsOfficer() then return end
    for id, mt in pairs(d.raids) do
        local r = type(id) == "string" and ns:S().raids[id]
        if r and r.status ~= "closed" and (tonumber(r.mt) or 0) > (tonumber(mt) or 0) and not pendingRaid[id] then
            pendingRaid[id] = C_Timer.NewTimer(1 + math.random() * 5, function()
                pendingRaid[id] = nil
                local cur = ns:S().raids[id]
                if cur then Comm:Send("RAIDDATA", { raid = ns.DeepCopy(cur) }) end
            end)
        end
    end
end

handlers.RAIDDATA = function(d, sender)
    if type(d) ~= "table" or type(d.raid) ~= "table" or type(d.raid.id) ~= "string" then return end
    local id = d.raid.id
    if pendingRaid[id] then pendingRaid[id]:Cancel() pendingRaid[id] = nil end -- niekto iný už poslal
    if not ns:Leader() or not ns:IsSource() or not ns:IsOfficer(sender) then return end
    local cur = ns:S().raids[id]
    if not cur or cur.status == "closed" or d.raid.status == "closed" then return end
    -- iba raid vedený zástupcom (manager nie je raid leader) a novší, než mám
    local mgr = type(d.raid.manager) == "string" and d.raid.manager or nil
    if not mgr or ns.SameName(mgr, ns:Leader()) or not ns:IsOfficer(mgr) then return end
    if (tonumber(d.raid.mt) or 0) <= (tonumber(cur.mt) or 0) then return end
    if ns:DoOp({ op = "raidsync", id = id, raid = d.raid }) then
        ns:Print("Got the data of " .. ns:RaidLabel(cur) .. " (run by " .. mgr .. ") from " .. sender .. ".", "important")
    end
end

---------------------------------------------------------------------------
-- Rozpis raidov od hráčov, keď data owner nie je online (nový alebo zaostalý hráč):
--  1. hráč sa opýta guildy (PEERQ), ostatní mu šepnú odtlačok svojho rozpisu raidov (PEERH)
--  2. ak sa aspoň PEER_MIN hráčov a PEER_SHARE z odpovedí zhodne, vypýta si rozpis od jedného z nich
--     (prednosť má officer) (PEERREQ) a ten mu ho pošle šepotom (PEERSCHED)
--  3. rozpis sa prijme iba ak jeho odtlačok sedí so zhodou väčšiny
-- Posiela sa IBA rozpis naplánovaných raidov (inštancia, dátum, počet SR) - žiadne SR, signupy, body
-- ani história. Keď príde data owner, jeho dáta nahradia všetko (moje SR a signupy sa mu pošlú znova).
-- Officeri rozpis od hráčov neprijímajú.
---------------------------------------------------------------------------
local PEER_MIN, PEER_SHARE, PEER_WAIT = 5, 0.7, 12
Comm.PEER_MIN, Comm.PEER_SHARE = PEER_MIN, PEER_SHARE
local peerAsked, peerSent, peerReplied = {}, {}, {}
Comm.peerBad = {}

-- Je online data owner (alebo mi práve niekto z officerov posiela dáta)?
-- Nový hráč data ownera ešte nepozná - vtedy rozhodne, či mi officer ohlásil dáta.
local function SourceOnline()
    for _, t in pairs(Comm.fullExpected) do
        if GetTime() - t < 300 then return true end
    end
    -- nový hráč data ownera nepozná: meno z rozpisu od hráčov (iba nápoveda, neukladá sa)
    local l = ns:Leader() or Comm.peerLeaderHint
    if not l then return false end
    local r = ns.roster[ns.Short(l)]
    return r and r.online and ns:IsOfficer(l) and true or false
end


-- kedy som naposledy mal dáta od data ownera (na tejto postave, v tejto guilde)
function Comm:MarkOwnerSync()
    local c = ns:CharDB()
    c.ownerSync = type(c.ownerSync) == "table" and c.ownerSync or {}
    c.ownerSync[ns:GuildKey()] = ns.Now()
end
local function OwnerSyncRecent()
    local c = ns:CharDB()
    local t = type(c.ownerSync) == "table" and tonumber(c.ownerSync[ns:GuildKey()]) or 0
    return ns.Now() - t < 6 * 3600
end
-- online hráči (okrem mňa) a z nich tí, o ktorých viem, že majú addon
local function OnlineAddonUsers()
    local all, known = 0, 0
    for name, r in pairs(ns.roster) do
        if r.online and not ns.SameName(name, ns.PlayerName()) then
            all = all + 1
            if Comm.versions[name] then known = known + 1 end
        end
    end
    return all, known
end

function Comm:PeerCheck()
    if not IsInGuild() or not Comm:RosterReady() then return end
    if ns:IsOfficer() then return end
    if Comm.sourceSynced or Comm.peerAsk or Comm.peerWant then return end
    if OwnerSyncRecent() and not ns:S().peerSync then return end -- mám dáta od data ownera z posledných 6 h
    if (OnlineAddonUsers()) < PEER_MIN then return end -- málo ľudí online
    if SourceOnline() then return end
    Comm.peerAsk = { t = GetTime(), votes = {} }
    Comm:Send("PEERQ", {}, "GUILD")
    C_Timer.After(PEER_WAIT, function() Comm:PeerTally() end)
end

handlers.PEERQ = function(d, sender, channel)
    if channel ~= "GUILD" or ns.SameName(sender, ns.PlayerName()) then return end
    if ns:IsOfficer(sender) then return end
    local st = ns:S()
    if #(st.raidOrder or {}) == 0 and not next(st.events or {}) then return end
    if st.peerSync then return end -- sám mám iba rozpis od hráčov (nehlasujem ním)
    if peerAsked[sender] and GetTime() - peerAsked[sender] < 60 then return end
    peerAsked[sender] = GetTime()
    -- pri veľa ľuďoch online odpovie iba časť (stačí ~12 hlasov)
    local all, known = OnlineAddonUsers()
    local online = known >= PEER_MIN and known or all
    if online > 12 and math.random() > 12 / online then return end
    C_Timer.After(0.5 + math.random() * 4, function()
        peerReplied[sender] = GetTime()
        Comm:Send("PEERH", { k = ns:MyScheduleKey() }, "WHISPER", sender)
    end)
end

handlers.PEERH = function(d, sender, channel)
    local a = Comm.peerAsk
    if channel ~= "WHISPER" or not a or type(d) ~= "table" or type(d.k) ~= "string" or #d.k > 80 then return end
    if GetTime() - a.t > PEER_WAIT + 3 then return end
    if not ns.roster[ns.Short(sender)] then return end
    a.votes[ns.Short(sender)] = { k = d.k, o = ns:IsOfficer(sender) }
end

local function Shuffle(t)
    for i = #t, 2, -1 do local j = math.random(i) t[i], t[j] = t[j], t[i] end
    return t
end

function Comm:PeerTally()
    local a = Comm.peerAsk
    Comm.peerAsk = nil
    if not a or Comm.sourceSynced or SourceOnline() then return end
    local total, count = 0, {}
    for _, v in pairs(a.votes) do
        total = total + 1
        count[v.k] = (count[v.k] or 0) + 1
    end
    local best, bc = nil, 0
    for k, c in pairs(count) do if c > bc then best, bc = k, c end end
    if not best or bc < PEER_MIN or bc < total * PEER_SHARE then
        if total > 0 then
            ns:Print(string.format("Raid schedule: %d of %d players who answered agree - not enough (need %d and %d%%). Waiting for the data owner.",
                bc, total, PEER_MIN, math.floor(PEER_SHARE * 100)))
        end
        return
    end
    if best == ns:MyScheduleKey() then Comm.peerDone = true return end -- mám rovnaký rozpis ako väčšina
    local officers, others = {}, {}
    for n, v in pairs(a.votes) do
        if v.k == best and not Comm.peerBad[n] then table.insert(v.o and officers or others, n) end
    end
    local pool = Shuffle(officers)
    for _, n in ipairs(Shuffle(others)) do pool[#pool + 1] = n end
    Comm:PeerRequest(best, bc, total, pool, 1)
end

function Comm:PeerRequest(key, agree, total, pool, try)
    if #pool == 0 or try > 5 then Comm.peerWant = nil return end
    local from = table.remove(pool, 1)
    local want = { from = from, k = key, t = GetTime(), agree = agree, total = total, pool = pool, try = try }
    Comm.peerWant = want
    Comm:Send("PEERREQ", { k = key }, "WHISPER", from)
    C_Timer.After(60, function()
        if Comm.peerWant == want then Comm:PeerRequest(key, agree, total, pool, try + 1) end
    end)
end

handlers.PEERREQ = function(d, sender, channel)
    if channel ~= "WHISPER" or type(d) ~= "table" or type(d.k) ~= "string" then return end
    if not ns.roster[ns.Short(sender)] or ns:IsOfficer(sender) then return end
    -- iba hráčovi, ktorý sa práve pýtal a ja som mu odpovedal
    if not peerReplied[sender] or GetTime() - peerReplied[sender] > PEER_WAIT + 5 * 60 + 30 then return end
    if peerSent[sender] and GetTime() - peerSent[sender] < 300 then return end
    local sched = ns:Schedule()
    if ns.ScheduleKey(sched) ~= d.k then return end
    -- malá správa bez kompresie (príjemca od hráča nič nerozbaľuje a prijme najviac 40 častí)
    local payload = ns.Ser.Encode({ k = "PEERSCHED", d = sched, p = ns.PROTOCOL, v = ns.VERSION })
    if Comm.PartCount(payload) > 40 then return end
    peerSent[sender] = GetTime()
    peerReplied[sender] = nil
    Comm:Send("PEERSCHED", { __payload = payload }, "WHISPER", sender)
end

handlers.PEERSCHED = function(sched, sender, channel)
    local w = Comm.peerWant
    if channel ~= "WHISPER" or not w or not ns.SameName(sender, w.from) then return end
    if type(sched) ~= "table" or type(sched.raids) ~= "table" then return end
    if ns.ScheduleKey(sched) ~= w.k then
        ns:Print("Raid schedule from " .. sender .. " did not match what the other players have - ignored.", "important")
        Comm.peerBad[ns.Short(sender)] = true -- v tomto prihlásení ho už nežiadať
        Comm:PeerRequest(w.k, w.agree, w.total, w.pool, w.try + 1)
        return
    end
    Comm.peerWant = nil
    if Comm.sourceSynced or ns:IsOfficer() then return end
    local st = ns:S()
    if (tonumber(sched.epoch) or 0) < (tonumber(st.epoch) or 0) then return end
    local del = type(st.raidDel) == "table" and st.raidDel or {}
    local added = 0
    for _, e in ipairs(sched.raids) do
        local id = type(e) == "table" and e.id
        if type(id) == "string" and #id <= 64 and not st.raids[id] and not del[id] and ns.LootData[e.instance]
            and (e.status == "open" or e.status == "locked") then
            local r = { sr = {}, attendance = {}, awards = {}, awarded = {}, mt = 0 }
            for _, k in ipairs(ns.SCHED_FIELDS) do
                local v = e[k]
                if type(v) == "string" or type(v) == "number" then r[k] = v end
            end
            r.srCount = math.max(1, math.min(20, math.floor(tonumber(r.srCount) or 1)))
            r.date = tonumber(r.date) or ns.Now()
            if type(r.instance) ~= "string" then r = nil end
            if r then
                st.raids[id] = r
                table.insert(st.raidOrder, id)
                added = added + 1
            end
        end
    end
    local addedEv = 0
    if type(sched.events) == "table" and ns.Events and ns.Events.AddFromSchedule then
        for _, x in ipairs(sched.events) do
            if ns.Events.AddFromSchedule(st, x) then addedEv = addedEv + 1 end
        end
    end
    -- data ownera si neukladám (iba nápoveda, kým nepríde jeho FULL); hranicu officer ranku prevezmem,
    -- iba ak ju ešte nemám nastavenú (nový hráč) - inak by som data ownera nespoznal ako officera
    if type(sched.leader) == "string" and sched.leader ~= "" then Comm.peerLeaderHint = sched.leader end
    if not st.rankSet and tonumber(sched.rank) then
        st.config.officerMaxRank = math.max(0, math.min(9, math.floor(tonumber(sched.rank))))
    end
    if added == 0 and addedEv == 0 then Comm.peerDone = true HelloAgain() return end
    ns.SortRaidOrder(st)
    st.peerSync = ns.Now()
    st.rev = (st.rev or 0) + 1
    ns:InvalidateHash()
    Comm.peerDone = true
    ns:Fire("GSR_STATE_CHANGED")
    -- ak je data owner predsa online (napr. som ho nespoznal ako officera), pošle mi svoje dáta
    HelloAgain()
    C_Timer.After(180, function() if ns:S().peerSync then HelloAgain() end end)
    ns:Print(string.format("Got the schedule from %s (%d of %d players who answered have the same): %d raid(s), %d event(s). SRs, sign-ups, points and history come from the data owner when they are online.",
        sender, w.agree, w.total, added, addedEv), "important")
end

ns:On("GSR_READY", function()
    -- najprv počkať na data ownera (jeho dáta prídu do minúty), potom skúsiť hráčov (najviac 3x)
    local tries = 0
    local function step()
        tries = tries + 1
        if Comm.sourceSynced or Comm.peerDone or tries > 3 then return end
        Comm:PeerCheck()
        C_Timer.After(300, step)
    end
    C_Timer.After(45 + math.random() * 15, step)
end)

-- Roll správy (spracúva Roll.lua)
function Comm:Register(kind, fn)
    handlers[kind] = fn
end
