-- GuildSR - jadro: databáza, udalosti, oprávnenia, pomocné funkcie
local ADDON, ns = ...
_G.GuildSR = ns

ns.VERSION = "0.8.1"
ns.PROTOCOL = 2

-- Predvolené nastavenia (officeri ich môžu meniť v záložke Officer)
ns.DEFAULT_CONFIG = {
    srPerRaid        = 2,    -- počet SR na raid (dá sa prepísať pri vytváraní raidu)
    bonusPerRaid     = 100,  -- + body za každý ďalší raid s rovnakým SR
    benchBonus       = 100,  -- bench (online, načas) a mal SR
    latePenalty      = 50,   -- prišiel neskoro
    noShowPenalty    = 100,  -- prihlásený (mal SR) a neprišiel bez ospravedlnenia
    resetAfterMisses = 2,    -- po koľkých absenciách po sebe (bez ospravedlnenia) sa body zmažú
    officerMaxRank   = 1,    -- guild rank index: 0 = GM, 1 = officer, ... (<= tejto hodnoty = officer)
    rollTime         = 20,   -- sekundy na roll
    minQuality       = 4,    -- od akej kvality ukazovať itemy v loot okne (4 = epic)
    plusOneMS        = 0,    -- 1 = pravidlo +1 MS (výherca MS itemu má pri ďalších MS rolloch nižšiu prioritu)
    autoLock         = 1,    -- 1 = SR sa zamknú samé 2 min po začiatku raidu (data owner)
}

ns.ATT_ORDER = { "present", "late", "bench", "excused", "noshow" }
ns.ATT_LABEL = {
    present = "|cff40ff40Present|r",
    late    = "|cffffd100Late|r",
    bench   = "|cff66ccffBench|r",
    excused = "|cffaaaaaaExcused|r",
    noshow  = "|cffff4040No-show|r",
}

---------------------------------------------------------------------------
-- Pomocné funkcie
---------------------------------------------------------------------------
-- Správy addonu idú do záložky Log (nie do chatu).
-- level "important" = navyše krátko na obrazovke (hore v strede), nie v chate.
-- /gsr chat zapne aj výpis do chatu.
function ns:Print(msg, level)
    msg = tostring(msg)
    if not GuildSRDB or not GuildSRDB.ui then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99GuildSR|r: " .. msg)
        return
    end
    GuildSRDB.msgLog = GuildSRDB.msgLog or {}
    table.insert(GuildSRDB.msgLog, { t = time(), m = msg, l = level })
    while #GuildSRDB.msgLog > 300 do table.remove(GuildSRDB.msgLog, 1) end
    if GuildSRDB.ui.chatOutput then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99GuildSR|r: " .. msg)
    elseif level == "important" and UIErrorsFrame then
        UIErrorsFrame:AddMessage("|cff33ff99GuildSR:|r " .. msg, 1, 0.82, 0)
    end
    ns.unreadLog = (ns.unreadLog or 0) + 1
    ns:Fire("GSR_LOG")
end

