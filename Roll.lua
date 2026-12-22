-- GuildSR - roll na item
-- Officer spustí roll (z loot okna alebo /gsr roll [item]). Addon oznámi v raide,
-- kto má item v SR a s akým bonusom, zachytáva /roll výsledky (1-100) a vyhodnotí:
--   * ak má item niekto v SR, počítajú sa iba rolly SR hráčov: výsledok = roll + bonus
--   * ak ho nemá nikto (alebo nikto zo SR nerollol), je to voľný roll bez bonusu
local ADDON, ns = ...

local Roll = {}
ns.Roll = Roll
Roll.current = nil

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
    if not ns:IsOfficer() then ns:Print("Only officers can start a roll.", "important") return end
    local raid = test and ns:GetRaid(ns.UI.selectedRaid) or ns.UI:RaidForLoot()
    if test then
        raid = raid or { id = "test", instance = ns.Loot:Instances()[1], sr = {}, awarded = {} }
    elseif not raid or raid.status == "closed" then
        ns:Print("Select an open raid in the /gsr window first.", "important")
        return
    end
    if not test and not ns:CanManage(raid) then
        ns:Print("Only the raid manager (" .. tostring(raid.manager) .. ") can start rolls in this raid.", "important")
        return
    end
    if self.current then self:Cancel(true) end
    local st = ns:S()
    local _, ilink = ns.ItemInfo(itemID)
    link = link or ilink or ("item:" .. itemID)

    local holders = ns.Points.Holders(st, raid, itemID)
    if onlyNames then
        local filtered = {}
        for _, n in ipairs(onlyNames) do filtered[n] = holders[n] or 0 end
        holders = filtered
    end
    local hasSR = next(holders) ~= nil
    local rollTime = tonumber(raid.rollTime) or st.config.rollTime or 20

    self.current = {
        raidId = raid.id, item = itemID, link = link, holders = holders, hasSR = hasSR, key = dropKey,
        rolls = {}, order = {}, master = ns.PlayerName(), endsAt = GetTime() + rollTime, duration = rollTime,
        tie = onlyNames and true or false, test = test and true or false,
    }

    -- oznámenie
    if hasSR then
        local parts = {}
        for name, b in pairs(holders) do table.insert(parts, { name = name, b = b }) end
        table.sort(parts, function(a, b) return a.b > b.b end)
        local txt = {}
        for _, e in ipairs(parts) do table.insert(txt, e.name .. "(+" .. e.b .. ")") end
        Announce(string.format("[GuildSR] %s - SR: %s. /roll %ds", link, table.concat(txt, ", "), rollTime))
    else
        Announce(string.format("[GuildSR] %s - no SR, free roll. /roll %ds", link, rollTime))
    end

    local ch = ns.Comm:GroupChannel()
    if ch then
        ns.Comm:Send("ROLL", { item = itemID, holders = holders, hasSR = hasSR, time = rollTime, raidId = raid.id, test = test or nil }, ch)
    end

    self.timer = C_Timer.NewTimer(rollTime, function() Roll:Finish() end)
    ns:Fire("GSR_ROLL_UPDATE")
end

function Roll:Cancel(silent)
    if self.timer then self.timer:Cancel() self.timer = nil end
    if self.current and not silent then Announce("[GuildSR] Roll cancelled.") end
    if self.current and self.current.test and not silent then
        local ch = ns.Comm:GroupChannel()
        if ch then ns.Comm:Send("ROLLEND", { item = self.current.item, test = true, cancelled = true }, ch) end
    end
    self.current = nil
    ns:Fire("GSR_ROLL_UPDATE")
end

-- Vyhodnotí výsledky; nevracia víťaza automaticky - officer potvrdí "Award"
function Roll:Evaluate()
    local c = self.current
    if not c then return nil end
    local list = {}
    for _, name in ipairs(c.order) do
        local roll = c.rolls[name]
        local bonus = c.holders[name]
        local eligible = (not c.hasSR) or (bonus ~= nil)
        table.insert(list, {
            name = name, roll = roll, bonus = bonus or 0, total = roll + (bonus or 0),
            eligible = eligible, sr = bonus ~= nil,
        })
    end
    -- nikto zo SR nerollol -> voľný roll
    local anyEligible = false
    for _, e in ipairs(list) do if e.eligible then anyEligible = true end end
    if c.hasSR and not anyEligible then
        for _, e in ipairs(list) do e.eligible = true e.total = e.roll e.bonus = 0 e.sr = false end
    end
    table.sort(list, function(a, b)
        if a.eligible ~= b.eligible then return a.eligible end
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
            local how = top.sr and string.format("%d + %d = %d", top.roll, top.bonus, top.total) or tostring(top.roll)
            Announce(string.format("[GuildSR] %s won by %s (%s)", c.link, top.name, how))
        end
    end
    local ch = ns.Comm:GroupChannel()
    if ch then
        ns.Comm:Send("ROLLEND", { item = c.item, winner = c.winner and c.winner.name, tied = c.tied, test = c.test or nil }, ch)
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
    local ok = ns:DoOp({
        op = "award", id = c.raidId, name = name, item = c.item, key = c.key,
        roll = e and e.roll, bonus = e and e.bonus, sr = e and e.sr,
    })
    if ok then
        if ns.LootMaster:TryMasterLoot(c.item, name) then
            ns:Print(string.format("%s given to %s (master loot).", c.link, name), "important")
        else
            ns:Print(string.format("%s awarded to %s. Trade it to them - GuildSR puts it into the trade window for you.", c.link, name), "important")
        end
        self.current = nil
        ns:Fire("GSR_ROLL_UPDATE")
    end
end

---------------------------------------------------------------------------
-- Zachytávanie /roll
---------------------------------------------------------------------------
ns:On("CHAT_MSG_SYSTEM", function(msg)
    local c = Roll.current
    if not c or c.finished or type(msg) ~= "string" or ns.IsSecret(msg) then return end
    local name, roll, lo, hi = ParseRoll(msg)
    if not name or lo ~= 1 or hi ~= 100 then return end
    if c.rolls[name] then return end -- platí iba prvý roll
    if c.tie and c.holders[name] == nil then return end
    c.rolls[name] = roll
    table.insert(c.order, name)
    ns:Fire("GSR_ROLL_UPDATE")
end)

---------------------------------------------------------------------------
-- Hráči bez officer práv: iba okno s tlačidlom Roll
---------------------------------------------------------------------------
ns.Comm:Register("ROLL", function(d, sender)
    if type(d) ~= "table" or not d.item then return end
    if not ns:IsOfficer(sender) then return end
    Roll.current = {
        raidId = d.raidId, item = d.item, holders = d.holders or {}, hasSR = d.hasSR,
        rolls = {}, order = {}, master = sender, endsAt = GetTime() + (d.time or 20), duration = d.time or 20, remote = true,
        test = d.test and true or false,
    }
    local _, link = ns.ItemInfo(d.item)
    Roll.current.link = link or ("Item #" .. d.item)
    ns:Fire("GSR_ROLL_UPDATE")
end)

ns.Comm:Register("ROLLEND", function(d, sender)
    local c = Roll.current
    if not c or not c.remote or type(d) ~= "table" or d.item ~= c.item then return end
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
        if not c.rolls[n] and n ~= ns.PlayerName() and (not c.tie or c.holders[n] ~= nil) then
            c.rolls[n] = math.random(1, 100)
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
