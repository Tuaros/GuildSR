-- GuildSR - komunikácia medzi addonmi (addon správy cez GUILD / RAID kanál)
--
-- Správy:
--   HELLO {rev}         - po prihlásení: "mám verziu dát X"
--   FULL  {state,force} - officer pošle celé dáta (iba od officera sa prijmú)
--   OP    {op...}       - jedna zmena (pozri Ops.lua)
--   ROLL / ROLLEND      - informácia o prebiehajúcom rolle (pre okno u hráčov)
local ADDON, ns = ...

local Comm = {}
ns.Comm = Comm

local PREFIX = "GuildSR"
local CHUNK = 230
local queue = {}
local sending = false
local inbox = {}
local msgCounter = 0

local SUCCESS = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0

local function rawSend(text, channel, target)
    local r = C_ChatInfo.SendAddonMessage(PREFIX, text, channel, target)
    return r == nil or r == true or r == SUCCESS
end

local function pump()
    if #queue == 0 then sending = false return end
    local item = queue[1]
    if InCombatLockdown() then
        C_Timer.After(2, pump) -- počas boja počkať (Midnight/Forever obmedzenia)
        return
    end
    if rawSend(item.text, item.channel, item.target) then
        table.remove(queue, 1)
        C_Timer.After(0.25, pump)
    else
        item.tries = (item.tries or 0) + 1
        if item.tries > 30 then
            table.remove(queue, 1)
        end
        C_Timer.After(1.2, pump)
    end
end

function Comm:Send(kind, data, channel, target)
    if not channel then
        if not IsInGuild() then return end
        channel = "GUILD"
    end
    local payload = ns.Ser.Encode({ k = kind, d = data, p = ns.PROTOCOL, v = ns.VERSION })
    msgCounter = (msgCounter + 1) % 100000
    local id = string.format("%xg%x", time() % 4096, msgCounter)
    local n = math.ceil(#payload / CHUNK)
    if n < 1 then n = 1 end
    for i = 1, n do
        local part = payload:sub((i - 1) * CHUNK + 1, i * CHUNK)
        table.insert(queue, { text = id .. ";" .. i .. ";" .. n .. ";" .. part, channel = channel, target = target })
    end
    if not sending then
        sending = true
        pump()
    end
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
    local key = sender .. ":" .. id
    local box = inbox[key]
    if not box then
        box = { n = n, parts = {}, got = 0, t = GetTime() }
        inbox[key] = box
    end
    if not box.parts[i] then
        box.parts[i] = part
        box.got = box.got + 1
    end
    if box.got < box.n then return end
    inbox[key] = nil
    local msg = ns.Ser.Decode(table.concat(box.parts))
    if type(msg) ~= "table" or not msg.k then return end
    -- niekto má novšiu verziu -> ja mám starú
    if msg.v and ns.VersionLess(ns.VERSION, msg.v) and not Comm.newerWarned then
        Comm.newerWarned = true
        Comm:ShowOutdated(msg.v)
    end
    Comm.versions[sender] = msg.v
    if GuildSRDB.ui.debugComm then
        local d = msg.d
        local what = type(d) == "table" and d.op and (" op=" .. tostring(d.op)) or ""
        ns:Print(string.format("|cff888888<- %s from %s (%s, v%s)%s|r", tostring(msg.k), tostring(rawSender), tostring(channel), tostring(msg.v), what))
    end
    if msg.v and ns.VersionLess(msg.v, ns.VERSION) and ns:IsOfficer() and not Comm.oldWarned[sender] then
        Comm.oldWarned[sender] = true
        ns:Print(string.format("|cffff8040%s uses an old GuildSR (v%s, you have v%s) - they were notified.|r", sender, tostring(msg.v), ns.VERSION), "important")
        -- upozorniť aj jeho (staré verzie túto správu vypíšu do chatu)
        Comm:Send("NACK", { outdated = true, latest = ns.VERSION,
            err = "your GuildSR is OUTDATED (v" .. tostring(msg.v) .. "). Please update to v" .. ns.VERSION .. "." }, "WHISPER", rawSender)
    end
    -- po prihlásení ešte nemusí byť načítaný guild roster -> nevieme, kto je officer.
    -- Správy odložíme a spracujeme, keď roster príde (inak by sa dáta od officera zahodili).
    if not Comm:RosterReady() then
        if #Comm.early < 60 then table.insert(Comm.early, { msg.k, msg.d, sender, channel, rawSender }) end
        return
    end
    local h = handlers[msg.k]
    if h then h(msg.d, sender, channel, rawSender) end
end)

