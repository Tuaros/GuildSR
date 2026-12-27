-- GuildSR - výpočet bodov (bonus k rollu)
--
-- Body sa vedú pre kombináciu hráč + inštancia + item.
-- Pri uzavretí raidu (officer klikne "Uzavrieť raid") sa pre každého hráča podľa
-- dochádzky a jeho SR vypočíta nový stav:
--
--   Prítomný  + SR na item      -> +bonusPerRaid  (prvý raid: 0 -> 100, teda pri ďalšom rolle má +100)
--   Neskoro   + SR na item      -> +bonusPerRaid - latePenalty
--   Bench     + SR na item      -> +benchBonus
--   Bench     bez SR            -> nič nezíska, nič nestratí
--   Prítomný/Bench/Neskoro a SR na INÝ item -> body za pôvodný item sa zmažú (zmena itemu)
--   Ospravedlnený               -> nič sa nemení
--   Neprišiel (mal SR, bez ospravedlnenia) -> -noShowPenalty na SR itemoch + 1 absencia
--   Nebol prihlásený ani prítomný, ale má body -> +1 absencia (bez mínusu)
--   resetAfterMisses absencií po sebe -> všetky body v inštancii sa zmažú
--   Získal item                 -> body za ten item sa zmažú
--
-- Body nikdy neklesnú pod 0.

local ADDON, ns = ...

local P = {}
ns.Points = P

function P.PlayerRec(st, name)
    local p = st.players[name]
    if not p then
        p = { bonus = {}, miss = {} }
        st.players[name] = p
    end
    p.bonus = p.bonus or {}
    p.miss = p.miss or {}
    return p
end

function P.Get(st, name, inst, itemID)
    local p = st.players[name]
    if not p or not p.bonus or not p.bonus[inst] then return 0 end
    return p.bonus[inst][itemID] or 0
end

-- Bonus k rollu: iba ak má hráč item v SR na danom raide
function P.RollBonus(st, raid, name, itemID)
    local sr = raid.sr and raid.sr[name]
    if not sr then return nil end
    for _, id in ipairs(sr) do
        if id == itemID then return P.Get(st, name, raid.instance, itemID) end
    end
    return nil
end

-- Kto má item v SR na raide (a ešte ho nezískal): { [meno] = bonus }
function P.Holders(st, raid, itemID)
    local out = {}
    for name, list in pairs(raid.sr or {}) do
        for _, id in ipairs(list) do
            if id == itemID and not (raid.awarded and raid.awarded[name .. ":" .. id]) then
                out[name] = P.Get(st, name, raid.instance, itemID)
            end
        end
    end
    return out
end

-- čas poslednej zmeny bodov hráča v inštancii (pri spájaní dát vyhrá novšia)
function P.Touch(p, inst)
    p.mt = type(p.mt) == "table" and p.mt or {}
    p.mt[inst] = math.max(p.mt[inst] or 0, ns.OpNow())
end

local function setBonus(st, raid, name, itemID, value, reason)
    local p = P.PlayerRec(st, name)
    local inst = raid.instance
    p.bonus[inst] = p.bonus[inst] or {}
    local old = p.bonus[inst][itemID]
    if old == value then return end
    p.bonus[inst][itemID] = value
    P.Touch(p, inst)
    ns:Log(st, { raid = raid.id, name = name, inst = inst, item = itemID, old = old, new = value, reason = reason })
end

