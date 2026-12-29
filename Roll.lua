-- GuildSR - roll na item
-- Officer spustí roll (z loot okna alebo /gsr roll [item]). Addon oznámi v raide,
-- kto má item v SR a s akým bonusom, zachytáva /roll výsledky (1-100) a vyhodnotí:
--   * ak má item niekto v SR, počítajú sa iba rolly SR hráčov: výsledok = roll + bonus
--   * ak ho nemá nikto (alebo nikto zo SR nerollol), je to voľný roll bez bonusu
local ADDON, ns = ...

local Roll = {}
ns.Roll = Roll

-- roll správy: pri neúspešnom odoslaní skúsiť znova (najviac 5x po 2 s)
function Roll.SendRetry(kind, data, ch, tries)
    tries = tries or 0
    ns.Comm:Send(kind, data, ch, nil, nil, function()
        if tries < 5 then C_Timer.After(2, function() Roll.SendRetry(kind, data, ch, tries + 1) end) end
    end)
end
Roll.current = nil

-- ROLL okno: čas sa vypočíta až pri skutočnom odoslaní (fronta mohla správu zdržať).
-- Keď by hráčom zostalo menej ako 5 s, roll sa predĺži na 5 s od odoslania.
function Roll.SendRoll(cur, data, ch, tries)
    tries = tries or 0
    ns.Comm:SendLazy("ROLL", function()
        if Roll.current ~= cur or cur.finished then return nil end
        local left = (cur.endsAt or GetTime()) - GetTime()
        if left < 5 then Roll:Extend(cur, 5) left = 5 end
        data.time = math.max(3, math.ceil(left))
        return data
    end, ch, nil, nil, function()
        if tries < 5 and Roll.current == cur and not cur.finished then
            C_Timer.After(2, function() Roll.SendRoll(cur, data, ch, tries + 1) end)
        end
    end)
end

function Roll:Extend(cur, sec)
    if self.current ~= cur or cur.finished then return end
    cur.endsAt = GetTime() + sec
    cur.extended = true
    if self.timer then
        self.timer:Cancel()
        self.timer = C_Timer.NewTimer(sec, function() Roll:Finish() end)
    end
    ns:Fire("GSR_ROLL_UPDATE")
end

---------------------------------------------------------------------------
-- Rozpoznanie systémovej správy "Meno rolls 57 (1-100)" v jazyku klienta
---------------------------------------------------------------------------
local rollPattern
local function BuildPattern()
    local fmt = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%%d%$s", "(.+)"):gsub("%%%d%$d", "(%%d+)")
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    rollPattern = "^" .. p .. "$"
end

local function ParseRoll(msg)
    if not rollPattern then BuildPattern() end
    local name, roll, lo, hi = msg:match(rollPattern)
    if not name then return nil end
    return ns.Short(name), tonumber(roll), tonumber(lo), tonumber(hi)
end

ns.ParseRoll = function(msg) return ParseRoll(msg) end

local SendChat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage

local function RealAnnounce(text)
    local ch = ns.Comm:GroupChannel()
    if not ch then ns:Print(text) return end
    if ch == "RAID" and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        SendChat(text, "RAID_WARNING")
    else
        SendChat(text, ch)
    end
end

---------------------------------------------------------------------------
-- Pri testovacom rolle sa nič nepíše do raidu, iba do Logu
local function Announce(text)
    if Roll.current and Roll.current.test then
        ns:Print("|cffff8040[TEST]|r " .. text, "important")
    else
        RealAnnounce(text)
    end
end