-- Priamy výpis do chatu (odpovede na /gsr príkazy)
function ns:Chat(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99GuildSR|r: " .. tostring(msg))
end

-- Mená vo Forever: hra raz vráti iba krstné meno ("Tuaros", napr. UnitName),
-- inokedy celé meno s priezviskom ("Tuaros Whychuck", raid/guild roster, roll správy).
-- ns.Short() vráti vždy jeden tvar: celé meno, ak ho poznáme z guild alebo raid rosteru.
local function StripRealm(name)
    if type(name) ~= "string" or name == "" then return nil end
    if issecretvalue and issecretvalue(name) then return nil end
    local n = (name:match("^([^%-]+)") or name):gsub("^%s+", ""):gsub("%s+$", "")
    if n == "" then return nil end
    return n
end
ns.StripRealm = StripRealm
ns.alias = {}   -- krstné meno (malými) -> celé meno

function ns.Short(name)
    local n = StripRealm(name)
    if not n then return nil end
    if not n:find(" ") then
        local full = ns.alias[n:lower()]
        if full then return full end
    end
    return n
end

-- Rovnaká postava? (Forever: mená môžu prísť s priezviskom alebo realmom, bez ohľadu na veľkosť písmen)
function ns.SameName(a, b)
    if not a or not b then return false end
    a, b = ns.Short(a), ns.Short(b)
    if not a or not b then return false end
    a, b = a:lower(), b:lower()
    if a == b then return true end
    local fa, fb = a:match("^(%S+)"), b:match("^(%S+)")
    return fa ~= nil and fa == fb and (not a:find(" ") or not b:find(" "))
end

-- Porovnanie verzií "0.2.5" < "0.2.10"
function ns.VersionLess(a, b)
    local function parts(v)
        local t = {}
        for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
        return t
    end
    local pa, pb = parts(a), parts(b)
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x < y end
    end
    return false
end

function ns.PlayerName()
    return ns.myName or ns.Short(UnitName("player"))
end

function ns.Now()
    return (GetServerTime and GetServerTime()) or time()
end

function ns.DeepCopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, val in pairs(v) do t[k] = ns.DeepCopy(val) end
    return t
end

local function FillDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            FillDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function ns.IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

-- Item info (asynchrónne načítanie)
local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo

function ns.ItemInfo(id)
    local name, link, quality = GetItemInfoFn(id)
    if not name then
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        local fallback = ns.Loot and ns.Loot.names[id]
        return fallback or ("Item #" .. tostring(id)), nil, 4
    end
    return name, link, quality
end

-- GetItemInfoInstant je v novom klientovi iba v C_Item
function ns.ItemInstant(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not f or not id then return nil end
    return f(id)
end

function ns.ItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then
        return C_Item.GetItemIconByID(id) or 134400
    end
    return select(5, ns.ItemInstant(id)) or 134400
end

function ns.ItemColored(id)
    local name, _, q = ns.ItemInfo(id)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    local hex = (c and c.hex) or "|cffffffff"
    return hex .. name .. "|r"
end

function ns.ItemIDFromLink(text)
    if type(text) ~= "string" then return nil end
    local id = text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$")
    return id and tonumber(id) or nil
end

---------------------------------------------------------------------------
-- Udalosti a interné callbacky
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
ns.frame = frame
local handlers = {}

function ns:On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        -- neznáma udalosť v tomto klientovi nesmie zhodiť načítanie addonu
        if not event:match("^GSR_") then pcall(frame.RegisterEvent, frame, event) end
    end
    table.insert(handlers[event], fn)
end

function ns:Fire(event, ...)
    local list = handlers[event]
    if not list then return end
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, ...)
        if not ok then geterrorhandler()(err) end
    end
end

frame:SetScript("OnEvent", function(_, event, ...)
    ns:Fire(event, ...)
end)

---------------------------------------------------------------------------
-- Databáza (SavedVariables: GuildSRDB)
---------------------------------------------------------------------------
function ns:NewState()
    return {
        rev = 0, orev = 0, updatedAt = 0, updatedBy = "",
        config = ns.DeepCopy(ns.DEFAULT_CONFIG),
        players = {},       -- [meno] = { bonus = { [inst] = { [itemID] = body } }, miss = { [inst] = n } }
        raids = {},         -- [raidId] = raid
        raidDel = {},       -- [raidId] = čas zmazania (aby ich spájanie dát nevrátilo)
        raidOrder = {},     -- poradie raidov
        customItems = {},   -- [inst] = { [itemID] = "boss" }
        log = {},           -- história zmien bodov
    }
end

function ns:GuildKey()
    if IsInGuild() then
        local g = GetGuildInfo("player")
        local me = UnitGUID("player") or "?"
        GuildSRDB.lastGuild = GuildSRDB.lastGuild or {}
        if g and g ~= "" then
            GuildSRDB.lastGuild[me] = g
            return g
        end
        -- tesne po prihlásení hra meno guildy ešte nevráti: použi posledné známe
        if GuildSRDB.lastGuild[me] then return GuildSRDB.lastGuild[me] end
    end
    return "_no_guild"
end

function ns:S()
    local key = self:GuildKey()
    -- rýchla cesta (volá sa veľmi často, napr. pri každom IsOfficer)
    local c = self._st
    if c and self._stKey == key and GuildSRDB.guilds[key] == c and c.orev ~= nil then return c end
    local st = GuildSRDB.guilds[key]
    if not st then
        st = self:NewState()
        GuildSRDB.guilds[key] = st
    end
    FillDefaults(st, { players = {}, raids = {}, raidOrder = {}, customItems = {}, log = {} })
    st.opLog = nil -- už sa nepoužíva (v0.5.4)
    st.config = st.config or {}
    FillDefaults(st.config, ns.DEFAULT_CONFIG)
    -- orev = počet zmien od officerov (rovnaký u všetkých, ktorí ich videli). Starší rev počítal
    -- aj zmeny hráčov a u hráčov sa rozchádzal. Prechod: officer si nechá rev, hráči začnú od 0.
    if st.orev == nil then
        st.orev = 0
        if self:IsOfficer() then st.orev = st.rev or 0 end
    end
    self._st, self._stKey = st, key
    return st
end

-- Odtlačok obsahu dát (bez signupov, logu a pomocných polí). Rovnaký počet zmien, ale iný
-- odtlačok = dáta sa rozišli (napr. dvaja officeri menili dáta, keď neboli online naraz).
local HASH_SKIP = { log = true, seenOps = true, seenOrder = true, opLog = true,
    rev = true, orev = true, updatedAt = true, updatedBy = true, lastOpT = true, mt = true, cfgT = true }
-- prázdne tabuľky sa berú ako neexistujúce (u niekoho {} a u iného nil = rovnaké dáta)
local function canon(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys = {}
    for k in pairs(v) do if not HASH_SKIP[k] then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end
        if ta == "boolean" then return (a and 1 or 0) < (b and 1 or 0) end
        return a < b
    end)
    local parts = {}
    for _, k in ipairs(keys) do
        local c = canon(v[k])
        if c ~= "" then parts[#parts + 1] = tostring(k) .. "=" .. c end
    end
    if #parts == 0 then return "" end
    return "{" .. table.concat(parts, ",") .. "}"
end

local hashCache = {}
function ns:InvalidateHash() hashCache = {} end
ns.Canon = canon

-- Spojenie dvoch verzií dát (moje + od officera) bez straty:
--  - raidy: chýbajúce sa doplnia; ten istý raid -> novšia verzia od officera (mt), SR po hráčoch
--    podľa času (srAt), signupy podľa času zmeny; zmazané raidy (raidDel) sa nevrátia
--  - body: po hráčoch a inštanciách podľa času poslednej zmeny (mt)
--  - nastavenia a loot tabuľky: novšie (cfgT)
local function pickNewer(a, ta, b, tb)
    ta, tb = tonumber(ta) or 0, tonumber(tb) or 0
    if ta ~= tb then return ta > tb end
    return canon(a) >= canon(b)  -- rovnaký čas: rozhodne obsah (u všetkých rovnako)
end

local function RaidWeight(r)
    local att = 0
    for _ in pairs(type(r.attendance) == "table" and r.attendance or {}) do att = att + 1 end
    return #(type(r.awards) == "table" and r.awards or {}) * 10000 + #(type(r.drops) == "table" and r.drops or {}) * 100 + att
end

-- Spojenie dvoch verzií toho istého raidu (o = ich, r = moja). Vráti výslednú verziu.
function ns.MergeRaid(o, r)
    local base, other = o, r
    local rc, oc = r.status == "closed", o.status == "closed"
    if rc ~= oc then
        -- zatvorený raid má vždy prednosť (raid sa nikdy znova neotvorí)
        if rc then base, other = r, o end
    elseif rc and oc and (tonumber(r.closedAt) or 0) ~= (tonumber(o.closedAt) or 0) then
        -- obaja zatvorený: platí prvé zatvorenie
        if (tonumber(r.closedAt) or 0) < (tonumber(o.closedAt) or 0) then base, other = r, o end
    elseif (tonumber(r.mt) or 0) == (tonumber(o.mt) or 0) and RaidWeight(r) ~= RaidWeight(o) then
        -- rovnaký čas zmeny: vyhrá kópia s viac výhrami / dropmi / dochádzkou (tej druhej chýbala zmena z tej istej sekundy)
        if RaidWeight(r) > RaidWeight(o) then base, other = r, o end
    elseif pickNewer(r, r.mt, o, o.mt) then
        base, other = r, o
    end
    -- termín raidu: novší presun vyhrá (aj keď inú zmenu raidu urobil officer so staršou verziou, aj v zatvorenom raide)
    if (tonumber(other.dateAt) or 0) > (tonumber(base.dateAt) or 0) then
        base.date, base.dateAt = other.date, other.dateAt
    end
    if base.status ~= "closed" then
        -- zamknutie SR sa pri spájaní nestratí (napr. automatický zámok na kópii, ktorá inak prehrala),
        -- ak nie je staršie ako presun raidu
        if base.status == "open" and not base.lockedAt and other.status == "locked"
            and (tonumber(other.lockedAt) or 0) > (tonumber(base.dateAt) or 0) then
            base.status, base.lockedAt = "locked", other.lockedAt
        end
        -- SR po hráčoch: novší výber vyhrá
        base.sr = type(base.sr) == "table" and base.sr or {}
        base.srAt = type(base.srAt) == "table" and base.srAt or {}
        base.srBy = type(base.srBy) == "table" and base.srBy or {}
        local oat = type(other.srAt) == "table" and other.srAt or {}
        local osr = type(other.sr) == "table" and other.sr or {}
        local names = {}
        for n in pairs(osr) do names[n] = true end
        for n in pairs(oat) do names[n] = true end
        for n in pairs(names) do
            if (tonumber(oat[n]) or 0) > (tonumber(base.srAt[n]) or 0) or (base.sr[n] == nil and oat[n] == nil and osr[n]) then
                base.sr[n] = osr[n]
                base.srAt[n] = oat[n]
                base.srBy[n] = type(other.srBy) == "table" and other.srBy[n] or nil
            end
        end
        -- signupy
        if ns.Signups and ns.Signups.MergeRaid then ns.Signups.MergeRaid(base, other.signups, other.suDel) end
    end
    return base
end

function ns:MergeStates(mine, new)
    local out = new
    -- zmazané raidy
    local del = {}
    -- (pozor: ipairs by sa pri nil zastavil - prázdna tabuľka namiesto nil)
    for _, src in ipairs({ mine.raidDel or {}, new.raidDel or {} }) do
        if type(src) == "table" then
            for id, t in pairs(src) do if tonumber(t) then del[id] = math.max(del[id] or 0, tonumber(t)) end end
        end
    end
    out.raidDel = del
    -- raidy
    local raids = {}
    for id, r in pairs(new.raids or {}) do if type(r) == "table" then raids[id] = r end end
    for id, r in pairs(mine.raids or {}) do
        local o = raids[id]
        if type(r) ~= "table" then
        elseif not o then
            raids[id] = r
        else
            raids[id] = ns.MergeRaid(o, r)
        end
    end
    for id, t in pairs(del) do
        local r = raids[id]
        if r and (tonumber(r.mt) or 0) <= t then raids[id] = nil end
    end
    out.raids = raids
    local order = {}
    for id in pairs(raids) do order[#order + 1] = id end
    table.sort(order, function(a, b) return ns.RaidOrderLess(raids, a, b) end)
    out.raidOrder = order
    -- body
    local players = {}
    local function insts(p)
        local t = {}
        for _, k in ipairs({ "bonus", "miss", "mt" }) do
            if type(p[k]) == "table" then for inst in pairs(p[k]) do t[inst] = true end end
        end
        return t
    end
    local allNames = {}
    for n in pairs(new.players or {}) do allNames[n] = true end
    for n in pairs(mine.players or {}) do allNames[n] = true end
    for n in pairs(allNames) do
        local a = type(mine.players[n]) == "table" and mine.players[n] or {}
        local b = type((new.players or {})[n]) == "table" and new.players[n] or {}
        local rec = { bonus = {}, miss = {}, mt = {} }
        local all = insts(a)
        for inst in pairs(insts(b)) do all[inst] = true end
        for inst in pairs(all) do
            local at = type(a.mt) == "table" and a.mt[inst] or 0
            local bt = type(b.mt) == "table" and b.mt[inst] or 0
            local src = b
            local ab = { (a.bonus or {})[inst], (a.miss or {})[inst] }
            local bb = { (b.bonus or {})[inst], (b.miss or {})[inst] }
            if pickNewer(ab, at, bb, bt) then src = a end
            rec.bonus[inst] = type(src.bonus) == "table" and src.bonus[inst] or nil
            rec.miss[inst] = type(src.miss) == "table" and src.miss[inst] or nil
            rec.mt[inst] = math.max(tonumber(at) or 0, tonumber(bt) or 0)
        end
        players[n] = rec
    end
    out.players = players
    -- nastavenia, loot tabuľky
    if (tonumber(mine.cfgT) or 0) > (tonumber(new.cfgT) or 0) then
        out.config, out.customItems, out.hiddenItems = mine.config, mine.customItems, mine.hiddenItems
        out.cfgT, out.rankSet = mine.cfgT, mine.rankSet
    end
    -- párovanie Discord mien (v nastaveniach): spojiť po zázname, novší vyhrá (nastavenia sa inak berú celé)
    local dn = {}
    for _, src in ipairs({ type(new.config) == "table" and new.config.dnames, type(mine.config) == "table" and mine.config.dnames }) do
        if type(src) == "table" then
            for uid, e in pairs(src) do
                if type(e) == "table" and (not dn[uid] or (tonumber(e.t) or 0) > (tonumber(dn[uid].t) or 0)) then dn[uid] = e end
            end
        end
    end
    if next(dn) and type(out.config) == "table" then out.config.dnames = dn end
    -- heslo na reset guildy: novšie nastavenie
    local mp, np = type(mine.resetPw) == "table" and mine.resetPw or nil, type(new.resetPw) == "table" and new.resetPw or nil
    if mp and (not np or (tonumber(mp.t) or 0) > (tonumber(np.t) or 0)) then out.resetPw = mp end
    out.epoch = math.max(tonumber(mine.epoch) or 0, tonumber(new.epoch) or 0)
    -- raid leader: novšie nastavenie
    if (tonumber(mine.leaderT) or 0) > (tonumber(new.leaderT) or 0) then
        out.leader, out.leaderT = mine.leader, mine.leaderT
    end
    -- videné zmeny (spojiť, posledných 400)
    local seen, orderS = {}, {}
    for _, src in ipairs({ mine.seenOrder or {}, new.seenOrder or {} }) do
        for _, u in ipairs(type(src) == "table" and src or {}) do
            if not seen[u] then seen[u] = true orderS[#orderS + 1] = u end
        end
    end
    while #orderS > 400 do seen[table.remove(orderS, 1)] = nil end
    out.seenOps, out.seenOrder = seen, orderS
    out.orev = math.max(tonumber(mine.orev) or 0, tonumber(new.orev) or 0)
    out.lastOpT = math.max(tonumber(mine.lastOpT) or 0, tonumber(new.lastOpT) or 0)
    out.rev = math.max(tonumber(mine.rev) or 0, tonumber(new.rev) or 0) + 1
    -- guild eventy (spájajú sa po eventoch, prihlásení po hráčoch)
    if ns.Events and ns.Events.MergeStates then ns.Events.MergeStates(out, mine, new) end
    return out
end

local function hashStr(s)
    local LD = LibStub and LibStub:GetLibrary("LibDeflate", true)
    if LD and LD.Adler32 then return LD:Adler32(s) end
    local h = 0
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 4294967296 end
    return h
end

local function computeHashes(st)
    if hashCache.st == st and hashCache.rev == st.rev then return hashCache.h, hashCache.lh end
    local base = canon({ st.raids, st.players, st.config, st.customItems, st.hiddenItems or {}, st.raidOrder })
    local lh = hashStr(base)
    -- reset guildy a heslo na reset: iba v úplnom odtlačku. Starší odtlačok (bez nich) ostáva pre staršie
    -- verzie addonu, inak by sa s nimi dáta nikdy nezhodli a posielali by sa donekonečna.
    local extra = ""
    if (tonumber(st.epoch) or 0) > 0 then extra = extra .. "|epoch" .. st.epoch end
    if type(st.resetPw) == "table" then extra = extra .. "|pw" .. tostring(st.resetPw.t) end
    local h = extra == "" and lh or hashStr(base .. extra)
    hashCache = { st = st, rev = st.rev, h = h, lh = lh }
    return h, lh
end

-- Odtlačok guild eventov (zvlášť: porovnávajú ho iba verzie, ktoré eventy poznajú - staršie by sa
-- s novšími inak nikdy nezhodli a dáta by sa im posielali dookola)
local evHashCache = {}
function ns:EventsHash(st)
    st = st or self:S()
    if evHashCache.st == st and evHashCache.rev == st.rev then return evHashCache.h end
    local h = hashStr(canon({ st.events or {}, st.evHosts or {}, st.season or {} }))
    evHashCache = { st = st, rev = st.rev, h = h }
    return h
end

-- Odtlačok pre dáta od hráčov (keď data owner nie je online). Presný zápis (s typmi, nič sa nezahadzuje
-- okrem časov zmien), aby jeden hráč nevedel podstrčiť iné dáta s rovnakým odtlačkom (napr. "1" namiesto 1).
-- Časy zmien (mt...) sa neporovnávajú - pri prijatí od hráča sa zmažú (nikdy tak nevyhrajú nad dátami data ownera).
local PEER_SKIP = { mt = true, updatedBy = true, updatedAt = true, peerSync = true, _hash = true, _hashRev = true }
local function peerKeyLess(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == "boolean" then return (a and 1 or 0) < (b and 1 or 0) end
    if ta == "number" or ta == "string" then return a < b end
    return tostring(a) < tostring(b)
end
local function canonPeer(v, out)
    local tv = type(v)
    if tv == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
    elseif tv == "number" then out[#out + 1] = "n" .. string.format("%.17g", v)
    elseif tv == "boolean" then out[#out + 1] = v and "T" or "F"
    elseif tv == "table" then
        local keys = {}
        for k in pairs(v) do if not (type(k) == "string" and PEER_SKIP[k]) then keys[#keys + 1] = k end end
        table.sort(keys, peerKeyLess)
        out[#out + 1] = "{"
        for _, k in ipairs(keys) do
            canonPeer(k, out) out[#out + 1] = "="
            canonPeer(v[k], out) out[#out + 1] = ","
        end
        out[#out + 1] = "}"
    else out[#out + 1] = "?" end
end
-- Rozpis raidov (iba naplánované / otvorené raidy, bez SR, signupov a bodov) - to jediné, čo si hráč
-- môže vypýtať od ostatných hráčov, keď data owner nie je online.
local SCHED_FIELDS = { "id", "instance", "srCount", "status", "date", "plusOne", "created", "createdBy", "plannedAt", "manager", "note" }
ns.SCHED_FIELDS = SCHED_FIELDS
function ns:Schedule(st)
    st = st or self:S()
    local out = {}
    for _, id in ipairs(st.raidOrder or {}) do
        local r = st.raids and st.raids[id]
        if type(r) == "table" and (r.status == "open" or r.status == "locked") then
            local e = {}
            for _, k in ipairs(SCHED_FIELDS) do
                local v = r[k]
                if type(v) == "string" or type(v) == "number" then e[k] = v end
            end
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b) return tostring(a.id) < tostring(b.id) end)
    local ev = ns.Events and ns.Events.ScheduleList and ns.Events.ScheduleList(st) or {}
    local rank = type(st.config) == "table" and tonumber(st.config.officerMaxRank) or nil
    local sched = { raids = out, events = ev, leader = type(st.leader) == "string" and st.leader or "", epoch = tonumber(st.epoch) or 0, rank = rank }
    -- musí sa zmestiť do jednej krátkej správy (40 častí): najprv bez nastavení a textov eventov,
    -- potom bez najvzdialenejších eventov a raidov (rozhoduje iba obsah - u všetkých rovnako)
    local LIMIT = 8800
    local function size() return ns.Ser and #ns.Ser.Encode({ k = "PEERSCHED", d = sched }) or 0 end
    if size() > LIMIT then
        for _, e in ipairs(ev) do e.data, e.note, e.prize = nil, nil, nil end
    end
    local function dropFurthest(list)
        local bi, bd = nil, -1
        for i, x in ipairs(list) do
            local d = tonumber(x.date) or 0
            if d > bd or (d == bd and bi and tostring(x.id) > tostring(list[bi].id)) then bi, bd = i, d end
        end
        if bi then table.remove(list, bi) end
    end
    while #ev > 0 and size() > LIMIT do dropFurthest(ev) end
    while #out > 0 and size() > LIMIT do dropFurthest(out) end
    return sched
end
-- odtlačok rozpisu (presný zápis s typmi + 3 nezávislé hashe)
function ns.ScheduleKey(sched)
    local out = {}
    canonPeer(sched, out)
    local s = table.concat(out)
    local h1, h2 = 0, 0
    local byte = string.byte
    for i = 1, #s do
        local b = byte(s, i)
        h1 = (h1 * 131 + b) % 4294967291
        h2 = (h2 * 65599 + b) % 2147483629
    end
    return string.format("%.0f-%.0f-%.0f-%d", hashStr(s), h1, h2, #s)
end
function ns:MyScheduleKey() return ns.ScheduleKey(self:Schedule()) end

function ns:StateHash(st)
    local h = computeHashes(st or self:S())
    return h
end

function ns:LegacyHash(st)
    local _, lh = computeHashes(st or self:S())
    return lh
end

-- Hráč z iného realmu? (meno "Meno-Realm" s iným realmom ako môj)
function ns.IsForeign(rawName)
    if type(rawName) ~= "string" then return false end
    local function norm(x) return x and (x:gsub("[%s%-']", "")):lower() or nil end
    local realm = norm(rawName:match("%-(.+)$"))
    local mine = norm(GetNormalizedRealmName and GetNormalizedRealmName())
    return realm ~= nil and mine ~= nil and mine ~= "" and realm ~= mine
end

function ns:ReplaceState(newState)
    GuildSRDB.guilds[self:GuildKey()] = newState
    self._st = nil
    self:InvalidateHash()
    if ns.Loot then ns.Loot:Invalidate() end
    self:S()
end

-- Kto smie dáta guildy prepísať nasilu: GM, alebo raid manager (otvorený raid, alebo raid uzavretý za posledných 24 h)
function ns:CanForceSync(name)
    name = name or ns.PlayerName()
    if not self:IsOfficer(name) then return false end
    if self:Leader() then return ns.SameName(name, self:Leader()) end
    if self:IsGM(name) then return true end
    local now = ns.Now()
    for _, r in pairs(self:S().raids) do
        if r.manager and ns.SameName(r.manager, name)
            and (r.status ~= "closed" or (now - (r.closedAt or 0)) < 86400) then
            return true
        end
    end
    return false
end

-- Zálohy dát pred prepísaním iným officerom (posledných 5 pre každú guildu)
local MAX_BACKUPS = 5
-- Zálohy robí a obnovuje iba data owner (bez data ownera officeri). Officer / GM si môže kópiu dát
-- vyžiadať od data ownera (force = uložiť ju aj tak).
function ns:CanKeepBackups()
    local leader = self:Leader()
    if leader then return ns.SameName(leader, ns.PlayerName()) end
    return self:IsOfficer()
end

-- poradie raidov: podľa času vytvorenia, potom id (rovnaké u všetkých, aj po spojení dát)
function ns.RaidOrderLess(raids, a, b)
    local ca, cb = tonumber(raids[a] and raids[a].created) or 0, tonumber(raids[b] and raids[b].created) or 0
    if ca ~= cb then return ca < cb end
    return a < b
end
function ns.SortRaidOrder(st)
    table.sort(st.raidOrder, function(a, b) return ns.RaidOrderLess(st.raids, a, b) end)
end

function ns:Backup(reason, keep, st, force)
    if not force and not self:CanKeepBackups() then return end
    GuildSRDB.backups = GuildSRDB.backups or {}
    local key = self:GuildKey()
    local list = GuildSRDB.backups[key] or {}
    GuildSRDB.backups[key] = list
    st = st or self:S()
    if keep then -- záloha pred resetom guildy: drží sa (iba posledná), nevytlačia ju bežné zálohy
        for i = #list, 1, -1 do if list[i].keep then table.remove(list, i) end end
    end
    table.insert(list, 1, { t = ns.Now(), rev = st.orev, reason = reason, keep = keep or nil, state = ns.DeepCopy(st) })
    local n = 0
    for i = 1, #list do if not list[i].keep then n = n + 1 end end
    for i = #list, 1, -1 do
        if n <= MAX_BACKUPS then break end
        if not list[i].keep then table.remove(list, i) n = n - 1 end
    end
end

-- Heslo na reset guildy (nastavuje GM). Uchováva sa iba odtlačok so soľou, nie heslo.
function ns.PwHash(salt, pw)
    local s = tostring(salt) .. "|" .. tostring(pw)
    local a, b = 5381, 0
    for _ = 1, 200 do
        for i = 1, #s do
            local c = s:byte(i)
            a = (a * 33 + c) % 4294967296
            b = (b * 31 + c + a) % 2147483647
        end
    end
    return string.format("%08x%08x", a, b)
end

-- Reset guildy: zmaže raidy, body, históriu a loot zo všetkých raidov. Ostanú nastavenia
-- (pravidlá, loot tabuľky, officer rank), data owner a heslo na reset.
function ns.WipeGuild(st, epoch)
    -- záznamy o zmazaní: spájanie dát (aj u starších verzií) zmazané raidy nevráti
    local del = {}
    for id in pairs(type(st.raids) == "table" and st.raids or {}) do del[id] = epoch end
    for id, t in pairs(type(st.raidDel) == "table" and st.raidDel or {}) do del[id] = math.max(tonumber(t) or 0, del[id] or 0) end
    st.raids, st.raidOrder, st.raidDel = {}, {}, del
    -- moje neodoslané SR a signupy zo starých raidov (aj ostatných postáv v tejto guilde) zahodiť,
    -- inak by sa poslali znova, keby sa naplánoval raid s rovnakým id
    local suffix = "@" .. ns:GuildKey()
    for key, c in pairs(GuildSRDB.chars or {}) do
        if type(key) == "string" and key:sub(-#suffix) == suffix and type(c) == "table" then
            c.mySignups, c.pendingSR, c.pendingSRAt, c.calInv = {}, {}, nil, nil
        end
    end
    st.players, st.log, st.opLog = {}, {}, nil
    st.epoch = epoch
end

function ns:Backups()
    return (GuildSRDB.backups or {})[self:GuildKey()] or {}
end

function ns:RestoreBackup(i)
    if not self:CanKeepBackups() then
        return false, "Only the data owner (" .. tostring(self:Leader()) .. ") can restore backups."
    end
    local b = self:Backups()[i]
    if not b then return false, "No backup number " .. tostring(i) .. "." end
    self:Backup("before restore")
    local state = ns.DeepCopy(b.state)
    -- obnova platí iba u mňa: dáta sa tvária ako o chvíľu staršie, takže pri ďalšej synchronizácii
    -- ich ostatní neprevezmú. Do guildy ich pošle GM / správca raidu cez "Send data".
    local cur = self:S()
    state.rev = math.max(cur.rev, state.rev or 0) + 1
    state.orev = cur.orev or 0
    state.lastOpT = math.max(0, (cur.lastOpT or 0) - 1)
    -- záloha spred resetu guildy sa obnoví do súčasného obdobia (inak by ju ostatní ignorovali)
    state.epoch = math.max(tonumber(cur.epoch) or 0, tonumber(state.epoch) or 0)
    if type(cur.resetPw) == "table" then state.resetPw = cur.resetPw end
    -- obnovené raidy a body sú teraz najnovšie: záznamy o zmazaní (aj po resete) ich už nezmažú,
    -- ani keď kým data owner pošle dáta (Send data), príde synchronizácia od officera
    local now = ns.Now()
    for _, r in pairs(type(state.raids) == "table" and state.raids or {}) do
        if type(r) == "table" then r.mt = math.max(tonumber(r.mt) or 0, now) end
    end
    for _, p in pairs(type(state.players) == "table" and state.players or {}) do
        if type(p) == "table" then
            p.mt = type(p.mt) == "table" and p.mt or {}
            for _, k in ipairs({ "bonus", "miss", "mt" }) do
                for inst in pairs(type(p[k]) == "table" and p[k] or {}) do p.mt[inst] = now end
            end
        end
    end
    self:ReplaceState(state)
    self:Fire("GSR_STATE_CHANGED")
    return true
end

function ns:CharDB()
    local key = (UnitGUID("player") or "?") .. "@" .. self:GuildKey()
    if not GuildSRDB.chars[key] then
        local old = (StripRealm(UnitName("player")) or "?") .. "@" .. self:GuildKey()
        GuildSRDB.chars[key] = GuildSRDB.chars[old] or { pendingSR = {} }
    end
    GuildSRDB.chars[key].pendingSR = GuildSRDB.chars[key].pendingSR or {}
    return GuildSRDB.chars[key]
end

function ns:Log(st, entry)
    entry.t = ns.Now()
    table.insert(st.log, entry)
    while #st.log > 1000 do table.remove(st.log, 1) end
end

---------------------------------------------------------------------------
-- Guild roster a oprávnenia
---------------------------------------------------------------------------
ns.roster = {}

-- Mapa krstné meno -> celé meno z guild a raid rosteru
function ns:RebuildAliases()
    local map, amb = {}, {}
    local myGUID = UnitGUID("player")
    local function add(full)
        full = StripRealm(full)
        if not full or not full:find(" ") then return end
        local first = full:match("^(%S+)"):lower()
        if map[first] and map[first] ~= full then amb[first] = true else map[first] = full end
    end
    local n = GetNumGuildMembers() or 0
    for i = 1, n do
        local name = GetGuildRosterInfo(i)
        add(name)
        local guid = select(17, GetGuildRosterInfo(i))
        if guid and myGUID and guid == myGUID then ns.myName = StripRealm(name) end
    end
    if IsInGroup() then
        for i = 1, GetNumGroupMembers() do
            local name = GetRaidRosterInfo(i)
            add(name)
            local unit = IsInRaid() and ("raid" .. i) or nil
            if unit and UnitIsUnit(unit, "player") and StripRealm(name) then ns.myName = StripRealm(name) end
        end
    end
    for k in pairs(amb) do map[k] = nil end
    local changed = false
    for k, v in pairs(map) do if ns.alias[k] ~= v then changed = true end end
    ns.alias = map
    if not ns.myName then
        local me = ns.Short(UnitName("player"))
        if me and me:find(" ") then ns.myName = me end
    end
    return changed
end

function ns:RefreshRoster()
    local changed = self:RebuildAliases()
    wipe(self.roster)
    local n = GetNumGuildMembers() or 0
    for i = 1, n do
        local name, rankName, rankIndex, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
        local short = ns.Short(name)
        if short then
            self.roster[short] = { rankIndex = rankIndex, rank = rankName, online = online, class = class,
                level = (type(level) == "number" and not (ns.IsSecret and ns.IsSecret(level))) and level or nil }
        end
    end
    if changed then self:MigrateNames() end
    self:Fire("GSR_ROSTER")
end

-- Zlúči záznamy uložené pod krstným menom do celého mena (napr. "Tuaros" -> "Tuaros Whychuck")
-- V jednom raide môže ten istý hráč prísť raz iba s krstným menom ("Metapal", napr. cez whisper)
-- a raz s priezviskom ("Metapal Oathbroken", z addonu alebo rosteru). Zlúči ich pod plné meno.
local function FirstName(n)
    local f = type(n) == "string" and n:match("^%s*(%S+)")
    return f and f:lower() or ""
end

function ns.MergeRaidNames(r)
    if type(r) ~= "table" then return false end
    local fulls = {}
    local function collect(t)
        for k in pairs(t or {}) do
            if type(k) == "string" and k:find(" ") then
                local f = FirstName(k)
                if fulls[f] and fulls[f] ~= k then fulls[f] = false else fulls[f] = fulls[f] == nil and k or fulls[f] end
            end
        end
    end
    collect(r.sr) collect(r.attendance) collect(r.srBy) collect(r.signups)
    for _, d in ipairs(r.drops or {}) do
        if d.winner and d.winner:find(" ") then collect({ [d.winner] = true }) end
    end
    local changed = false
    local function move(t, short, full, prefer)
        if not t or t[short] == nil then return end
        if t[full] == nil or (prefer and prefer(t[short], t[full])) then t[full] = t[short] end
        t[short] = nil
        changed = true
    end
    local shorts = {}
    for _, t in ipairs({ r.sr or {}, r.attendance or {}, r.srBy or {}, r.signups or {} }) do
        for k in pairs(t) do
            if type(k) == "string" and not k:find(" ") then shorts[k] = true end
        end
    end
    for short in pairs(shorts) do
        local full = fulls[short:lower()]
        if full then
            -- SR: ponechať neprázdny zoznam (ak majú oba, novší je ten, ktorý prišiel z addonu = plné meno)
            move(r.sr, short, full, function(s, f) return (not f or #f == 0) and s and #s > 0 end)
            move(r.attendance, short, full)
            move(r.srBy, short, full)
            move(r.signups, short, full)
            if r.result then move(r.result, short, full) end
            for _, d in ipairs(r.drops or {}) do
                if d.winner == short then d.winner = full changed = true end
                if d.holder == short then d.holder = full changed = true end
            end
            for _, a in ipairs(r.awards or {}) do
                if a.name == short then a.name = full changed = true end
            end
            if r.awarded then
                for k, v in pairs(r.awarded) do
                    local n, id = k:match("^(.*):(%d+)$")
                    if n == short then r.awarded[k] = nil r.awarded[full .. ":" .. id] = v changed = true end
                end
            end
        end
    end
    return changed
end

function ns:MigrateNames()
    self:InvalidateHash()
    local st = self:S()
    local C = ns.Short
    local function rekey(t, merge)
        if type(t) ~= "table" then return end
        local moves = {}
        for k in pairs(t) do
            if type(k) == "string" then
                local c = C(k)
                if c and c ~= k then moves[k] = c end
            end
        end
        for old, new in pairs(moves) do
            if t[new] == nil then t[new] = t[old] elseif merge then merge(t[new], t[old]) end
            t[old] = nil
        end
    end
    local function mergePlayer(dst, src)
        dst.bonus = dst.bonus or {}
        for inst, items in pairs(src.bonus or {}) do
            dst.bonus[inst] = dst.bonus[inst] or {}
            for id, pts in pairs(items) do
                dst.bonus[inst][id] = math.max(dst.bonus[inst][id] or 0, pts)
            end
        end
        dst.miss = dst.miss or {}
        for inst, m in pairs(src.miss or {}) do
            dst.miss[inst] = math.min(dst.miss[inst] or m, m)
        end
    end
    rekey(st.players, mergePlayer)
    for _, r in pairs(st.raids) do
        rekey(r.sr)
        rekey(r.attendance)
        rekey(r.srBy)
        rekey(r.result)
        if r.awarded then
            local new = {}
            for k, v in pairs(r.awarded) do
                local name, id = k:match("^(.*):(%d+)$")
                if name then new[(C(name) or name) .. ":" .. id] = v else new[k] = v end
            end
            r.awarded = new
        end
        for _, a in ipairs(r.awards or {}) do a.name = C(a.name) or a.name end
        -- zdvojené pridelenia (rovnaký hráč + item do 2 minút) odstrániť
        if r.awards and #r.awards > 1 then
            local kept = {}
            for _, a in ipairs(r.awards) do
                local prev = kept[#kept]
                if not (prev and prev.name == a.name and prev.item == a.item and math.abs((a.t or 0) - (prev.t or 0)) < 120
                    and (not a.key or not prev.key or a.key == prev.key)) then
                    table.insert(kept, a)
                end
            end
            r.awards = kept
        end
        for _, d in ipairs(r.drops or {}) do
            d.winner = d.winner and (C(d.winner) or d.winner)
            d.holder = d.holder and (C(d.holder) or d.holder)
        end
        r.collector = r.collector and (C(r.collector) or r.collector)
        ns.MergeRaidNames(r)
    end
    for _, e in ipairs(st.log or {}) do e.name = e.name and (C(e.name) or e.name) end
    self:Fire("GSR_STATE_CHANGED")
end

function ns:RankIndex(name)
    name = ns.Short(name)
    local r = self.roster[name]
    if r then return r.rankIndex end
    if name == ns.PlayerName() and IsInGuild() then
        local _, _, ri = GetGuildInfo("player")
        return ri
    end
    return nil
end

function ns:IsOfficer(name)
    local ri = self:RankIndex(name or ns.PlayerName())
    return ri ~= nil and ri <= self:S().config.officerMaxRank
end

-- Raid leader (nastaví GM): jediný, kto mení dáta guildy (raidy, dochádzku, loot, body).
-- Ostatní officeri dáta iba vidia. Bez nastaveného leadera môžu meniť všetci officeri.
function ns:Leader()
    local l = self:S().leader
    return type(l) == "string" and l ~= "" and l or nil
end

-- Kto je zdrojom dát (posiela ich ostatným, potvrdzuje SR, mení raidy): raid leader, inak officeri
function ns:IsSource(name)
    name = name or ns.PlayerName()
    local l = self:Leader()
    if l then return ns.SameName(name, l) and self:IsOfficer(name) end
    return self:IsOfficer(name)
end

-- Vedie tento officer niektorý otvorený raid (zástup za raid leadera)?
function ns:ManagesOpenRaid(name)
    name = name or ns.PlayerName()
    if not self:IsOfficer(name) then return false end
    for _, r in pairs(self:S().raids) do
        if r.status ~= "closed" and r.manager and ns.SameName(r.manager, name) then return true end
    end
    return false
end

function ns:IsGM(name)
    return self:RankIndex(name or ns.PlayerName()) == 0
end

function ns:ClassColorName(name)
    local r = self.roster[name]
    local c = r and r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
    if c and c.colorStr then
        return "|c" .. c.colorStr .. name .. "|r"
    end
    return name
end

---------------------------------------------------------------------------
-- Raidy - pomocné dotazy
---------------------------------------------------------------------------
function ns:GetRaid(id)
    if id == "pug" then return ns.Pug and ns.Pug:RemoteRaid() end
    return id and self:S().raids[id] or nil
end

function ns:OpenRaids()
    local st, out = self:S(), {}
    for _, id in ipairs(st.raidOrder) do
        local r = st.raids[id]
        if r and r.status ~= "closed" then table.insert(out, r) end
    end
    return out
end

function ns:AllRaids()
    local st, out = self:S(), {}
    for i = #st.raidOrder, 1, -1 do
        local r = st.raids[st.raidOrder[i]]
        if r then table.insert(out, r) end
    end
    return out
end

function ns:RaidLabel(r)
    if not r then return "-" end
    local inst = ns.Loot:InstanceName(r.instance)
    local st = r.status == "open" and "|cff40ff40open|r"
        or r.status == "locked" and "|cffffd100locked|r"
        or "|cff888888closed|r"
    return string.format("%s %s (%s)", inst, date("%a %d.%m. %H:%M", r.date or r.created or 0), st)
end

---------------------------------------------------------------------------
-- Štart
---------------------------------------------------------------------------
ns:On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    GuildSRDB = GuildSRDB or {}
    GuildSRDB.guilds = GuildSRDB.guilds or {}
    GuildSRDB.chars = GuildSRDB.chars or {}
    GuildSRDB.ui = GuildSRDB.ui or {}
end)

ns:On("PLAYER_LOGIN", function()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
    ns:Fire("GSR_READY")
end)

local rosterPending = false
ns:On("GUILD_ROSTER_UPDATE", function()
    if rosterPending then return end
    rosterPending = true
    C_Timer.After(1, function()
        rosterPending = false
        ns:RefreshRoster()
    end)
end)

local groupPending = false
ns:On("GROUP_ROSTER_UPDATE", function()
    if groupPending then return end
    groupPending = true
    C_Timer.After(1, function()
        groupPending = false
        if ns:RebuildAliases() then ns:MigrateNames() end
        -- tlačidlá Ready check / Buffs závisia od skupiny a od toho, či som leader / asistent
        if ns.UI and ns.UI.frame and ns.UI.frame:IsShown() then ns.UI:Refresh() end
    end)
end)
ns:On("PARTY_LEADER_CHANGED", function()
    if ns.UI and ns.UI.frame and ns.UI.frame:IsShown() then ns.UI:Refresh() end
end)

ns:On("PLAYER_GUILD_UPDATE", function()
    ns:Fire("GSR_STATE_CHANGED")
end)

---------------------------------------------------------------------------
-- Slash príkazy
---------------------------------------------------------------------------
SLASH_GUILDSR1 = "/gsr"
SLASH_GUILDSR2 = "/guildsr"
SlashCmdList.GUILDSR = function(msg)
    msg = msg or ""
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" then
        ns.UI:Toggle()
    elseif cmd == "loot" or cmd == "lootmode" then
        ns.LootMaster:AskLootMode(nil, true)
    elseif cmd == "cd" or cmd == "cooldowns" then
        if ns.Cooldowns then ns.Cooldowns:Toggle() end
    elseif cmd == "font" then
        ns.ExtFontFile()
        ns:Chat("Font for č, ľ, ť, š, ž: " .. tostring(ns.ExtFontFile() or "none found"))
        for _, l in ipairs(ns.extFontReport or {}) do ns:Chat("  " .. l) end
    elseif cmd == "assign" or cmd == "assignments" then
        if ns.BuffAssign then ns.BuffAssign:Toggle() end
    elseif cmd == "help" or cmd == "howto" or cmd == "guide" then
        if ns.HowTo then ns.HowTo:Toggle() end
    elseif cmd == "roll" then
        local id = ns.ItemIDFromLink(rest)
        if not id then ns:Chat("Usage: /gsr roll [shift-click an item]") return end
        ns.Roll:Start(id, rest:match("|H.-|h.-|h") and rest or nil)
    elseif cmd == "testroll" then
        local id = ns.ItemIDFromLink(rest)
        if id then
            ns.Roll:Start(id, rest:match("|H.-|h.-|h") and rest or nil, nil, nil, true)
        else
            local items = ns.Loot:GetItems(ns.Loot:CurrentInstance() or ns.Loot:Instances()[1])
            local e = items[math.random(#items)]
            if e then ns.Roll:Start(e.id, nil, nil, nil, true) end
        end
    elseif cmd == "pug" then
        local s = ns.Pug:Active()
        if not s then ns:Chat("GuildSR: no PUG session.") return end
        ns:Chat(string.format("GuildSR PUG %s, %d SR, %s, multi=%s", s.instance, s.srCount, s.status, tostring(s.multiSR)))
        for name, items in pairs(s.sr) do
            local t = {}
            for _, id in ipairs(items) do t[#t + 1] = tostring(id) end
            ns:Chat("  [" .. name .. "] " .. table.concat(t, ",") .. " (" .. tostring(s.srFrom[name]) .. ")")
        end
        for _, n in ipairs(ns.Pug:GroupNames()) do ns:Chat("  group: [" .. n .. "] -> " .. tostring(ns.Pug:FindName(n))) end
    elseif cmd == "restore" or cmd == "backups" then
        local list = ns:Backups()
        local n = tonumber(rest)
        if cmd == "restore" and n then
            local ok, err = ns:RestoreBackup(n)
            if ok then
                ns:Print("Backup " .. n .. " restored on your side. To send it to the guild: Officer -> Send data.", "important")
            else
                ns:Print(err, "important")
            end
        elseif #list == 0 then
            ns:Chat("GuildSR: no backups yet. The data owner's addon makes them by itself; officers can request a copy in Officer -> Backups.")
        else
            ns:Chat("GuildSR backups (newest first) - /gsr restore <number>:")
            for i, b in ipairs(list) do
                ns:Chat(string.format("  %d. %s  rev %d  -  %s", i, date("%d.%m. %H:%M", b.t), b.rev or 0, b.reason or ""))
            end
        end
    elseif cmd == "sync" then
        ns.Comm:BroadcastFull(true)
    elseif cmd == "export" then
        ns.UI:ShowExport()
    elseif cmd == "minimap" then
        ns.Minimap:Toggle()
    elseif cmd == "notify" then
        GuildSRDB.ui.notifySR = (GuildSRDB.ui.notifySR == false)
        ns:Chat("SR notifications for officers: " .. (GuildSRDB.ui.notifySR and "ON" or "OFF"))
    elseif cmd == "announce" then
        if not ns:IsOfficer() then ns:Chat("Officers only.") return end
        ns.UI:EnsureSelectedRaid()
        ns.Whisper:Announce(ns:GetRaid(ns.UI.selectedRaid))
    elseif cmd == "autotrade" then
        GuildSRDB.ui.autoTrade = (GuildSRDB.ui.autoTrade == false)
        ns:Chat("Auto-fill trade window: " .. (GuildSRDB.ui.autoTrade and "ON" or "OFF"))
    elseif cmd == "autopass" then
        GuildSRDB.ui.autoPass = (GuildSRDB.ui.autoPass == false)
        ns:Chat("Auto-pass when a collector is set: " .. (GuildSRDB.ui.autoPass and "ON" or "OFF"))
    elseif cmd == "altclick" then
        GuildSRDB.ui.altClickRoll = (GuildSRDB.ui.altClickRoll == false)
        ns:Chat("Alt+click to roll: " .. (GuildSRDB.ui.altClickRoll and "ON" or "OFF"))
    elseif cmd == "whisper" then
        GuildSRDB.ui.whisperSR = (GuildSRDB.ui.whisperSR == false)
        ns:Chat("SR by whisper (!sr): " .. (GuildSRDB.ui.whisperSR and "ON" or "OFF"))
    elseif cmd == "hidewhispers" then
        GuildSRDB.ui.hideWhispers = not GuildSRDB.ui.hideWhispers
        ns:Chat("Hide !sr whispers and replies in chat: " .. (GuildSRDB.ui.hideWhispers and "ON" or "OFF"))
    elseif cmd == "chat" then
        GuildSRDB.ui.chatOutput = not GuildSRDB.ui.chatOutput
        ns:Chat("Addon messages in chat: " .. (GuildSRDB.ui.chatOutput and "ON" or "OFF (see the Log tab)"))
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        ns.UI:ToggleSettings()
    elseif cmd == "theme" then
        local key = rest ~= "" and rest:lower() or nil
        if key and ns.UI.THEMES[key] then
            ns.UI:SetTheme(key)
        else
            ns:Chat("Themes: royal, emerald, crimson, gold, violet, midnight  (e.g. /gsr theme royal), or Settings (bottom right)")
        end
    elseif cmd == "log" then
        ns.UI:Create()
        if not ns.UI.frame:IsShown() then ns.UI.frame:Show() end
        ns.UI:ToggleLogPanel(true)
    elseif cmd == "comm" then
        GuildSRDB.ui.debugComm = not GuildSRDB.ui.debugComm
        ns:Chat("Addon message debug: " .. (GuildSRDB.ui.debugComm and "ON - every received GuildSR message is printed" or "OFF"))
    elseif cmd == "requestsr" then
        ns.Comm:RequestSR()
    elseif cmd == "versions" then
        ns.Comm:PrintVersions()
    elseif cmd == "rc" or cmd == "readycheck" then
        ns.RaidCheck:Start()
    elseif cmd == "break" then
        ns.RaidCheck:AskBreak()
    elseif cmd == "panel" then
        ns.RaidCheck:ToggleBarCommand()
    elseif cmd == "buffs" then
        ns.RaidCheck:Toggle()
    elseif cmd == "fresh" then
        ns.Comm:RequestFresh()
    elseif cmd == "debug" then
        local st = ns:S()
        ns:Chat(string.format("guild=%s rev=%d officer=%s raids=%d", ns:GuildKey(), st.orev or 0, tostring(ns:IsOfficer()), #st.raidOrder))
        local n = 0 for _ in pairs(ns.roster or {}) do n = n + 1 end
        local l = ns:Leader()
        ns:Chat(string.format("data owner=%s (officer for me: %s) epoch=%s roster=%d officer rank<=%s",
            tostring(l or "none"), l and tostring(ns:IsOfficer(l)) or "-", tostring(st.epoch or 0), n, tostring(st.config.officerMaxRank)))
    else
        ns:Chat("Commands: /gsr (window), /gsr roll [item], /gsr sync, /gsr export, /gsr announce, /gsr autotrade, /gsr autopass, /gsr altclick, /gsr minimap, /gsr notify, /gsr whisper, /gsr hidewhispers, /gsr requestsr, /gsr fresh, /gsr rc (ready check), /gsr versions, /gsr comm, /gsr chat, /gsr log, /gsr theme, /gsr settings, /gsr debug")
    end
end

-- Denná záloha u data ownera (zálohy robí iba on)
ns:On("GSR_READY", function()
    C_Timer.After(60, function()
        if not ns:CanKeepBackups() then return end
        local newest = 0
        for _, b in ipairs(ns:Backups()) do if not b.keep then newest = math.max(newest, tonumber(b.t) or 0) end end
        if ns.Now() - newest > 20 * 3600 then ns:Backup("daily") end
    end)
end)