function P.CloseRaid(st, raid)
    local cfg = st.config
    local inst = raid.instance
    raid.attendance = raid.attendance or {}
    raid.awarded = raid.awarded or {}

    -- koho sa raid týka: kto mal SR, kto bol zapísaný v dochádzke, kto sa prihlásil (signup).
    -- Kto si nedal SR ani sa neprihlásil, absenciu nedostane (napr. ho na 5/10-man nevzali).
    local names = {}
    for n in pairs(raid.sr or {}) do names[n] = true end
    for n in pairs(raid.attendance) do names[n] = true end
    for n in pairs(raid.signups or {}) do names[n] = true end

    -- paralelné skupiny: kto je v inom raide tej istej inštancie v rovnaký čas (±12 h), nedostane absenciu.
    -- (dva behy v rôzne dni sú samostatné raidy - absencia sa počíta normálne)
    local elsewhere = {}
    local myDate = ns.RaidDate(raid) or 0
    for _, o in pairs(st.raids) do
        if o ~= raid and o.instance == inst and math.abs((ns.RaidDate(o) or 0) - myDate) <= 12 * 3600 then
            for n in pairs(o.sr or {}) do elsewhere[n] = true end
            for n in pairs(o.attendance or {}) do elsewhere[n] = true end
        end
    end

    local summary = {}
    for name in pairs(names) do
        local p = P.PlayerRec(st, name)
        p.bonus[inst] = p.bonus[inst] or {}
        local bonus = p.bonus[inst]
        local sr = (raid.sr and raid.sr[name]) or {}
        local hasSR = #sr > 0
        local status = raid.attendance[name]
        local su = raid.signups and raid.signups[name]
        if not status then
            if elsewhere[name] then
                status = "excused"    -- bol v paralelnej skupine (bench by dostal dvakrát)
            elseif su and (su.status == "signed" or su.status == "bench") then
                status = "bench"      -- prihlásil sa, ale nevzali ho
            elseif su then
                status = "excused"    -- Can't come / Tentative
            else
                status = hasSR and "noshow" or "excused"
            end
        end
        local missBefore = p.miss[inst]

        local srSet = {}
        for _, id in ipairs(sr) do srSet[id] = true end

        if status == "present" or status == "late" or status == "bench" then
            p.miss[inst] = nil -- 0 absencií = žiadny záznam
            if hasSR then
                -- zmena itemu: body za itemy, ktoré už nemá v SR, prepadnú
                local drop = {}
                for id in pairs(bonus) do
                    if not srSet[id] then table.insert(drop, id) end
                end
                for _, id in ipairs(drop) do setBonus(st, raid, name, id, nil, "SR changed") end

                for _, id in ipairs(sr) do
                    if raid.awarded[name .. ":" .. id] then
                        -- vyhral (aj keď loot rozdával zástupca): body za item sa vynulujú.
                        -- Výhra od zástupcu (odložená): zapamätať pôvodné body, aby ich zrušenie výhry vrátilo
                        for _, a in ipairs(raid.awards or {}) do
                            if a.deferred and a.name == name and a.item == id then
                                a.prev, a.deferred = bonus[id], nil
                            end
                        end
                        if bonus[id] then setBonus(st, raid, name, id, nil, "won item") end
                    else
                        local gain = (status == "bench") and cfg.benchBonus or cfg.bonusPerRaid
                        if status == "late" then gain = gain - cfg.latePenalty end
                        local new = math.max(0, (bonus[id] or 0) + gain)
                        setBonus(st, raid, name, id, new, status)
                    end
                end
            end
        elseif status == "noshow" then
            p.miss[inst] = (p.miss[inst] or 0) + 1
            for _, id in ipairs(sr) do
                if bonus[id] then
                    setBonus(st, raid, name, id, math.max(0, bonus[id] - cfg.noShowPenalty), "no-show")
                end
            end
        elseif status == "missed" then
            p.miss[inst] = (p.miss[inst] or 0) + 1
        end
        -- "excused": nič

        if (p.miss[inst] or 0) >= cfg.resetAfterMisses and next(bonus) then
            local all = {}
            for id in pairs(bonus) do table.insert(all, id) end
            for _, id in ipairs(all) do setBonus(st, raid, name, id, nil, "reset after absences") end
        end
        if p.miss[inst] ~= missBefore then P.Touch(p, inst) end
        summary[name] = status
    end

    raid.status = "closed"
    raid.closedAt = ns.OpNow()
    raid.result = summary
end

-- Vráti bonus, ktorý hráč mal pred výhrou (aby sa dal vrátiť pri omylom udelenom iteme)
function P.OnAward(st, raid, name, itemID)
    raid.awarded = raid.awarded or {}
    raid.awarded[name .. ":" .. itemID] = true
    local p = st.players[name]
    local old = p and p.bonus and p.bonus[raid.instance] and p.bonus[raid.instance][itemID]
    if old ~= nil then
        setBonus(st, raid, name, itemID, nil, "won item")
    end
    return old