-- Spustenie / vyhodnotenie (officer)
---------------------------------------------------------------------------
function Roll:Start(itemID, link, onlyNames, dropKey, test)
    local pug = not test and ns.Pug:Active()
    if not pug and not ns:IsOfficer() then ns:Print("Only officers can start a roll.", "important") return end
    local raid = test and ns:GetRaid(ns.UI.selectedRaid) or ns.UI:RaidForLoot()
    if pug then
        local _, il = ns.ItemInfo(itemID)
        link = link or il or ("item:" .. itemID)
        -- hard reserve: bez rollu
        local hr = ns.Pug:HRFor(itemID)
        if hr and not onlyNames then
            if self.current then self:Cancel(true) end
            ns.Pug:Say(string.format("[GuildSR] %s is hard reserved for %s - no roll.", link, hr.name or "the raid leader"), true)
            ns.UI.W.Confirm(string.format("%s is hard reserved for %s.\nAward it now?", link, hr.name or "?"), function()
                Roll:AwardPug(itemID, link, hr.name, "hard reserve")
            end)
            return
        end
        raid = { id = "pug", instance = pug.instance, sr = {}, awarded = {} }
    elseif test then
        raid = raid or { id = "test", instance = ns.Loot:Instances()[1], sr = {}, awarded = {} }
    elseif not raid or raid.status == "closed" then
        ns:Print("Select an open raid in the /gsr window first.", "important")
        return
    end
    if not test and not pug and not ns:CanManage(raid) then
        ns:Print("Only the raid manager (" .. tostring(raid.manager) .. ") can start rolls in this raid.", "important")
        return
    end
    if self.current then self:Cancel(true) end
    local st = ns:S()
    local _, ilink = ns.ItemInfo(itemID)
    link = link or ilink or ("item:" .. itemID)

    local holders = pug and ns.Pug:Holders(itemID) or ns.Points.Holders(st, raid, itemID)
    local allowed
    if onlyNames then
        local filtered = {}
        allowed = {}
        for _, n in ipairs(onlyNames) do
            allowed[n] = true
            if holders[n] then filtered[n] = holders[n] end
        end
        holders = filtered
    end
    local hasSR = next(holders) ~= nil
    local rollTime = tonumber(raid.rollTime) or (pug and tonumber(pug.rollTime)) or st.config.rollTime or 20

    self.current = {
        raidId = raid.id, item = itemID, link = link, holders = holders, hasSR = hasSR, key = dropKey,
        rolls = {}, order = {}, master = ns.PlayerName(), endsAt = GetTime() + rollTime, duration = rollTime,
        tie = onlyNames and true or false, test = test and true or false,
        allowed = allowed, kinds = {}, pug = pug and true or false,
        multi = pug and ns.Pug:Counts(itemID) or nil, all = {},
    }

    -- oznámenie
    if pug then
        local names = {}
        local counts = self.current.multi or {}
        for name in pairs(holders) do
            table.insert(names, name .. ((counts[name] or 1) > 1 and (" (" .. counts[name] .. "x)") or ""))
        end
        table.sort(names)
        if hasSR then
            Announce(string.format("[GuildSR] %s - SR: %s. Only SR rolls count. %ds", link, table.concat(names, ", "), rollTime))
        else
            Announce(string.format("[GuildSR] %s - no SR. /roll 100 main spec, /roll 99 off spec, /roll 98 gold (to sell). %ds", link, rollTime))
        end
    elseif hasSR then
        local parts = {}
        for name, b in pairs(holders) do table.insert(parts, { name = name, b = b }) end
        table.sort(parts, function(a, b) return a.b > b.b end)
        local txt = {}
        for _, e in ipairs(parts) do table.insert(txt, e.name .. "(+" .. e.b .. ")") end
        -- dva riadky: chat správa má najviac 255 znakov (link + viac mien by návod odrezali)
        Announce(string.format("[GuildSR] %s - SR: %s", link, table.concat(txt, ", ")):sub(1, 255))
        Announce(string.format("[GuildSR] Others: /roll 100 main spec, /roll 99 off spec, /roll 98 gold (to sell). %ds", rollTime))
    else
        Announce(string.format("[GuildSR] %s - no SR. /roll 100 main spec, /roll 99 off spec, /roll 98 gold (to sell). %ds", link, rollTime))
    end

    local ch = ns.Comm:GroupChannel()
    if ch then
        Roll.SendRoll(self.current, { item = itemID, holders = holders, hasSR = hasSR, time = rollTime, raidId = raid.id, test = test or nil, allowed = onlyNames, pug = pug and true or nil, multi = pug and self.current.multi or nil }, ch)
    end

    self.timer = C_Timer.NewTimer(rollTime, function() Roll:Finish() end)
    -- PUG: odpočítavanie posledných 5 sekúnd do raid warningu
    if pug then
        local cur = self.current
        for left = 5, 1, -1 do
            if rollTime > left then
                C_Timer.After(rollTime - left, function()
                    if Roll.current == cur and not cur.finished and not cur.extended then
                        ns.Pug:Say(left == 5 and string.format("[GuildSR] %s - 5", cur.link) or tostring(left), true)
                    end
                end)
            end
        end
    end
    ns:Fire("GSR_ROLL_UPDATE")
end

