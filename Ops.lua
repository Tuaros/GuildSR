-- GuildSR - operácie nad dátami
-- Každá zmena je "operácia". Aplikuje sa lokálne a pošle sa celej guilde, kde ju
-- každý addon overí (oprávnenie, pravidlá) a aplikuje rovnako.
local ADDON, ns = ...

local Ops = {}
ns.Ops = Ops

local OFFICER_ONLY = {
    create = true, delete = true, status = true, attend = true, attendBulk = true,
    close = true, award = true, config = true, additem = true, adjust = true,
    drop = true, dropset = true, dropdel = true, collector = true, manager = true, rolltime = true, plusone = true, srcount = true, dname = true, groups = true, assign = true, rcbuffs = true, reschedule = true,
    delitem = true, unaward = true, closesync = true, leader = true, raidsync = true,
    reset = true, resetpw = true,
}

-- Kým má raid správcu, tieto operácie smie robiť iba správca (alebo GM)
-- čo smie zástupca (officer, ktorý prevzal raid ako manager, keď raid leader nemôže prísť)
local SUBSTITUTE = {
    status = true, attend = true, attendBulk = true, award = true, unaward = true, drop = true,
    dropset = true, dropdel = true, collector = true, rolltime = true, handed = true, plusone = true, srcount = true, groups = true, assign = true, rcbuffs = true, reschedule = true,
}

local MANAGED = {
    status = true, attend = true, attendBulk = true, close = true, award = true, delete = true,
    drop = true, dropset = true, dropdel = true, collector = true, manager = true, rolltime = true, plusone = true, srcount = true, groups = true, assign = true, rcbuffs = true, reschedule = true,
    unaward = true, closesync = true,
}

-- Môže tento hráč meniť raid? (officer, a ak má raid správcu, tak iba správca alebo GM)
function ns:CanManage(raid, name)
    name = name or ns.PlayerName()
    if not self:IsOfficer(name) then return false end
    if self:Leader() then
        -- raid leader mení všetko; zástupca iba raid, ktorý prevzal
        return ns.SameName(name, self:Leader()) or (raid and raid.manager and ns.SameName(raid.manager, name) and raid.status ~= "closed") or false
    end
    if not raid or not raid.manager then return true end
    return ns.SameName(raid.manager, name) or self:IsGM(name)
end

local VALID_DROP = { pending = true, awarded = true, done = true, de = true, bank = true }

-- Drop = item, ktorý padol v raide (z loot okna alebo z loot správy v chate)
function ns.FindDrop(r, key)
    for _, d in ipairs(r and r.drops or {}) do
        if d.key == key then return d end
    end
    return nil
end

local VALID_ATT = { present = true, late = true, bench = true, excused = true, noshow = true }
local MAX_RAIDS = 40

local SEEN_MAX = 400

-- začiatok id zmeny = krstné meno autora (malými písmenami, iba písmená)
local function UidPrefix(name)
    local first = type(name) == "string" and name:match("^%s*(%S+)") or "?"
    return (first:lower():gsub("[^%a\128-\255]", ""))
end
ns.UidPrefix = UidPrefix

-- čas aktuálne aplikovanej zmeny (rovnaký u všetkých), inak teraz
function ns.OpNow() return ns.opTime or ns.Now() end