end

-- Zrušenie výhry: bonus sa vráti, ak ho medzitým nikto nezmenil.
-- Po zatvorení raidu sa pripočíta aj zisk z tohto raidu (pri zatváraní sa vynechal, lebo item vyhral).
function P.OnUnaward(st, raid, name, itemID, prev, afterClose)
    -- výhra udelená až po zatvorení: zisk z raidu už hráč dostal, nepripočítavať znova
    if raid.status == "closed" and raid.result and not afterClose then
        local cfg, status = st.config, raid.result[name]
        local hadSR = false
        for _, id in ipairs((raid.sr or {})[name] or {}) do if id == itemID then hadSR = true end end
        if hadSR and (status == "present" or status == "late" or status == "bench") then
            local gain = (status == "bench") and cfg.benchBonus or cfg.bonusPerRaid
            if status == "late" then gain = gain - cfg.latePenalty end
            prev = math.max(0, (prev or 0) + gain)
        end
    end
    local still = false
    for _, a in ipairs(raid.awards or {}) do
        if a.name == name and a.item == itemID then still = true break end
    end
    if not still and raid.awarded then raid.awarded[name .. ":" .. itemID] = nil end
    if prev ~= nil and not still then
        local p = P.PlayerRec(st, name)
        local cur = p.bonus[raid.instance] and p.bonus[raid.instance][itemID]
        if cur == nil then setBonus(st, raid, name, itemID, prev, "award undone") end
    end
end

function P.Adjust(st, name, inst, itemID, value, by)
    local p = P.PlayerRec(st, name)
    p.bonus[inst] = p.bonus[inst] or {}
    local old = p.bonus[inst][itemID]
    p.bonus[inst][itemID] = value
    P.Touch(p, inst)
    ns:Log(st, { name = name, inst = inst, item = itemID, old = old, new = value, reason = "manual: " .. (by or "?") })
end

-- Výsledok zatvoreného raidu (raid + body inštancie) - officer ho po zatvorení pošle všetkým,
-- aby mali všetci rovnaké body, aj keď mali pred zatvorením trochu iné dáta.
function P.ExportClose(st, raid)
    local inst, bonus, miss = raid.instance, {}, {}
    for n, p in pairs(st.players) do
        if p.bonus and p.bonus[inst] and next(p.bonus[inst]) then bonus[n] = ns.DeepCopy(p.bonus[inst]) end
        if p.miss and p.miss[inst] and p.miss[inst] > 0 then miss[n] = p.miss[inst] end
    end
    return { raid = ns.DeepCopy(raid), bonus = bonus, miss = miss }
end

function P.ImportClose(st, data)
    local raid = data.raid
    local inst = raid.instance
    -- iba hráči, ktorých sa zatvorenie týkalo (nie ospravedlnení, napr. z paralelnej skupiny -
    -- ich body sa mohli medzitým zmeniť inde)
    local affected = {}
    for n, res in pairs(type(raid.result) == "table" and raid.result or {}) do
        local name = type(n) == "string" and ns.Short(n)
        if name and res ~= "excused" then affected[name] = true end
    end
    for n in pairs(affected) do
        local p = st.players[n]
        if p then
            if p.bonus then p.bonus[inst] = nil end
            if p.miss then p.miss[inst] = nil end
            P.Touch(p, inst)
        end
    end
    for n, b in pairs(data.bonus or {}) do
        local name = ns.Short(n)
        if name and affected[name] and type(b) == "table" then
            local p = P.PlayerRec(st, name)
            P.Touch(p, inst)
            p.bonus[inst] = {}
            for id, v in pairs(b) do
                id, v = tonumber(id), tonumber(v)
                if id and v then p.bonus[inst][id] = math.max(0, math.floor(v)) end
            end
        end
    end
    for n, m in pairs(data.miss or {}) do
        local name = ns.Short(n)
        if name and affected[name] and tonumber(m) then P.PlayerRec(st, name).miss[inst] = math.floor(tonumber(m)) end
    end
end