function Roll:Cancel(silent)
    if self.timer then self.timer:Cancel() self.timer = nil end
    if self.current and not silent then Announce("[GuildSR] Roll cancelled.") end
    if self.current and self.current.test and not silent then
        local ch = ns.Comm:GroupChannel()
        if ch then Roll.SendRetry("ROLLEND", { item = self.current.item, test = true, cancelled = true }, ch) end
    end
    self.current = nil
    ns:Fire("GSR_ROLL_UPDATE")
end

-- Vyhodnotí výsledky; nevracia víťaza automaticky - officer potvrdí "Award"
-- Poradie skupín: SR (roll + bonus) > Main spec (/roll 100) > Off spec (/roll 99) > Gold - na predaj (/roll 98).
-- Vyhrať môže iba najvyššia skupina, v ktorej niekto rollol.
local TIER = { SR = 1, MS = 2, OS = 3, Gold = 4 }
function Roll:Evaluate()
    local c = self.current
    if not c then return nil end
    local list = {}
    local best = 9
    -- pravidlo +1 MS (voliteľné): kto už v tomto raide vyhral item za main spec, má pri MS rolle nižšiu prioritu
    local msWins = {}
    local st = ns:S()
    local raid = not c.pug and c.raidId and st.raids[c.raidId]
    local plusRule = raid and (raid.plusOne or tonumber(st.config.plusOneMS) or 0)
    if raid and plusRule == 1 then
        for _, aw in ipairs(raid.awards or {}) do
            if aw.name and aw.roll and not aw.sr and not aw.os and not aw.gold and aw.item ~= c.item then
                local k = ns.Short(aw.name)
                msWins[k] = (msWins[k] or 0) + 1
            end
        end
    end
    for _, name in ipairs(c.order) do
        local roll = c.rolls[name]
        local bonus = c.holders[name]
        local kind = bonus ~= nil and "SR" or ((c.kinds and c.kinds[name]) or "MS")
        local tier = TIER[kind]
        local plus = kind == "MS" and (msWins[ns.Short(name)] or 0) or 0
        if plus > 0 then tier = 2.5 end -- za MS bez výhry, pred OS
        if tier < best then best = tier end
        table.insert(list, {
            name = name, roll = roll, bonus = bonus or 0, total = roll + (bonus or 0),
            kind = kind, tier = tier, sr = bonus ~= nil, os = kind == "OS", gold = kind == "Gold",
            plus = plus > 0 and plus or nil,
        })
    end
    for _, e in ipairs(list) do e.eligible = e.tier == best end
    table.sort(list, function(a, b)
        if a.tier ~= b.tier then return a.tier < b.tier end
        return a.total > b.total
    end)
    return list
end

function Roll:Finish()
    local c = self.current
    if not c or c.finished then return end
    if self.timer then self.timer:Cancel() self.timer = nil end
    c.finished = true
    local list = self:Evaluate()
    local top = list[1]
    if not top or not top.eligible then
        Announce(string.format("[GuildSR] %s - nobody rolled.", c.link))
        c.winner = nil
    else
        local tied = {}
        for _, e in ipairs(list) do
            if e.eligible and e.total == top.total then table.insert(tied, e.name) end
        end
        if #tied > 1 then
            c.tied = tied
            Announce(string.format("[GuildSR] %s - tie (%d): %s. Reroll!", c.link, top.total, table.concat(tied, ", ")))
        else
            c.winner = top
            local nm = c.multi and c.multi[top.name] or 1
            local how = top.sr and (c.pug and ("SR roll " .. top.roll .. (nm > 1 and (" - best of " .. nm) or "")) or string.format("SR %d + %d = %d", top.roll, top.bonus, top.total)) or (top.kind .. " " .. top.roll)
            Announce(string.format("[GuildSR] %s won by %s (%s)", c.link, top.name, how))
        end
    end
    local ch = ns.Comm:GroupChannel()
    if ch then
        Roll.SendRetry("ROLLEND", { item = c.item, winner = c.winner and c.winner.name, tied = c.tied, test = c.test or nil, pug = c.pug or nil }, ch)
    end
    ns:Fire("GSR_ROLL_UPDATE")
end

function Roll:RerollTie()
    local c = self.current
    if not c or not c.tied then return end
    self:Start(c.item, c.link, c.tied, c.key, c.test)
end

