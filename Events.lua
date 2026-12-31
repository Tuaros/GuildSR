-- GuildSR - guild eventy (v0.8): dáta, oprávnenia, operácie, spájanie dát, sezóna event bodov.
-- Eventy sú oddelené od SR: nikdy nemenia SR body, raidy ani loot.
--
-- st.events[id] = {
--   id, kind, title, host, date (epoch), status = "planned" | "live" | "done" | "cancelled",
--   prize (text), pts = { join, win, second }, note,
--   joined = { [meno] = { t, out } },            -- prihlásení (out = odhlásil sa)
--   results = { [meno] = { pts, place } },       -- výsledok po skončení (host)
--   owed = { [meno] = { g, paid } },             -- zlato, ktoré host dlží výhercom
--   data = { ... },                              -- podľa druhu eventu (tombola, death roll, ...)
--   mt,                                          -- čas poslednej zmeny (novší vyhrá pri spájaní)
-- }
-- st.eventDel[id] = čas zmazania; st.evHosts[meno] = { t, del }; st.season = { name, from, to, t }
local ADDON, ns = ...

local E = {}
ns.Events = E

E.KINDS = {
    { key = "raffle",     label = "Raffle" },
    { key = "duel",       label = "Duel cup" },
    { key = "hideseek",   label = "Hide & seek" },
    { key = "deathroll",  label = "Death roll" },
    { key = "quiz",       label = "Quiz" },
    { key = "race",       label = "Leveling race" },
    { key = "fishing",    label = "Fishing derby" },
    { key = "checkpoint", label = "Checkpoint race" },
    { key = "treasure",   label = "Treasure hunt" },
    { key = "custom",     label = "Custom" },
}
local KIND = {}
for _, k in ipairs(E.KINDS) do KIND[k.key] = k end
function E.KindLabel(k) return KIND[k] and KIND[k].label or tostring(k) end

local STATUS = { planned = true, live = true, done = true, cancelled = true }
local MAX_EVENTS = 80

local function Short(n) return ns.Short(n) end

---------------------------------------------------------------------------
-- Stav
---------------------------------------------------------------------------
function E:State()
    local st = ns:S()
    st.events = type(st.events) == "table" and st.events or {}
    st.eventDel = type(st.eventDel) == "table" and st.eventDel or {}
    st.evHosts = type(st.evHosts) == "table" and st.evHosts or {}
    return st
end

function E:Get(id)
    return type(id) == "string" and self:State().events[id] or nil
end