function ns:ApplyOp(op, sender)
    if type(op) ~= "table" or type(op.op) ~= "string" then return false, "bad message" end
    if op.uid ~= nil then
        -- id zmeny musí patriť odosielateľovi (inak by niekto vedel "obsadiť" id cudzej zmeny)
        if type(op.uid) ~= "string" or #op.uid > 80 then return false, "bad message" end
        -- (staršie verzie addonu: celé meno bez medzier, alebo prvých 8 znakov mena)
        local pre = UidPrefix(sender)
        local full = (sender or ""):gsub("[:%s]", "")
        local ok = (op.uid:sub(1, #pre) == pre and op.uid:sub(#pre + 1):match("^%d+:%d+:%d+$"))
            or (op.uid:sub(1, #full) == full and op.uid:sub(#full + 1):match("^%d+:%d+:%d+$"))
            or (op.uid:match("^(.-):%d+:%d+$") == (sender or ""):sub(1, 8))
            or (op.uid:match("^(.-):%d+:%d+$") == (ns.StripRealm(sender) or ""):match("^(%S+)"):sub(1, 8))
        if not ok then return false, "bad id" end
    end
    local handler = Ops[op.op]
    if not handler then return false, "unknown operation " .. tostring(op.op) end
    sender = ns.Short(sender)
    if OFFICER_ONLY[op.op] and not self:IsOfficer(sender) then
        return false, "no permission (officer rank required)"
    end
    -- je nastavený raid leader: dáta mení iba on (nastavenia aj GM, raid leadera iba GM).
    -- Zástup: iný officer môže viesť raid, ktorý prevezme (manager) - dochádzka, loot, roll, zámok.
    -- Raid zatvára (body) iba raid leader.
    local leader = self:Leader()
    if leader and OFFICER_ONLY[op.op] and op.op ~= "leader" and not ns.SameName(sender, leader)
        and not ((op.op == "config" or op.op == "resetpw") and self:IsGM(sender)) then
        local rr = type(op.id) == "string" and self:S().raids[op.id] or nil
        local open = rr and rr.status ~= "closed"
        local takeName = ns.Short(op.name)
        local takes = op.op == "manager" and open and takeName and ns.SameName(takeName, sender)
            and (not rr.manager or ns.SameName(rr.manager, sender))
        local runs = SUBSTITUTE[op.op] and open and rr.manager and ns.SameName(rr.manager, sender)
        if not (takes or runs) then
            return false, "only the data owner (" .. leader .. ") can change this"
        end
    end
    local st = self:S()
    -- tá istá zmena druhýkrát (opakované odoslanie, prehranie po synchronizácii) -> ignorovať
    st.seenOps = type(st.seenOps) == "table" and st.seenOps or {}
    if op.uid and st.seenOps[op.uid] then return false, "duplicate" end
    -- zmeny spred resetu guildy (staršie dáta, opakované odosielanie) -> ignorovať
    local ut0 = op.uid and tonumber(op.uid:match(":(%d+):%d+$"))
    if (tonumber(st.epoch) or 0) > 0 and op.op ~= "reset" and (not ut0 or ut0 < st.epoch) then return false, "stale" end
    local r = type(op.id) == "string" and st.raids[op.id] or nil
    if r and r.manager then
        local editsOther = op.op == "sr" and ns.Short(op.name) and not ns.SameName(ns.Short(op.name), sender)
        if (MANAGED[op.op] or editsOther) and not self:CanManage(r, sender) then
            return false, "only the raid manager (" .. r.manager .. ") can change this raid"
        end
    end
    -- čas vzniku zmeny (z jej id) - aby časy v dátach boli u všetkých rovnaké
    local ut = op.uid and tonumber(op.uid:match(":(%d+):%d+$"))
    ns.opTime = (ut and ut <= ns.Now() + 300) and ut or nil
    local ok, err = handler(st, op, sender)
    if ok then
        -- čas poslednej zmeny raidu od officera (pri spájaní dát vyhrá novšia verzia raidu;
        -- SR a signupy hráčov sa spájajú zvlášť po hráčoch)
        -- (automatický zámok SR nie: stará kópia raidu by inak prebila novšie dáta zástupcu)
        if type(op.id) == "string" and st.raids[op.id] and op.op ~= "sr" and op.op ~= "signup"
            and not (op.op == "status" and op.auto) then
            local rr = st.raids[op.id]
            rr.mt = math.max(tonumber(rr.mt) or 0, ns.OpNow())
        end
        if op.op == "config" or op.op == "additem" or op.op == "delitem" or op.op == "dname" then
            st.cfgT = math.max(st.cfgT or 0, ns.OpNow())
        end
        st.rev = st.rev + 1
        -- verzia dát pre synchronizáciu rastie iba pri zmenách od officerov
        if self:IsOfficer(sender) then st.orev = (st.orev or 0) + 1 end
        -- čas poslednej zmeny od officera (z času vzniku zmeny, rovnaký u všetkých)
        if self:IsOfficer(sender) and op.uid then
            local t = tonumber(op.uid:match(":(%d+):%d+$"))
            if t and t > (st.lastOpT or 0) and t <= ns.Now() + 300 then st.lastOpT = t end
        end
        if op.uid then
            st.seenOps[op.uid] = true
            st.seenOrder = type(st.seenOrder) == "table" and st.seenOrder or {}
            table.insert(st.seenOrder, op.uid)
            while #st.seenOrder > SEEN_MAX do st.seenOps[table.remove(st.seenOrder, 1)] = nil end
        end
        if ns.Comm and ns.Comm.Remember then ns.Comm:Remember(op, sender) end
        st.updatedAt = ns.Now()
        st.updatedBy = sender or "?"
        self:Fire("GSR_STATE_CHANGED", op)
    end
    ns.opTime = nil
    return ok, err
end

-- Lokálna akcia hráča: aplikuj a pošli ostatným
local opCounter = 0
function ns:DoOp(op)
    if not op.uid then
        -- jednoznačné id: meno + náhodné číslo + čas vzniku + počítadlo
        opCounter = (opCounter + 1) % 1000000
        if not ns.uidSalt then ns.uidSalt = math.random(0, 99999) end
        op.uid = UidPrefix(ns.PlayerName()) .. ns.uidSalt .. ":" .. ns.Now() .. ":" .. opCounter
    end
    local ok, err = self:ApplyOp(op, ns.PlayerName())
    if ok then
        if ns.Events and ns.Events.Outbox then ns.Events:Outbox(op) end
        -- ak sa správu nepodarí odoslať (napr. počas dlhého boja), skúšať ďalej až ~15 minút
        local tries = 0
        local function send()
            ns.Comm:Send("OP", op, nil, nil, nil, function()
                tries = tries + 1
                if tries <= 30 then C_Timer.After(30, send) end
            end)
        end
        send()
    else
        -- "stale" = moja stará verzia, officer ju medzitým zmenil (nie je to chyba)
        if err ~= "stale" then self:Print("|cffff4040" .. tostring(err or "error") .. "|r", "important") end
    end
    return ok, err
end

---------------------------------------------------------------------------

function Ops.create(st, op, sender)
    if type(op.id) ~= "string" or st.raids[op.id] then return false, "raid already exists" end
    if not ns.LootData[op.inst] then return false, "unknown instance" end
    local count = math.floor(tonumber(op.srCount) or st.config.srPerRaid)
    if count < 1 or count > 20 then return false, "SR per player must be 1-20 (maximum 20)" end
    st.raids[op.id] = {
        id = op.id, instance = op.inst, srCount = count,
        status = "open", created = tonumber(op.created) or ns.OpNow(), createdBy = sender,
        date = tonumber(op.date) or tonumber(op.created) or ns.OpNow(),
        plusOne = (tonumber(op.plusOne) == 0 or tonumber(op.plusOne) == 1) and tonumber(op.plusOne) or nil,
        plannedAt = ns.OpNow(), -- skutočný čas naplánovania (created môže byť skôr pri importe)
        -- o sekundu novšie: pri spájaní s kópiou zo staršej verzie (bez plusOne / plannedAt) vyhrá táto
        mt = ns.OpNow() + 1,
        sr = {}, attendance = {}, awards = {}, awarded = {},
    }
    table.insert(st.raidOrder, op.id)
    ns.SortRaidOrder(st)
    -- staré uzavreté raidy prečistiť (otvorený zabudnutý raid sa preskočí, nezastaví čistenie)
    local i = 1
    while #st.raidOrder > MAX_RAIDS and i <= #st.raidOrder do
        local oldest = st.raidOrder[i]
        local r = st.raids[oldest]
        if r and r.status ~= "closed" then
            i = i + 1
        else
            table.remove(st.raidOrder, i)
            st.raids[oldest] = nil
            -- záznam o odmazaní, aby ho spájanie dát nevrátilo
            st.raidDel = type(st.raidDel) == "table" and st.raidDel or {}
            st.raidDel[oldest] = math.max(tonumber(r and r.mt) or 0, ns.OpNow())
        end
    end
    return true
end

function Ops.delete(st, op)
    if not st.raids[op.id] then return false, "raid does not exist" end
    local mt = tonumber(st.raids[op.id].mt) or 0
    st.raids[op.id] = nil
    -- záznam o zmazaní, aby ho spájanie dát nevrátilo (aj raid zmazaný hneď po vytvorení)
    st.raidDel = type(st.raidDel) == "table" and st.raidDel or {}
    st.raidDel[op.id] = math.max(ns.OpNow(), mt)
    for i = #st.raidOrder, 1, -1 do
        if st.raidOrder[i] == op.id then table.remove(st.raidOrder, i) end
    end
    return true
end

function Ops.status(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is closed" end
    if op.status ~= "open" and op.status ~= "locked" then return false, "bad status" end
    if op.status == "locked" and r.status ~= "locked" then r.lockedAt = ns.OpNow() end
    r.status = op.status
    return true
end

function Ops.sr(st, op, sender)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    local name = ns.Short(op.name) or sender
    local officer = ns:IsSource(sender) or (r.manager and ns.SameName(r.manager, sender) and ns:IsOfficer(sender))
    if not officer then
        if name ~= sender and not ns.SameName(name, sender) then
            return false, "you can only change your own SR (" .. tostring(name) .. " vs " .. tostring(sender) .. ")"
        end
        name = sender -- hráč smie meniť iba seba, vždy pod svojím vlastným menom
    end
    if r.status == "closed" then return false, "raid is closed" end
    if type(op.items) ~= "table" then return false, "bad list" end
    -- čas, kedy hráč SR vybral (pri opätovnom poslaní pôvodný čas)
    local at = math.min(ns.Now() + 300, tonumber(op.at) or ns.OpNow())
    -- čas od hráča najviac deň dozadu (inak by sa zámok SR dal obísť starým časom)
    at = math.max(at, (ns.opTime or ns.OpNow()) - 86400, tonumber(r.plannedAt) or tonumber(r.created) or 0)
    -- zamknuté: SR vybrané ešte pred zamknutím (a doručené až teraz pri Sync) sa prijme
    if r.status == "locked" and not officer and not (r.lockedAt and at < r.lockedAt) then
        return false, "SRs are locked"
    end
    r.srAt = type(r.srAt) == "table" and r.srAt or {}
    -- staré SR poslané znova nesmie prepísať novšiu zmenu od officera
    if not officer and r.srAt[name] and r.srAt[name] > at and r.srBy and r.srBy[name]
        and not ns.SameName(r.srBy[name], name) then
        return false, "stale"
    end
    if #op.items > r.srCount then return false, "maximum " .. r.srCount .. " SR" end
    local seen, clean = {}, {}
    for _, id in ipairs(op.items) do
        id = tonumber(id)
        if not id then return false, "bad item ID" end
        if seen[id] then return false, "you can SR an item only once" end
        if not ns.Loot:IsInInstance(r.instance, id) then return false, "item does not belong to this instance" end
        seen[id] = true
        table.insert(clean, id)
    end
    r.sr[name] = (#clean > 0) and clean or nil
    r.srBy = r.srBy or {}
    r.srBy[name] = sender
    r.srAt[name] = at
    -- officer zmenil moje SR -> moje staré "neodoslané" SR už neposielať znova
    if name == ns.PlayerName() and sender ~= name then
        ns:CharDB().pendingSR[op.id] = nil
    end
    ns.MergeRaidNames(r)
    return true
end

function Ops.attend(st, op)
    local r = st.raids[op.id]
    if not r or r.status == "closed" then return false, "raid does not exist or is closed" end
    local name = ns.Short(op.name)
    if not name then return false, "missing name" end
    if op.status ~= nil and not VALID_ATT[op.status] then return false, "bad status" end
    r.attendance[name] = op.status
    ns.MergeRaidNames(r)
    return true
end

function Ops.attendBulk(st, op)
    local r = st.raids[op.id]
    if not r or r.status == "closed" then return false, "raid does not exist or is closed" end
    if type(op.map) ~= "table" then return false, "bad data" end
    for name, status in pairs(op.map) do
        local n = ns.Short(name)
        if n and VALID_ATT[status] then r.attendance[n] = status end
    end
    ns.MergeRaidNames(r)
    return true
end

function Ops.close(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is already closed" end
    ns.Points.CloseRaid(st, r)
    return true
end

function Ops.award(st, op, sender)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    local name, item = ns.Short(op.name), tonumber(op.item)
    if not name or not item then return false, "missing name or item" end
    -- ochrana pred dvojitým pridelením (dvojklik, opakované kliknutie)
    local d0 = op.key and ns.FindDrop(r, op.key)
    if d0 and d0.winner == name and d0.status ~= "pending" then return false, "already awarded to " .. name end
    local last = r.awards[#r.awards]
    if last and last.name == name and last.item == item and (ns.OpNow() - (last.t or 0)) < 120
        and (not op.key or not last.key or op.key == last.key) then
        return false, "already awarded to " .. name
    end
    local entry = {
        name = name, item = item, roll = tonumber(op.roll), bonus = tonumber(op.bonus),
        sr = op.sr and true or false, os = op.os and true or nil, gold = op.gold and true or nil, t = ns.OpNow(), by = sender,
        key = type(op.key) == "string" and op.key or nil,
        afterClose = r.status == "closed" or nil,
    }
    table.insert(r.awards, entry)
    local leader = ns:Leader()
    if leader and not ns.SameName(sender, leader) then
        -- zástupca: body sa nemenia hneď (môže mať staré body), vynuluje ich raid leader pri zatvorení
        r.awarded[name .. ":" .. item] = true
        entry.deferred = true
    else
        entry.prev = ns.Points.OnAward(st, r, name, item)
    end
    -- prepojiť s dropom (ak existuje)
    local d = op.key and ns.FindDrop(r, op.key)
    if not d then
        for _, x in ipairs(r.drops or {}) do
            if x.item == item and x.status == "pending" then d = x break end
        end
    end
    if d then
        d.winner = name
        d.status = (d.holder and ns.SameName(d.holder, name)) and "done" or "awarded"
    end
    return true
end

-- Výsledok zatvoreného raidu od officera: prepíše raid a body jeho inštancie (všetci rovnako)
function Ops.closesync(st, op)
    local d = op.data
    if type(d) ~= "table" or type(d.raid) ~= "table" then return false, "bad data" end
    local raid = d.raid
    if type(op.id) ~= "string" or raid.id ~= op.id or raid.status ~= "closed" then return false, "bad raid" end
    if not ns.LootData[raid.instance] then return false, "unknown instance" end
    if type(raid.sr) ~= "table" or type(raid.attendance) ~= "table" then return false, "bad raid" end
    raid.awards = type(raid.awards) == "table" and raid.awards or {}
    raid.awarded = type(raid.awarded) == "table" and raid.awarded or {}
    raid.srCount = tonumber(raid.srCount) or 2
    if not st.raids[op.id] then table.insert(st.raidOrder, op.id) end
    st.raids[op.id] = raid
    ns.SortRaidOrder(st)
    ns.Points.ImportClose(st, d)
    return true
end

-- Zrušenie pridelenia (omyl): odstráni výhru, vráti bonus, drop späť na "pending"
function Ops.unaward(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    local d = type(op.key) == "string" and ns.FindDrop(r, op.key) or nil
    local name = ns.Short(op.name) or (d and d.winner)
    local item = tonumber(op.item) or (d and d.item)
    if not name or not item then return false, "nothing to undo" end
    local idx
    for i = #r.awards, 1, -1 do
        local a = r.awards[i]
        if a.name == name and a.item == item and (not op.key or not a.key or a.key == op.key) then idx = i break end
    end
    if not idx then return false, "no award found for " .. name end
    local a = table.remove(r.awards, idx)
    if a.deferred then
        local still = false
        for _, x in ipairs(r.awards) do if x.name == name and x.item == item then still = true end end
        if not still then r.awarded[name .. ":" .. item] = nil end
    else
        ns.Points.OnUnaward(st, r, name, item, a.prev, a.afterClose)
    end
    if d then
        d.winner = nil
        d.status = op.status and VALID_DROP[op.status] and op.status or "pending"
    end
    return true
end

function Ops.drop(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    local item = tonumber(op.item)
    if type(op.key) ~= "string" or not item then return false, "bad drop" end
    r.drops = r.drops or {}
    if ns.FindDrop(r, op.key) then return false, "drop already listed" end
    table.insert(r.drops, {
        key = op.key, item = item, boss = type(op.boss) == "string" and op.boss or "",
        t = tonumber(op.t) or ns.OpNow(), status = "pending", holder = ns.Short(op.holder),
    })
    while #r.drops > 200 do table.remove(r.drops, 1) end
    return true
end

function Ops.dropset(st, op)
    local r = st.raids[op.id]
    local d = r and ns.FindDrop(r, op.key)
    if not d then return false, "drop not found" end
    if op.holder then d.holder = (op.holder ~= "") and ns.Short(op.holder) or nil end
    if op.winner then d.winner = (op.winner ~= "") and ns.Short(op.winner) or nil end
    if op.how then d.how = (op.how ~= "") and tostring(op.how) or nil end
    if op.status then
        if not VALID_DROP[op.status] then return false, "bad drop status" end
        d.status = op.status
    end
    if d.status == "awarded" and d.winner and d.holder and ns.SameName(d.holder, d.winner) then d.status = "done" end
    return true
end

-- Odovzdanie itemu výhercovi (trade) - smie aj zberač (collector), ktorý nie je officer
function Ops.handed(st, op, sender)
    local r = st.raids[op.id]
    local d = r and type(op.key) == "string" and ns.FindDrop(r, op.key)
    if not d then return false, "drop not found" end
    if not (ns:CanManage(r, sender) or (r.collector and ns.SameName(r.collector, sender))) then
        return false, "only the collector or an officer can do this"
    end
    if d.status ~= "awarded" or not d.winner then return false, "item is not awarded" end
    d.holder = d.winner
    d.status = "done"
    return true
end

function Ops.dropdel(st, op)
    local r = st.raids[op.id]
    if not r or not r.drops then return false, "raid does not exist" end
    for i = #r.drops, 1, -1 do
        if r.drops[i].key == op.key then table.remove(r.drops, i) return true end
    end
    return false, "drop not found"
end

function Ops.collector(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    r.collector = ns.Short(op.name)
    return true
end

local CONFIG_KEYS = {
    srPerRaid = { 1, 20 }, bonusPerRaid = { 0, 1000 }, benchBonus = { 0, 1000 },
    latePenalty = { 0, 1000 }, noShowPenalty = { 0, 1000 }, resetAfterMisses = { 1, 20 },
    officerMaxRank = { 0, 9 }, rollTime = { 5, 120 }, minQuality = { 0, 5 },
    rcOfficers = { 0, 1 }, -- officeri vidia prehľad buffov pri ready checku
    plusOneMS = { 0, 1 }, -- +1 MS: výherca MS itemu má pri ďalších MS rolloch v raide nižšiu prioritu
    autoLock = { 0, 1 }, -- SR sa zamknú samé 2 min po začiatku raidu
}

function Ops.config(st, op, sender)
    local range = CONFIG_KEYS[op.key]
    local v = tonumber(op.value)
    if not range or not v then return false, "bad setting" end
    if op.key == "officerMaxRank" and not ns:IsGM(sender) then return false, "only the GM can change the officer rank" end
    v = math.floor(v)
    if v < range[1] or v > range[2] then return false, string.format("value must be %d-%d", range[1], range[2]) end
    st.config[op.key] = v
    if op.key == "officerMaxRank" then st.rankSet = { v = v, t = ns.OpNow(), by = sender } end
    return true
end

function Ops.additem(st, op)
    local id = tonumber(op.item)
    if not id or not ns.LootData[op.inst] then return false, "bad item or instance" end
    st.customItems[op.inst] = st.customItems[op.inst] or {}
    st.customItems[op.inst][id] = type(op.boss) == "string" and op.boss or ""
    if st.hiddenItems and st.hiddenItems[op.inst] then st.hiddenItems[op.inst][id] = nil end
    ns.Loot:Invalidate()
    return true
end

-- Odstránenie itemu z loot tabuľky (napr. Forever zmenil loot). Body hráčov ostávajú.
function Ops.delitem(st, op)
    local id = tonumber(op.item)
    if not id or not ns.LootData[op.inst] then return false, "bad item or instance" end
    if st.customItems[op.inst] then st.customItems[op.inst][id] = nil end
    st.hiddenItems = st.hiddenItems or {}
    st.hiddenItems[op.inst] = st.hiddenItems[op.inst] or {}
    st.hiddenItems[op.inst][id] = true
    ns.Loot:Invalidate()
    return true
end

function Ops.adjust(st, op, sender)
    local id, name = tonumber(op.item), ns.Short(op.name)
    if not id or not name or not ns.LootData[op.inst] then return false, "bad data" end
    -- ručne meniť body smie GM, alebo raid manager otvoreného raidu tejto inštancie
    -- (ak žiadny otvorený raid tejto inštancie managera nemá, smie ktorýkoľvek officer)
    if not ns:IsGM(sender) then
        local managed, mine = false, false
        for _, r in pairs(st.raids) do
            if r.instance == op.inst and r.status ~= "closed" and r.manager then
                managed = true
                if ns.SameName(r.manager, sender) then mine = true end
            end
        end
        if managed and not mine then return false, "only the GM or the raid manager can change points here" end
    end
    local v = tonumber(op.value)
    if v then v = math.max(0, math.floor(v)) end
    ns.Points.Adjust(st, name, op.inst, id, v, sender)
    return true
end

-- Raid leader pošle všetkým raid, ktorý viedol zástupca (dochádzka, loot), spojený so svojím
function Ops.raidsync(st, op)
    local raid = op.raid
    if type(op.id) ~= "string" or type(raid) ~= "table" or raid.id ~= op.id then return false, "bad raid" end
    local cur = st.raids[op.id]
    if not cur then return false, "raid does not exist" end
    if cur.status == "closed" or raid.status == "closed" then return false, "raid is closed" end
    if not ns.LootData[raid.instance] or raid.instance ~= cur.instance then return false, "bad raid" end
    if type(raid.sr) ~= "table" or type(raid.attendance) ~= "table" then return false, "bad raid" end
    raid.awards = type(raid.awards) == "table" and raid.awards or {}
    raid.awarded = type(raid.awarded) == "table" and raid.awarded or {}
    raid.srCount = tonumber(raid.srCount) or cur.srCount
    st.raids[op.id] = ns.MergeRaid(ns.DeepCopy(cur), raid)
    return true
end

-- Raid leader (iba GM): jediný, kto mení dáta. Prázdne meno = bez leadera (menia officeri).
function Ops.leader(st, op, sender)
    if not ns:IsGM(sender) then return false, "only the GM can set the data owner" end
    local name = ns.Short(op.name)
    if name and not ns:IsOfficer(name) then return false, name .. " is not an officer" end
    st.leader = name
    st.leaderT = ns.OpNow()
    return true
end

-- Reset guildy (iba data owner; heslo overí jeho addon pred odoslaním). Každý si pred tým uloží zálohu.
function Ops.reset(st, op, sender)
    local leader = ns:Leader()
    if not leader or not ns.SameName(sender, leader) then return false, "only the data owner can reset the guild data" end
    local epoch = ns.OpNow()
    if epoch <= (tonumber(st.epoch) or 0) then return false, "stale" end
    ns:Backup("before guild reset", true, st)
    ns.WipeGuild(st, epoch)
    ns:Print("Guild data was reset by " .. sender .. "." .. (ns:CanKeepBackups() and " A backup was saved (Officer -> Backups)." or ""), "important")
    return true
end

-- Heslo na reset guildy (iba GM): odtlačok so soľou; prázdne = bez hesla (reset nie je možný)
function Ops.resetpw(st, op, sender)
    if not ns:IsGM(sender) then return false, "only the GM can set the reset password" end
    if op.h ~= nil and (type(op.h) ~= "string" or #op.h > 40 or type(op.s) ~= "string" or #op.s > 20) then return false, "bad message" end
    local t = ns.OpNow()
    if type(st.resetPw) == "table" and (tonumber(st.resetPw.t) or 0) > t then return false, "stale" end
    st.resetPw = op.h and { h = op.h, s = op.s, t = t } or { t = t }
    return true
end

function Ops.manager(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    local name = ns.Short(op.name)
    if name then
        -- s raid leaderom môže officer prevziať raid aj pred zamknutím (Sync SRs, potom Lock)
        if r.status ~= "locked" and not ns:Leader() then return false, "lock the SRs first, then pick a raid manager" end
        if not ns:IsOfficer(name) then return false, name .. " is not an officer" end
    end
    r.manager = name
    return true
end

-- Čas na roll v sekundách pre konkrétny raid (nastavuje správca raidu)
-- Párovanie Discord mena (Raid-Helper, podľa Discord ID) s postavou v guilde - zdieľa sa s officermi
function Ops.dname(st, op)
    local uid = type(op.uid2) == "string" and op.uid2 or nil
    if not uid or #uid > 40 or not uid:match("^%w+$") then return false, "bad Discord id" end
    -- uložené v nastaveniach guildy: synchronizujú sa a porovnávajú ako ostatné nastavenia (aj so staršími verziami)
    st.config.dnames = type(st.config.dnames) == "table" and st.config.dnames or {}
    local n = type(op.n) == "string" and ns.Short(op.n) or nil
    st.config.dnames[uid] = {
        d = type(op.d) == "string" and op.d:sub(1, 60) or nil,
        n = n, del = not n or nil,
        class = type(op.class) == "string" and op.class:sub(1, 20) or nil,
        t = ns.OpNow(),
    }
    return true
end

-- +1 MS pre jeden raid: 1 = zapnuté, 0 = vypnuté, nil = podľa pravidla guildy
function Ops.plusone(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is closed" end
    local v = tonumber(op.value)
    r.plusOne = (v == 0 or v == 1) and v or nil
    return true
end

-- presun raidu na iný deň / čas (napr. málo ľudí): prihlášky aj SR zostanú, zamknuté SR sa znova otvoria
-- a automatické zamknutie prebehne až v novom čase
function Ops.reschedule(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is closed" end
    local when = tonumber(op.date)
    if not when or when < ns.OpNow() - 600 or when > ns.OpNow() + 90 * 86400 then return false, "bad date" end
    local old = ns.RaidDate(r)
    r.date = math.floor(when)
    r.dateAt = ns.OpNow() -- čas presunu: pri spájaní dát vyhrá novší termín
    -- SR sa znova otvoria iba v raide, ktorý ešte nezačal (žiadna dochádzka, drop ani výhra)
    local started = next(r.attendance or {}) or #(r.drops or {}) > 0 or #(r.awards or {}) > 0
    if r.status == "locked" and not started then r.status = "open" end
    if not started then r.lockedAt = nil end
    if ns.Loot and ns.Loot.InstanceName then
        ns:Print(string.format("%s moved from %s to %s.", ns.Loot:InstanceName(r.instance),
            date("%a %d.%m. %H:%M", old), date("%a %d.%m. %H:%M", r.date)), "important")
    end
    return true
end

-- zmena počtu SR na hráča v naplánovanom raide (existujúce SR sa nemažú)
function Ops.srcount(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is closed" end
    local n = tonumber(op.count)
    if not n or n < 1 or n > 20 or n % 1 ~= 0 then return false, "SR per player must be 1-20" end
    r.srCount = n
    return true
end

function Ops.rolltime(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    local sec = tonumber(op.sec)
    if sec and (sec < 5 or sec > 120) then return false, "roll time must be 5-120 s" end
    r.rollTime = sec and math.floor(sec) or nil
    return true
end