function Roll:Award(name)
    local c = self.current
    if not c then return end
    if c.test then
        ns:Print(string.format("|cffff8040[TEST]|r %s would go to %s. Nothing was awarded and no points changed.", c.link, name), "important")
        self.current = nil
        ns:Fire("GSR_ROLL_UPDATE")
        return
    end
    local e
    for _, x in ipairs(self:Evaluate() or {}) do if x.name == name then e = x end end
    if c.pug then
        local how = e and (e.sr and ("SR roll " .. e.roll) or (e.kind .. " roll " .. e.roll)) or "given by leader"
        self:AwardPug(c.item, c.link, name, how)
        return
    end
    local ok = ns:DoOp({
        op = "award", id = c.raidId, name = name, item = c.item, key = c.key,
        roll = e and e.roll, bonus = e and e.bonus, sr = e and e.sr, os = e and e.os or nil, gold = e and e.gold or nil,
    })
    if ok then
        local given, why = ns.LootMaster:TryMasterLoot(c.item, name)
        if given then
            ns:Print(string.format("%s given to %s (master loot).", c.link, name), "important")
        else
            ns:Print(string.format("%s awarded to %s. %s", c.link, name, ns.LootMaster:NotGivenHint(why)), "important")
        end
        self.current = nil
        ns:Fire("GSR_ROLL_UPDATE")
    end
end

-- PUG: zapísať výhru lokálne (bez guildových bodov), dať cez master loot alebo trade
function Roll:AwardPug(itemID, link, name, how)
    ns.Pug:RecordAward(itemID, name, how)
    local given, why = ns.LootMaster:TryMasterLoot(itemID, name)
    if given then
        ns:Print(string.format("%s given to %s (master loot).", link, name), "important")
    else
        ns:Print(string.format("%s awarded to %s. %s", link, name, ns.LootMaster:NotGivenHint(why)), "important")
    end
    if self.current and self.current.item == itemID then self.current = nil end
    ns:Fire("GSR_ROLL_UPDATE")
end

---------------------------------------------------------------------------
-- Zachytávanie /roll
---------------------------------------------------------------------------
ns:On("CHAT_MSG_SYSTEM", function(msg)
    local c = Roll.current
    if not c or c.finished or type(msg) ~= "string" or ns.IsSecret(msg) then return end
    local name, roll, lo, hi = ParseRoll(msg)
    if not name or lo ~= 1 or (hi ~= 100 and hi ~= 99 and hi ~= 98) then return end
    if c.holders[name] == nil then
        for n in pairs(c.holders) do if ns.SameName(n, name) then name = n break end end
    end
    if c.allowed and not c.allowed[name] then return end
    -- multi SR (PUG): hráč smie rollnúť toľkokrát, koľko má SR na item; platí najvyšší hod
    c.all = c.all or {}
    local allowedRolls = (c.multi and c.multi[name]) or 1
    if c.rolls[name] then
        if #(c.all[name] or {}) >= allowedRolls then return end -- platí iba prvý roll
        table.insert(c.all[name], roll)
        if roll > c.rolls[name] then c.rolls[name] = roll end
        ns:Fire("GSR_ROLL_UPDATE")
        return
    end
    c.kinds = c.kinds or {}
    c.kinds[name] = hi == 99 and "OS" or (hi == 98 and "Gold" or "MS")
    c.rolls[name] = roll
    c.all[name] = { roll }
    table.insert(c.order, name)
    ns:Fire("GSR_ROLL_UPDATE")
end)

---------------------------------------------------------------------------
-- Je hráč vedúci alebo asistent mojej skupiny? (PUG roll môže spustiť iba on)
function Roll.IsGroupLead(name)
    if not IsInGroup() then return false end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local n, rank = GetRaidRosterInfo(i)
            if n and not ns.IsSecret(n) and ns.SameName(ns.Short(n), name) then return (rank or 0) >= 1 end
        end
        return false
    end
    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists(unit) then
            local n = UnitName(unit)
            if n and not ns.IsSecret(n) and ns.SameName(ns.Short(n), name) then return UnitIsGroupLeader(unit) end
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Hráči bez officer práv: iba okno s tlačidlom Roll
---------------------------------------------------------------------------
ns.Comm:Register("ROLL", function(d, sender)
    if type(d) ~= "table" or not tonumber(d.item) then return end
    d.item = tonumber(d.item)
    local dur = math.max(3, math.min(180, tonumber(d.time) or 20))
    -- holders: meno -> bonus (číslo), multi: meno -> počet SR (číslo)
    local function cleanMap(t)
        if type(t) ~= "table" then return nil end
        local out = {}
        for k, v in pairs(t) do
            if type(k) == "string" and tonumber(v) then out[k] = math.floor(tonumber(v)) end
        end
        return out
    end
    d.holders = cleanMap(d.holders)
    d.multi = cleanMap(d.multi)
    if d.pug then
        if not Roll.IsGroupLead(sender) then return end
    elseif not ns:IsOfficer(sender) then return end
    -- práve beží iný roll (môj alebo iného officera) -> nový ho nesmie prepísať
    local c = Roll.current
    if c and not c.finished and not ns.SameName(c.master, sender) and (not c.endsAt or c.endsAt > GetTime() - 5) then
        ns:Print(sender .. " started a roll for " .. tostring(d.item) .. " while another roll is running - ignored.", "important")
        return
    end
    Roll.current = {
        raidId = d.raidId, item = d.item, holders = d.holders or {}, hasSR = d.hasSR,
        rolls = {}, order = {}, master = sender, endsAt = GetTime() + dur, duration = dur, remote = true,
        test = d.test and true or false, kinds = {}, tie = d.allowed ~= nil, pug = d.pug and true or false,
        multi = type(d.multi) == "table" and d.multi or nil, all = {},
    }
    if type(d.allowed) == "table" then
        Roll.current.allowed = {}
        for _, n in ipairs(d.allowed) do Roll.current.allowed[n] = true end
    end
    local _, link = ns.ItemInfo(d.item)
    Roll.current.link = link or ("Item #" .. d.item)
    ns:Fire("GSR_ROLL_UPDATE")
end)