-- eventy zoradené: živé, plánované (podľa času), skončené (najnovšie prvé)
function E:List()
    local live, up, past = {}, {}, {}
    for _, e in pairs(self:State().events) do
        if type(e) == "table" then
            if e.status == "live" then live[#live + 1] = e
            elseif e.status == "planned" then up[#up + 1] = e
            else past[#past + 1] = e end
        end
    end
    local function asc(a, b) return (tonumber(a.date) or 0) < (tonumber(b.date) or 0) end
    local function desc(a, b) return (tonumber(a.date) or 0) > (tonumber(b.date) or 0) end
    table.sort(live, asc) table.sort(up, asc) table.sort(past, desc)
    return live, up, past
end

---------------------------------------------------------------------------
-- Oprávnenia: officeri a Event hosts (zoznam mien, ktorý spravujú officeri)
---------------------------------------------------------------------------
function E:IsHost(name)
    name = Short(name or ns.PlayerName())
    if not name then return false end
    for n, h in pairs(self:State().evHosts) do
        if type(h) == "table" and not h.del and ns.SameName(n, name) then return true end
    end
    return false
end

function E:Hosts()
    local out = {}
    for n, h in pairs(self:State().evHosts) do
        if type(h) == "table" and not h.del then out[#out + 1] = n end
    end
    table.sort(out)
    return out
end

-- smie vytvárať eventy
function E:CanCreate(name)
    name = name or ns.PlayerName()
    return ns:IsOfficer(name) or self:IsHost(name)
end

-- smie meniť tento event: jeho host alebo officer
-- event mení iba jeho host (officeri nie - aby si cudzie eventy navzájom neprepisovali)
function E:CanEdit(e, name)
    name = name or ns.PlayerName()
    if type(e) ~= "table" then return false end
    return (e.host and ns.SameName(e.host, name)) and true or false
end

-- zmazať event smie host, data owner alebo GM
function E:CanDelete(e, name)
    name = name or ns.PlayerName()
    if type(e) ~= "table" then return false end
    if E:CanEdit(e, name) or ns:IsGM(name) then return true end
    local l = ns:Leader()
    return (l and ns.SameName(l, name) and ns:IsOfficer(name)) and true or false
end

---------------------------------------------------------------------------
-- Kontrola dát z operácií: len text, čísla, áno/nie a malé tabuľky (žiadne funkcie, žiadne obrie dáta)
---------------------------------------------------------------------------
local function Clean(v, depth, budget)
    local t = type(v)
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return nil end
        return v
    elseif t == "boolean" then return v
    elseif t == "string" then
        if #v > 300 then v = v:sub(1, 300) end
        return (v:gsub("[%c]", " "))
    elseif t == "table" then
        if depth > 5 then return nil end
        local out = {}
        for k, x in pairs(v) do
            budget.n = budget.n + 1
            if budget.n > 1500 then return out end
            local kt = type(k)
            if (kt == "string" and #k <= 60) or (kt == "number" and k == math.floor(k) and k >= -100000 and k <= 100000) then
                local cx = Clean(x, depth + 1, budget)
                if cx ~= nil then out[kt == "string" and (k:gsub("[%c|]", "")) or k] = cx end
            end
        end
        return out
    end
    return nil
end
E.Clean = function(v) return Clean(v, 1, { n = 0 }) end

local function Num(v, lo, hi, def)
    v = tonumber(v)
    if not v then return def end
    if v < lo then v = lo elseif v > hi then v = hi end
    return math.floor(v)
end

local function Text(v, max)
    if type(v) ~= "string" then return nil end
    v = v:gsub("[%c|]", " ")
    if #v > max then v = v:sub(1, max) end
    return v
end

local function Touch(e) e.mt = math.max(tonumber(e.mt) or 0, ns.OpNow()) end

---------------------------------------------------------------------------
-- Operácie (ns.Ops.ev*). Oprávnenia kontroluje každá operácia sama (hostia nemusia byť officeri).
---------------------------------------------------------------------------
local Ops = ns.Ops

-- nový event
function Ops.evcreate(st, op, sender)
    E:State()
    if not E:CanCreate(sender) then return false, "only officers and event hosts can create events" end
    local id = op.id
    if type(id) ~= "string" or #id > 40 or not id:match("^[%w%-]+$") then return false, "bad event id" end
    if st.events[id] then return false, "event exists" end
    if st.eventDel[id] then return false, "event was deleted" end
    if not KIND[op.kind] then return false, "unknown event type" end
    local title = Text(op.title, 60)
    if not title or title:match("^%s*$") then return false, "the event needs a title" end
    local e = {
        id = id, kind = op.kind, title = title, host = Short(sender),
        date = Num(op.date, 0, 4102444800, ns.OpNow()), status = "planned",
        prize = Text(op.prize, 120), note = Text(op.note, 300),
        pts = { join = Num(op.pts and op.pts.join, 0, 1000, 10), win = Num(op.pts and op.pts.win, 0, 1000, 50),
            second = Num(op.pts and op.pts.second, 0, 1000, 25) },
        joined = {}, results = {}, owed = {},
        data = E.Clean(op.data) or {},
        createdAt = ns.OpNow(),
    }
    Touch(e)
    st.events[id] = e
    E:Prune(st)
    return true
end

-- zmena eventu (host alebo officer): názov, čas, stav, výhra, body, poznámka, dáta podľa druhu
function Ops.evset(st, op, sender)
    local e = E:Get(op.id)
    if not e then return false, "event does not exist" end
    if op.re and ns.opTime and ns.opTime < (tonumber(e.mt) or 0) then return false, "stale" end
    if op.status ~= nil and not STATUS[op.status] then return false, "bad status" end
    local isHost = E:CanEdit(e, sender)
    local opT = ns.opTime or ns.OpNow()
    -- data owner / GM zrušil alebo odovzdal event v čase opT, ale ku mne skôr prišlo ukončenie / zrušenie
    -- od hosta urobené až po opT (skrížené správy; u data ownera bolo odmietnuté): beriem ho späť
    local crossing = not isHost and E:CanDelete(e, sender)
        and ((e.status == "done" and (tonumber(e.endedAt) or 0) > opT and (tonumber(e.endedAt) or 0) - opT < 600)
          or (e.status == "cancelled" and (tonumber(e.cancelT) or 0) > opT and (tonumber(e.cancelT) or 0) - opT < 600))
    -- zrušený event je uzavretý (nikto ho nevráti späť)
    if e.status == "cancelled" and not crossing then return false, "the event was cancelled" end
    if not isHost then
        -- data owner / GM: iba zrušiť event alebo ho odovzdať inému hostovi (napr. host odišiel)
        if not E:CanDelete(e, sender) then return false, "only the host can change this event" end
        if e.status ~= "planned" and e.status ~= "live" and not crossing then return false, "the event is already over" end
        if op.newHost ~= nil and ns.SameName(Short(op.newHost) or "", Short(sender) or "") then
            return false, "give the event to someone else (the data owner or GM can't take it over)"
        end
        for k in pairs(op) do
            if k ~= "op" and k ~= "id" and k ~= "uid" and k ~= "re" and k ~= "status" and k ~= "newHost" then
                return false, "the data owner or GM can only cancel the event or give it to another host"
            end
        end
        if op.status ~= nil and op.status ~= "cancelled" then
            return false, "the data owner or GM can only cancel the event or give it to another host"
        end
        if op.status == nil and op.newHost == nil then return false, "nothing to change" end
    end
    local newHost
    if op.newHost ~= nil then
        newHost = Short(op.newHost)
        if not newHost or not ns.roster[newHost] then return false, "the new host must be in the guild" end
        if not E:CanCreate(newHost) then return false, "the new host must be an officer or an Event host" end
    end
    local title
    if op.title ~= nil then
        title = Text(op.title, 60)
        if not title or title:match("^%s*$") then return false, "the event needs a title" end
    end
    if op.data ~= nil and type(op.data) ~= "table" then return false, "bad event data" end
    -- všetko overené - až teraz meniť
    if crossing then
        e.status = (e.startedAt and (tonumber(e.startedAt) or 0) <= opT) and "live" or "planned"
        e.endedAt, e.cancelT = nil, nil
    end
    if title then e.title = title end
    if op.date ~= nil then e.date = Num(op.date, 0, 4102444800, e.date) end
    if op.status ~= nil then
        e.status = op.status
        if op.status == "live" and not e.startedAt then e.startedAt = ns.OpNow() end
        if op.status == "done" then e.endedAt = ns.OpNow() end
        if op.status == "cancelled" then e.cancelT = ns.OpNow() end
    end
    if op.prize ~= nil then e.prize = Text(op.prize, 120) end
    if op.note ~= nil then e.note = Text(op.note, 300) end
    if type(op.pts) == "table" then
        e.pts = { join = Num(op.pts.join, 0, 1000, 0), win = Num(op.pts.win, 0, 1000, 0), second = Num(op.pts.second, 0, 1000, 0) }
    end
    if op.data ~= nil then e.data = E.Clean(op.data) or {} end
    if newHost then e.host = newHost end
    if not isHost then
        -- zásah data ownera / GM: jeho verzia eventu má prednosť (hostT) a čas zmeny = čas zásahu,
        -- aby skrížená neskoršia zmena starého hosta pri ďalšom spojení dát prehrala s verziou data ownera
        e.hostT = opT
        e.mt = opT
    else
        Touch(e)
    end
    return true
end

function Ops.evdel(st, op, sender)
    local e = E:Get(op.id)
    if not e then return false, "event does not exist" end
    if not E:CanDelete(e, sender) then return false, "only the host, the data owner or the GM can delete this event" end
    st.events[op.id] = nil
    st.eventDel[op.id] = math.max(ns.OpNow(), tonumber(e.mt) or 0)
    return true
end

-- prihlásiť / odhlásiť seba (ktokoľvek v guilde); host môže prihlásiť aj iného hráča (op.name)
function Ops.evjoin(st, op, sender)
    local e = E:Get(op.id)
    if not e then return false, "event does not exist" end
    if e.status == "done" or e.status == "cancelled" then return false, "the event is over" end
    local who = Short(sender)
    if op.name ~= nil then
        local n = Short(op.name)
        if not n then return false, "bad name" end
        if not ns.SameName(n, who) and not E:CanEdit(e, sender) then return false, "you can only sign up yourself" end
        who = n
    end
    if not who then return false, "bad name" end
    e.joined = type(e.joined) == "table" and e.joined or {}
    -- poslané znova: novšie prihlásenie / odhlásenie už mám
    if op.re and ns.opTime and type(e.joined[who]) == "table" and (tonumber(e.joined[who].t) or 0) > ns.opTime then
        return false, "stale"
    end
    local n = 0
    for _, j in pairs(e.joined) do if type(j) == "table" and not j.out then n = n + 1 end end
    if not op.out and n >= 200 and not (e.joined[who] and not e.joined[who].out) then return false, "the event is full" end
    e.joined[who] = { t = ns.OpNow(), out = op.out and true or nil }
    -- prihlásenie nemení mt eventu (spája sa po hráčoch, ako signupy raidov)
    return true
end

-- Postup hráča počas eventu (odpoveď v kvíze, ulovené ryby, checkpoint, nájdená stopa...).
-- e.me[meno] = { t, ... } - každý hráč mení iba svoje (host aj za iných). Čo je povolené, rozhodne
-- modul druhu eventu: E.MeCheck[kind](e, name, op, sender) -> tabuľka hodnôt alebo nil, chyba
E.MeCheck = {}
function Ops.evme(st, op, sender)
    local e = E:Get(op.id)
    if not e then return false, "event does not exist" end
    if e.status ~= "live" then return false, "the event is not running" end
    local who = Short(sender)
    if op.name ~= nil then
        local n = Short(op.name)
        if not n then return false, "bad name" end
        if not ns.SameName(n, who) and not E:CanEdit(e, sender) then return false, "you can only report for yourself" end
        who = n
    end
    local check = E.MeCheck[e.kind]
    if not check then return false, "this event takes no reports" end
    e.me = type(e.me) == "table" and e.me or {}
    local cur = type(e.me[who]) == "table" and e.me[who] or {}
    if op.re and ns.opTime and (tonumber(cur.t) or 0) > ns.opTime then return false, "stale" end
    local new, err = check(e, who, op, sender, cur)
    if not new then return false, err or "not accepted" end
    new = E.Clean(new) or {}
    new.t = ns.OpNow()
    e.me[who] = new
    return true
end

-- výsledok: body pre hráčov, poradie, zlato na vyplatenie (host)
function Ops.evresult(st, op, sender)
    local e = E:Get(op.id)
    if not e then return false, "event does not exist" end
    if op.re and ns.opTime and ns.opTime < (tonumber(e.mt) or 0) then return false, "stale" end
    if not E:CanEdit(e, sender) then return false, "only the host can set results" end
    if e.status == "cancelled" then return false, "the event was cancelled" end
    if type(op.results) ~= "table" then return false, "bad results" end
    local res, n = {}, 0
    for name, r in pairs(op.results) do
        local key = Short(name)
        if not key or type(r) ~= "table" then return false, "bad results" end
        n = n + 1
        if n > 200 then return false, "too many players" end
        res[key] = { pts = Num(r.pts, -1000, 1000, 0), place = r.place and Num(r.place, 1, 200, nil) or nil }
    end
    local owed = {}
    for name, o in pairs(type(op.owed) == "table" and op.owed or {}) do
        local key = Short(name)
        if key and type(o) == "table" and tonumber(o.g) then
            owed[key] = { g = Num(o.g, 0, 1000000, 0), paid = o.paid and true or nil }
        end
    end
    e.results, e.owed = res, owed
    if op.finish then e.status = "done" e.endedAt = ns.OpNow() end
    Touch(e)
    return true
end

-- vyplatené / nevyplatené zlato
function Ops.evpaid(st, op, sender)
    local e = E:Get(op.id)
    if not e then return false, "event does not exist" end
    if op.re and ns.opTime and ns.opTime < (tonumber(e.mt) or 0) then return false, "stale" end
    if not E:CanEdit(e, sender) then return false, "only the host can tick this" end
    local key = Short(op.name)
    if not key or type(e.owed) ~= "table" or not e.owed[key] then return false, "nothing owed to this player" end
    e.owed[key].paid = op.paid and true or nil
    Touch(e)
    return true
end

-- Event hosts: zoznam mien (spravujú officeri)
function Ops.evhost(st, op, sender)
    E:State()
    if not ns:IsOfficer(sender) then return false, "only officers can change the event hosts" end
    local key = Short(op.name)
    if not key or #key > 40 or key:find("[|%c]") then return false, "bad name" end
    st.evHosts[key] = { t = ns.OpNow(), del = op.del and true or nil }
    return true
end

-- sezóna event bodov (officeri)
function Ops.evseason(st, op, sender)
    if not ns:IsOfficer(sender) then return false, "only officers can set the season" end
    local name = Text(op.name, 40)
    if not name or name:match("^%s*$") then return false, "the season needs a name" end
    local from, to = Num(op.from, 0, 4102444800, nil), Num(op.to, 0, 4102444800, nil)
    if not from or not to or to <= from then return false, "bad season dates" end
    st.season = { name = name, from = from, to = to, t = ns.OpNow() }
    return true
end

---------------------------------------------------------------------------
-- Údržba: najviac MAX_EVENTS eventov (najstaršie skončené idú preč)
---------------------------------------------------------------------------
function E:Prune(st)
    local list = {}
    for id, e in pairs(st.events) do list[#list + 1] = { id = id, e = e } end
    if #list <= MAX_EVENTS then return end
    table.sort(list, function(a, b)
        local da = (a.e.status == "done" or a.e.status == "cancelled") and 0 or 1
        local db = (b.e.status == "done" or b.e.status == "cancelled") and 0 or 1
        if da ~= db then return da < db end
        return (tonumber(a.e.date) or 0) < (tonumber(b.e.date) or 0)
    end)
    for i = 1, #list - MAX_EVENTS do
        local x = list[i]
        local se = type(st.season) == "table" and st.season or nil
        local inSeason = se and (tonumber(x.e.date) or 0) >= (tonumber(se.from) or 0) and (tonumber(x.e.date) or 0) <= (tonumber(se.to) or 0) + 86400
        if (x.e.status == "done" or x.e.status == "cancelled") and not inSeason then
            st.events[x.id] = nil
            st.eventDel[x.id] = math.max(ns.OpNow(), tonumber(x.e.mt) or 0)
        end
    end
end

---------------------------------------------------------------------------
-- Spájanie dát (z MergeStates): eventy podľa mt, prihlásení po hráčoch, hostia po menách, sezóna novšia
---------------------------------------------------------------------------
local function MergeJoined(a, b)
    local out = {}
    for _, src in ipairs({ type(a) == "table" and a or {}, type(b) == "table" and b or {} }) do
        for n, j in pairs(src) do
            if type(j) == "table" and (not out[n] or (tonumber(j.t) or 0) > (tonumber(out[n].t) or 0)) then out[n] = j end
        end
    end
    return out
end

function E.MergeStates(out, mine, new)
    local del = {}
    for _, src in ipairs({ type(mine.eventDel) == "table" and mine.eventDel or {}, type(new.eventDel) == "table" and new.eventDel or {} }) do
        for id, t in pairs(src) do if tonumber(t) then del[id] = math.max(del[id] or 0, tonumber(t)) end end
    end
    local events = {}
    local me = type(mine.events) == "table" and mine.events or {}
    local ne = type(new.events) == "table" and new.events or {}
    for id, e in pairs(ne) do if type(e) == "table" then events[id] = e end end
    for id, e in pairs(me) do
        if type(e) == "table" then
            local o = events[id]
            if not o then events[id] = e
            else
                -- najprv novší zásah data ownera / GM (hostT), potom novšia zmena
                local eh, oh = tonumber(e.hostT) or 0, tonumber(o.hostT) or 0
                local base
                if eh ~= oh then base = eh > oh and e or o
                else base = ((tonumber(e.mt) or 0) > (tonumber(o.mt) or 0)) and e or o end
                local joined = MergeJoined(o.joined, e.joined)
                base.joined = joined
                base.me = MergeJoined(o.me, e.me)
                events[id] = base
            end
        end
    end
    for id, t in pairs(del) do
        local e = events[id]
        if e and (tonumber(e.mt) or 0) <= t then events[id] = nil end
    end
    out.events, out.eventDel = events, del
    local hosts = {}
    for _, src in ipairs({ type(new.evHosts) == "table" and new.evHosts or {}, type(mine.evHosts) == "table" and mine.evHosts or {} }) do
        for n, h in pairs(src) do
            if type(h) == "table" and (not hosts[n] or (tonumber(h.t) or 0) > (tonumber(hosts[n].t) or 0)) then hosts[n] = h end
        end
    end
    out.evHosts = hosts
    local ms, nsn = type(mine.season) == "table" and mine.season or nil, type(new.season) == "table" and new.season or nil
    if ms and (not nsn or (tonumber(ms.t) or 0) > (tonumber(nsn.t) or 0)) then out.season = ms else out.season = nsn end
end

---------------------------------------------------------------------------
-- Sezóna: body hráčov zo skončených eventov v čase sezóny
---------------------------------------------------------------------------
function E:Season()
    local st = self:State()
    return type(st.season) == "table" and st.season or nil
end

function E:SeasonLadder()
    local s = self:Season()
    local rows = {}
    for _, e in pairs(self:State().events) do
        local d = tonumber(e.date) or 0
        if type(e) == "table" and e.status == "done" and (not s or (d >= s.from and d < s.to)) then
            for n, r in pairs(type(e.results) == "table" and e.results or {}) do
                local row = rows[n] or { name = n, pts = 0, events = 0, wins = 0 }
                row.pts = row.pts + (tonumber(r.pts) or 0)
                row.events = row.events + 1
                if r.place == 1 then row.wins = row.wins + 1 end
                rows[n] = row
            end
        end
    end
    local list = {}
    for _, r in pairs(rows) do list[#list + 1] = r end
    table.sort(list, function(a, b)
        if a.pts ~= b.pts then return a.pts > b.pts end
        return a.name < b.name
    end)
    return list
end

-- zlato, ktoré ešte treba vyplatiť (zo všetkých eventov)
function E:Owed()
    local list = {}
    for _, e in pairs(self:State().events) do
        for n, o in pairs(type(e) == "table" and type(e.owed) == "table" and e.owed or {}) do
            list[#list + 1] = { event = e, name = n, g = o.g, paid = o.paid }
        end
    end
    table.sort(list, function(a, b)
        if (a.paid and 1 or 0) ~= (b.paid and 1 or 0) then return not a.paid end
        return (tonumber(a.event.date) or 0) > (tonumber(b.event.date) or 0)
    end)
    return list
end

-- prihlásení (bez odhlásených), zoradení
function E:Joined(e)
    local out = {}
    for n, j in pairs(type(e) == "table" and type(e.joined) == "table" and e.joined or {}) do
        if type(j) == "table" and not j.out then out[#out + 1] = n end
    end
    table.sort(out)
    return out
end

function E:IsJoined(e, name)
    name = Short(name or ns.PlayerName())
    local j = type(e) == "table" and type(e.joined) == "table" and e.joined[name]
    return type(j) == "table" and not j.out or false
end

function E:NewId()
    local me = (ns.PlayerName() or "x"):gsub("[^%w]", "")
    return "E" .. tostring(ns.Now()) .. "-" .. me:sub(1, 6) .. tostring(math.random(100, 999))
end

---------------------------------------------------------------------------
-- Flask a world buffy z ready checku (pre tikety do tomboly): uloží ich ten, kto vedie raid
-- raid.rcb[meno] = { f = 1 (mal flask), w = počet world buffov (najviac 9) }
---------------------------------------------------------------------------
function Ops.rcbuffs(st, op)
    local r = st.raids[op.id]
    if not r or r.status == "closed" then return false, "raid does not exist or is closed" end
    if type(op.b) ~= "table" then return false, "bad data" end
    r.rcb = type(r.rcb) == "table" and r.rcb or {}
    local n = 0
    for name, v in pairs(op.b) do
        local key = Short(name)
        if key and type(v) == "table" then
            n = n + 1
            if n > 60 then break end
            local cur = type(r.rcb[key]) == "table" and r.rcb[key] or {}
            cur.f = (cur.f == 1 or v.f == 1) and 1 or nil
            cur.w = math.max(tonumber(cur.w) or 0, Num(v.w, 0, 9, 0))
            if cur.w == 0 then cur.w = nil end
            r.rcb[key] = (cur.f or cur.w) and cur or nil
        end
    end
    return true
end

-- raid, ktorý práve beží (otvorený, začal pred chvíľou alebo začne o chvíľu) a ktorý vediem
function E:CurrentGuildRaid()
    local best, bestD
    for _, r in ipairs(ns:OpenRaids()) do
        local d = (ns.RaidDate and ns.RaidDate(r)) or r.date or 0
        local diff = ns.Now() - d
        if diff > -2 * 3600 and diff < 6 * 3600 and ns:CanManage(r) then
            if not best or math.abs(diff) < bestD then best, bestD = r, math.abs(diff) end
        end
    end
    return best
end

---------------------------------------------------------------------------
-- Pripomienky v guild chate (posiela ich addon hosta): 1 hodinu pred začiatkom a pri začiatku
---------------------------------------------------------------------------
local function Remind()
    local cdb = ns:CharDB()
    cdb.evReminded = type(cdb.evReminded) == "table" and cdb.evReminded or {}
    local now = ns.Now()
    local me = ns.PlayerName()
    for id, e in pairs(E:State().events) do
        if type(e) == "table" and e.status == "planned" and e.host and ns.SameName(e.host, me) then
            local d = tonumber(e.date) or 0
            local sent = cdb.evReminded[id] or 0
            local msg
            if now >= d - 3600 and now < d - 3000 and sent < 1 then
                msg, cdb.evReminded[id] = string.format("[GSR] %s \"%s\" starts in 1 hour. Sign up in GuildSR > Events.", E.KindLabel(e.kind), e.title), 1
            elseif now >= d and now < d + 600 and sent < 2 then
                msg, cdb.evReminded[id] = string.format("[GSR] %s \"%s\" starts now - host %s.", E.KindLabel(e.kind), e.title, e.host), 2
            end
            if msg and E.Chat then E.Chat(msg, "GUILD") end
        end
    end
    -- staré záznamy preč
    for id in pairs(cdb.evReminded) do if not E:State().events[id] then cdb.evReminded[id] = nil end end
end

ns:On("GSR_READY", function()
    if C_Timer.NewTicker then C_Timer.NewTicker(30, function() pcall(Remind) end) end
end)

---------------------------------------------------------------------------
-- Trade s hostom: zlato za tikety do tomboly / vklad do death rollu (zapisuje addon hosta)
---------------------------------------------------------------------------
local trade = {}
ns:On("TRADE_SHOW", function()
    local n = UnitName("NPC")
    trade.name = (n and not ns.IsSecret(n)) and Short(n) or nil
    trade.money = 0
end)
local function TradeMoney()
    local m = GetTargetTradeMoney and GetTargetTradeMoney()
    if type(m) == "number" and not (ns.IsSecret and ns.IsSecret(m)) then trade.money = m end
end
ns:On("TRADE_MONEY_CHANGED", TradeMoney)
ns:On("TRADE_ACCEPT_UPDATE", TradeMoney)
ns:On("UI_INFO_MESSAGE", function(_, msg)
    if msg ~= ERR_TRADE_COMPLETE or not trade.name then return end
    local who, gold = trade.name, math.floor((trade.money or 0) / 10000)
    trade.name, trade.money = nil, 0
    if gold <= 0 then return end
    -- najbližší môj otvorený event, ktorý berie zlato (tombola s cenou tiketu, death roll so vstupom)
    local best
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and (e.status == "planned" or e.status == "live") and e.host and ns.SameName(e.host, ns.PlayerName())
            and E.TakesGold and E.TakesGold(e) then
            if not best or (tonumber(e.date) or 0) < (tonumber(best.date) or 0) then best = e end
        end
    end
    if best and E.AddGold then
        local id = best.id
        local function add() local ev = E:Get(id) if ev then E.AddGold(ev, who, gold) end end
        if ns.UI and ns.UI.W and ns.UI.W.Confirm then
            ns.UI.W.Confirm(who .. " traded you " .. gold .. " g. Count it for the event \"" .. tostring(best.title) .. "\"?", add)
        else add() end
    end
end)
ns:On("TRADE_CLOSED", function()
    C_Timer.After(1, function() if not (TradeFrame and TradeFrame:IsShown()) then trade.name = nil end end)
end)

-- Ktoré eventy berú zlato a ako ho zapísať (doplnia moduly tomboly a death rollu)
E.GoldTakers = {}
function E.TakesGold(e) local t = E.GoldTakers[e.kind] return t and t.takes(e) end
function E.AddGold(e, who, gold) local t = E.GoldTakers[e.kind] if t then t.add(e, who, gold) end end

---------------------------------------------------------------------------
-- Poloha vo svete (checkpointy, lov pokladov, schovávačka): iba vonku, v dungeonoch ju hra nedá
---------------------------------------------------------------------------
function E.MyPos()
    if not UnitPosition then return nil end
    local ok, y, x, _, inst = pcall(UnitPosition, "player")
    if not ok or type(x) ~= "number" or type(y) ~= "number" then return nil end
    if ns.IsSecret and (ns.IsSecret(x) or ns.IsSecret(y)) then return nil end
    return x, y, inst
end

function E.Dist(x1, y1, i1, x2, y2, i2)
    if not x1 or not x2 or (i1 and i2 and i1 ~= i2) then return nil end
    local dx, dy = x1 - x2, y1 - y2
    return math.sqrt(dx * dx + dy * dy)
end

function E.ZoneName()
    local z = GetRealZoneText and GetRealZoneText()
    if type(z) ~= "string" or (ns.IsSecret and ns.IsSecret(z)) then return nil end
    return z
end

-- Štart s odpočtom (checkpointy, rybárske preteky...): host nastaví čas štartu, všetci ho vidia
function E.StartIn(e, sec)
    local d = ns.DeepCopy(type(e.data) == "table" and e.data or {})
    d.startAt = ns.Now() + (sec or 0)
    ns:DoOp({ op = "evset", id = e.id, data = d, status = "live" })
end

---------------------------------------------------------------------------
-- Moje zmeny eventov (hráč, ktorý nie je officer): keď ich zadám bez officera online,
-- pošlem ich znova, keď sa officer prihlási (officer prijíma celé dáta iba od officerov)
---------------------------------------------------------------------------
local OUT_OPS = { evcreate = true, evset = true, evdel = true, evjoin = true, evme = true, evresult = true, evpaid = true }
local OUT_MAX, OUT_AGE = 60, 3 * 86400
function E:Outbox(op)
    if type(op) ~= "table" or not OUT_OPS[op.op] or not op.uid or op.re then return end
    if ns:IsSource() then return end
    local cdb = ns:CharDB()
    cdb.evOut = type(cdb.evOut) == "table" and cdb.evOut or {}
    table.insert(cdb.evOut, { t = ns.Now(), op = ns.DeepCopy(op) })
    while #cdb.evOut > OUT_MAX do table.remove(cdb.evOut, 1) end
end
-- seen = zmeny, ktoré data owner už má (z jeho dát): tie sa už neposielajú a z odloženia sa vymažú
function E:ResendMine(seen)
    local cdb = ns:CharDB()
    if type(cdb.evOut) ~= "table" then return end
    seen = type(seen) == "table" and seen or {}
    local keep = {}
    for _, x in ipairs(cdb.evOut) do
        local ok = type(x) == "table" and type(x.op) == "table" and (tonumber(x.t) or 0) > ns.Now() - OUT_AGE
            and not seen[x.op.uid]
        if ok and x.op.op ~= "evcreate" then
            -- event zmazaný / skončený, alebo už nie som jeho host: zmena by sa aj tak odmietla
            local e = E:Get(x.op.id)
            local kind = x.op.op
            if not e then ok = (kind == "evdel")
            elseif (kind == "evset" or kind == "evresult" or kind == "evpaid") and not E:CanEdit(e) then ok = false
            elseif (kind == "evjoin" or kind == "evme") and (e.status == "done" or e.status == "cancelled") then ok = false end
        end
        if ok then
            keep[#keep + 1] = x
            local op = ns.DeepCopy(x.op)
            op.re = 1
            ns.Comm:Send("OP", op)
        end
    end
    cdb.evOut = keep
end

-- leveling race: guild roster sa sám neobnovuje - hosť si ho občas vypýta
local rosterT = 0
local rosterFrame = CreateFrame("Frame")
rosterFrame:SetScript("OnUpdate", function(_, el)
    rosterT = rosterT + el
    if rosterT < 120 then return end
    rosterT = 0
    if not (IsInGuild and IsInGuild()) then return end
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events or {}) do
        if type(e) == "table" and e.kind == "race" and e.status == "live" and e.host and ns.SameName(e.host, me) then
            if GuildRoster then GuildRoster() end
            return
        end
    end
end)

---------------------------------------------------------------------------
-- Rozpis eventov pre hráča bez dát (keď data owner nie je online, pošlú mu ho ostatní hráči):
-- iba naplánované a bežiace eventy, bez prihlásených, výsledkov a vyplateného zlata
---------------------------------------------------------------------------
function E.ScheduleList(st)
    local out = {}
    for id, e in pairs(type(st.events) == "table" and st.events or {}) do
        if type(e) == "table" and (e.status == "planned" or e.status == "live") and type(id) == "string" then
            local x = { id = id, kind = e.kind, title = e.title, host = e.host, date = e.date, status = e.status,
                prize = e.prize, note = e.note }
            if type(e.pts) == "table" then x.pts = { join = e.pts.join, win = e.pts.win, second = e.pts.second } end
            -- nastavenie druhu (otázky, stopy...) iba ak je malé (správa ostane krátka)
            if type(e.data) == "table" and #ns.Canon(e.data) <= 300 then x.data = e.data end
            out[#out + 1] = x
        end
    end
    -- najviac 20 najbližších (správa musí ostať malá)
    table.sort(out, function(a, b)
        local da, db = tonumber(a.date) or 0, tonumber(b.date) or 0
        if da ~= db then return da < db end
        return a.id < b.id
    end)
    while #out > 20 do table.remove(out) end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end
local SKIPK = { mt = true, updatedBy = true, updatedAt = true, peerSync = true, _hash = true, _hashRev = true }
local function StripSkip(v, d)
    if type(v) ~= "table" or (d or 0) > 20 then return v end
    for k in pairs(v) do if SKIPK[k] then v[k] = nil end end
    for _, x in pairs(v) do StripSkip(x, (d or 0) + 1) end
    return v
end

-- pridá event z rozpisu (ak ho ešte nemám a nebol zmazaný); vráti true, ak pridal
function E.AddFromSchedule(st, x)
    if type(x) ~= "table" then return false end
    local id = x.id
    if type(id) ~= "string" or #id > 40 or not id:match("^[%w%-]+$") then return false end
    st.events = type(st.events) == "table" and st.events or {}
    st.eventDel = type(st.eventDel) == "table" and st.eventDel or {}
    if st.events[id] or st.eventDel[id] then return false end
    if not KIND[x.kind] or (x.status ~= "planned" and x.status ~= "live") then return false end
    local title = Text(x.title, 60)
    if not title or title:match("^%s*$") or type(x.host) ~= "string" then return false end
    local pts = type(x.pts) == "table" and x.pts or {}
    st.events[id] = {
        id = id, kind = x.kind, title = title, host = Short(x.host),
        date = Num(x.date, 0, 4102444800, ns.Now()), status = x.status,
        prize = Text(x.prize, 120), note = Text(x.note, 300),
        pts = { join = Num(pts.join, 0, 1000, 10), win = Num(pts.win, 0, 1000, 50), second = Num(pts.second, 0, 1000, 25) },
        joined = {}, results = {}, owed = {},
        data = StripSkip(E.Clean(x.data)) or {},
        createdAt = Num(x.date, 0, 4102444800, ns.Now()), mt = 0,
    }
    return true
end