Comm.early = {}
function Comm:RosterReady()
    if not IsInGuild() then return true end
    return next(ns.roster) ~= nil
end

ns:On("GSR_ROSTER", function()
    if #Comm.early == 0 or not Comm:RosterReady() then return end
    local list = Comm.early
    Comm.early = {}
    for _, m in ipairs(list) do
        local h = handlers[m[1]]
        if h then pcall(h, m[2], m[3], m[4], m[5]) end
    end
end)

-- staré nedokončené správy upratať
C_Timer.NewTicker(60, function()
    local now = GetTime()
    for k, box in pairs(inbox) do
        if now - box.t > 300 then inbox[k] = nil end
    end
end)

handlers.OP = function(op, sender, channel, rawSender)
    local ok, err = ns:ApplyOp(op, sender)
    if type(op) == "table" and op.op == "sr" and ns:IsOfficer() then
        if ok then
            Comm:Send("ACK", { id = op.id, n = type(op.items) == "table" and #op.items or 0 }, "WHISPER", rawSender or sender)
        elseif err ~= "drop already listed" then
            ns:Print(string.format("|cffff4040Rejected SR from %s:|r %s", tostring(rawSender or sender), tostring(err)), "important")
        end
    elseif not ok and GuildSRDB.ui.debugComm then
        ns:Print("|cff888888   rejected: " .. tostring(err) .. "|r")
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
    if not ok and ns:IsOfficer() and op and op.op == "sr" then
        -- dáme hráčovi vedieť, prečo jeho SR neprešlo
        Comm:Send("NACK", { err = err, id = op.id }, "WHISPER", rawSender or sender)
    end
end

handlers.ACK = function(d, sender)
    if type(d) ~= "table" or not d.id then return end
    local chr = ns:CharDB()
    chr.ackSR = chr.ackSR or {}
    chr.ackSR[d.id] = sender
    if Comm.awaitAck[d.id] then
        Comm.awaitAck[d.id] = nil
        ns:Print("|cff40ff40Your SR was received by " .. sender .. ".|r", "important")
    end
    ns:Fire("GSR_STATE_CHANGED")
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
    if not ns:IsOfficer() then ns:Print("Officers only.") return end
    self:Send("REQSR", { t = ns.Now() })
    ns:Print("Asked all online members with GuildSR to re-send their SRs.", "important")
end

handlers.REQSR = function(d, sender)
    if not ns:IsOfficer(sender) then return end
    ns.Signups:ResendMine()
    local me = ns.PlayerName()
    local pending = ns:CharDB().pendingSR
    for _, r in ipairs(ns:OpenRaids()) do
        local items = pending[r.id] or r.sr[me]
        if items and #items > 0 and r.status == "open" then
            if ns:DoOp({ op = "sr", id = r.id, name = me, items = ns.DeepCopy(items) }) then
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
        if d.latest and ns.VersionLess(ns.VERSION, d.latest) and not Comm.newerWarned then
            Comm.newerWarned = true
            Comm:ShowOutdated(d.latest)
        end
        return
    end
    if d.err then
        ns:Print("|cffff4040SR rejected (" .. sender .. "):|r " .. tostring(d.err), "important")
    end
end

StaticPopupDialogs["GUILDSR_OUTDATED"] = {
    text = "|cff33ff99GuildSR|r\n\nYour GuildSR is outdated.\nYou have v%s, your guild already uses v%s.\n\nPlease update the addon so your SRs and points stay in sync.",
    button1 = OKAY,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function Comm:ShowOutdated(latest)
    ns.outdated = latest
    ns:Print("|cffff4040Your GuildSR is outdated (v" .. ns.VERSION .. "). Your guild uses v" .. tostring(latest) .. " - please update.|r", "important")
    -- aj do chatu, aby si to hráč určite všimol
    ns:Chat("|cffff4040Your GuildSR is outdated (v" .. ns.VERSION .. "). Your guild uses v" .. tostring(latest) .. " - please update.|r")
    StaticPopup_Show("GUILDSR_OUTDATED", ns.VERSION, tostring(latest))
    ns:Fire("GSR_STATE_CHANGED")
end

---------------------------------------------------------------------------
-- Synchronizácia celých dát
---------------------------------------------------------------------------
local pendingFull

function Comm:BroadcastFull(force)
    if not ns:IsOfficer() then
        ns:Print("Only officers can sync data.", "important")
        return
    end
    if force and not ns:CanForceSync() then
        ns:Print("Only the GM or the raid manager can overwrite the guild's data. Sending normally (only newer data is accepted).", "important")
        force = false
    end
    local st = ns.DeepCopy(ns:S())
    -- log posielame iba posledných 100 záznamov
    local log = {}
    for i = math.max(1, #st.log - 99), #st.log do table.insert(log, st.log[i]) end
    st.log = log
    self:Send("FULL", { state = st, force = force and true or false })
    ns:Print("Sending data to the guild (rev " .. st.rev .. ").")
end

local helloResend = {}
handlers.HELLO = function(d, sender)
    if type(d) ~= "table" then return end
    -- prihlásil sa officer: pošli mu moje signupy (mohol byť offline, keď som sa prihlásil na raid)
    if ns:IsOfficer(sender) and (not helloResend[sender] or GetTime() - helloResend[sender] > 600) then
        helloResend[sender] = GetTime()
        C_Timer.After(3 + math.random() * 6, function() ns.Signups:ResendMine() end)
    end
    if not ns:IsOfficer() then return end
    local myRev = ns:S().rev
    if (tonumber(d.rev) or 0) >= myRev then return end
    -- odpovie iba jeden officer: náhodné oneskorenie, zruší sa ak už niekto poslal
    if pendingFull then return end
    pendingFull = C_Timer.NewTimer(1 + math.random() * 4, function()
        pendingFull = nil
        Comm:BroadcastFull(false)
    end)
end

handlers.FULL = function(d, sender)
    if type(d) ~= "table" or type(d.state) ~= "table" then return end
    if not ns:IsOfficer(sender) then return end
    local inRev = tonumber(d.state.rev) or 0
    local myRev = ns:S().rev
    if pendingFull and inRev >= myRev then
        pendingFull:Cancel()
        pendingFull = nil
    end
    local force = d.force and ns:CanForceSync(sender)
    if inRev > myRev or force then
        if not ns.SameName(sender, ns.PlayerName()) then
            ns:Backup("data from " .. sender)
        end
        ns:ReplaceState(d.state)
        ns:Fire("GSR_STATE_CHANGED")
        ns:Print("Data synced from " .. sender .. " (rev " .. inRev .. ").")
        Comm:ResendMySR()
        ns.Signups:ResendMine()
    end
end

-- Ak som poslal SR a officeri ho nemajú (neboli online), pošli znova
function Comm:ResendMySR()
    local me = ns.PlayerName()
    local pending = ns:CharDB().pendingSR
    for raidId, items in pairs(pending) do
        local r = ns:GetRaid(raidId)
        if not r or r.status ~= "open" then
            pending[raidId] = nil
        elseif r.srBy and r.srBy[me] and r.srBy[me] ~= me then
            pending[raidId] = nil -- SR mi nastavil officer, jeho verzia platí
        else
            local cur = r.sr[me] or {}
            local same = #cur == #items
            if same then
                for i = 1, #items do if cur[i] ~= items[i] then same = false end end
            end
            if not same then
                if ns:DoOp({ op = "sr", id = raidId, name = me, items = items }) then Comm:ExpectAck(raidId) end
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
    Comm:Send("HELLO", { rev = ns:S().rev })
    Comm:Send("SUREQ", { t = ns.Now() })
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
handlers.SUREQ = function(d, sender)
    if not ns:IsOfficer() or pendingSU then return end
    pendingSU = C_Timer.NewTimer(1 + math.random() * 4, function()
        pendingSU = nil
        local out, any = {}, false
        for _, r in ipairs(ns.Signups:Upcoming()) do
            if r.signups and next(r.signups) then out[r.id] = r.signups any = true end
        end
        if any then Comm:Send("SUSYNC", { raids = out }) end
    end)
end

handlers.SUSYNC = function(d, sender)
    if type(d) ~= "table" or type(d.raids) ~= "table" then return end
    if not ns:IsOfficer(sender) then return end
    if pendingSU then pendingSU:Cancel() pendingSU = nil end -- iný officer už poslal
    if ns.Signups:Merge(d.raids) then ns:Fire("GSR_STATE_CHANGED") end
end

-- Roll správy (spracúva Roll.lua)
function Comm:Register(kind, fn)
    handlers[kind] = fn
end