ns.Comm:Register("ROLLEND", function(d, sender)
    local c = Roll.current
    if not c or not c.remote or type(d) ~= "table" or tonumber(d.item) ~= c.item then return end
    if not ns.SameName(sender, c.master) then return end
    if d.cancelled then Roll.current = nil ns:Fire("GSR_ROLL_UPDATE") return end
    c.finished = true
    c.winnerName = d.winner
    c.tied = d.tied
    ns:Fire("GSR_ROLL_UPDATE")
end)

---------------------------------------------------------------------------
-- Testovací roll: nič sa neoznamuje v raide, nič sa neprideľuje, body sa nemenia
---------------------------------------------------------------------------
local FAKE = { "Testwarrior", "Testmage", "Testpriest", "Testrogue", "Testhunter" }

-- Simulované rolly (aj pre SR hráčov), aby sa dal roll vyskúšať aj sólo
function Roll:AddFakeRolls()
    local c = self.current
    if not c or not c.test or c.finished then return end
    local names = {}
    for n in pairs(c.holders) do table.insert(names, n) end
    for i = 1, 3 do table.insert(names, FAKE[math.random(#FAKE)]) end
    for _, n in ipairs(names) do
        if not c.rolls[n] and n ~= ns.PlayerName() and (not c.allowed or c.allowed[n]) then
            local k = c.holders[n] == nil and math.random(3) or 1
            c.kinds = c.kinds or {}
            c.kinds[n] = ({ "MS", "OS", "Gold" })[k]
            c.rolls[n] = math.random(1, ({ 100, 99, 98 })[k])
            table.insert(c.order, n)
        end
    end
    ns:Fire("GSR_ROLL_UPDATE")
end

function Roll:TestMenu(anchor)
    local UI = ns.UI
    local raid = ns:GetRaid(UI.selectedRaid)
    local inst = raid and raid.instance or ns.Loot:Instances()[1]
    local entries = {}
    local items = ns.Loot:GetItems(inst)
    table.insert(entries, { text = "Random item (" .. ns.Loot:InstanceName(inst) .. ")", fn = function()
        local e = items[math.random(#items)]
        if e then Roll:Start(e.id, nil, nil, nil, true) end
    end })
    if raid then
        local seen, n = {}, 0
        for _, list in pairs(raid.sr) do
            for _, id in ipairs(list) do
                if not seen[id] and n < 12 then
                    seen[id] = true
                    n = n + 1
                    local cnt = 0
                    for _ in pairs(ns.Points.Holders(ns:S(), raid, id)) do cnt = cnt + 1 end
                    table.insert(entries, { text = ns.ItemColored(id) .. "  |cff4ade80" .. cnt .. " SR|r", fn = function()
                        Roll:Start(id, nil, nil, nil, true)
                    end })
                end
            end
        end
    end
    table.insert(entries, { text = "|cff7b8494Paste or shift-click an item...|r", fn = function()
        ns.UI.W.Ask("Item link or ItemID for the test roll:", "", function(txt)
            local id = ns.ItemIDFromLink(txt)
            if id then Roll:Start(id, txt:match("|H.-|h.-|h") and txt or nil, nil, nil, true) end
        end)
    end })
    UI:ShowMenu(anchor, entries)
end
