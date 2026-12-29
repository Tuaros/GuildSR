-- GuildSR - loot master nástroje (v štýle Gargul)
--
--  * Rozpoznanie lootu: itemy z loot okna bossa (Loot.lua) + správy "X receives loot: [item]"
--    v chate. Každý drop sa zapíše do zoznamu lootu raidu (záložka Loot) a vie sa, kto ho má.
--  * Zberač (collector): officer nastaví hráča, ktorý zbiera loot. Hráči s addonom potom pri
--    group loot rolloch automaticky passnú (od minimálnej kvality), zberač dá need/greed.
--  * Pridelenie: roll so SR bonusmi, alebo priamo z menu (hráč / disenchant / guild bank).
--  * Odovzdanie: ak hra dovolí master loot, item sa pošle priamo. Inak cez trade: keď otvoríš
--    trade s víťazom, addon mu itemy sám vloží do trade okna. Po dokončení tradu = hotovo.
--  * Alt+klik na item (taška, loot okno, chat link) spustí roll.
local ADDON, ns = ...

local LM = {}
ns.LootMaster = LM

local function Quality(id)
    if C_Item and C_Item.GetItemQualityByID then
        local q = C_Item.GetItemQualityByID(id)
        if q then return q end
    end
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, q = fn(id)
    return q
end

local function FormatToPattern(fmt)
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%%d%$s", "(.+)"):gsub("%%%d%$d", "(%%d+)")
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end

---------------------------------------------------------------------------
-- Skupina
---------------------------------------------------------------------------
function LM:GroupMembers()
    local out = {}
    if not IsInGroup() then
        table.insert(out, { name = ns.PlayerName(), unit = "player" })
        return out
    end
    local n = GetNumGroupMembers()
    for i = 1, n do
        local unit
        if IsInRaid() then unit = "raid" .. i else unit = (i == n) and "player" or ("party" .. i) end
        local name = UnitName(unit)
        if name and not ns.IsSecret(name) then
            table.insert(out, { name = ns.Short(name), unit = unit })
        end
    end
    return out
end

function LM:UnitOf(name)
    for _, m in ipairs(self:GroupMembers()) do
        if ns.SameName(m.name, name) then return m.unit end
    end
    return nil
end

-- Otvorený raid pre inštanciu, kde som (bez výpisov do chatu)
function LM:ActiveRaid()
    local here = ns.Loot:CurrentInstance()
    local open = ns:OpenRaids()
    if here then
        for i = #open, 1, -1 do
            if ns.Loot:SameZone(open[i].instance, here) then return open[i] end
        end
        return nil
    end
    ns.UI:EnsureSelectedRaid()
    local sel = ns:GetRaid(ns.UI.selectedRaid)
    if sel and sel.status ~= "closed" then return sel end
    return nil
end

-- Kto spracúva loot správy z chatu (aby to nerobil každý officer naraz):
-- zberač, inak raid leader (ak je officer), inak prvý officer v skupine.
function LM:InCharge(raid)
    local members = self:GroupMembers()
    local leader = ns:Leader()
    -- správca / zberač iba ak je v skupine a online (inak by loot nespracoval nikto)
    local function here(name)
        if not name then return false end
        for _, m in ipairs(members) do
            if ns.SameName(m.name, name) then return UnitIsConnected(m.unit) end
        end
        return false
    end
    -- s raid leaderom zapisuje loot ten, kto smie meniť raid: raid leader, inak zástupca (manager)
    if leader then
        if here(leader) then return leader end
        if raid.manager and here(raid.manager) then return raid.manager end
        return nil
    end
    if raid.manager and here(raid.manager) then return raid.manager end
    if raid.collector and ns:IsOfficer(raid.collector) and here(raid.collector) then return raid.collector end
    local first
    for _, m in ipairs(members) do
        if ns:IsOfficer(m.name) then
            if UnitIsGroupLeader(m.unit) then return m.name end
            first = first or m.name
        end
    end
    return first
end

---------------------------------------------------------------------------
-- Rozpoznanie lootu z chatu
---------------------------------------------------------------------------
local lootPatterns
local function BuildLootPatterns()
    lootPatterns = {}
    local function add(fmt, self)
        if type(fmt) == "string" then table.insert(lootPatterns, { p = FormatToPattern(fmt), self = self }) end
    end
    add(LOOT_ITEM_SELF_MULTIPLE, true)
    add(LOOT_ITEM_SELF, true)
    add(LOOT_ITEM_MULTIPLE, false)
    add(LOOT_ITEM, false)
end

local function ParseLooter(text)
    if not lootPatterns then BuildLootPatterns() end
    for _, lp in ipairs(lootPatterns) do
        local a = text:match(lp.p)
        if a then
            if lp.self then return ns.PlayerName() end
            return ns.Short(a)
        end
    end
    return nil
end

ns:On("CHAT_MSG_LOOT", function(text)
    if type(text) ~= "string" or ns.IsSecret(text) then return end
    if not IsInGroup() or not ns:IsOfficer() then return end
    local id = tonumber(text:match("|Hitem:(%d+)"))
    if not id then return end
    local raid = LM:ActiveRaid()
    if not raid then return end
    if (Quality(id) or 0) < ns.Loot:MinQuality(raid.instance) then return end
    if LM:InCharge(raid) ~= ns.PlayerName() or not ns:CanManage(raid) then return end
    local who = ParseLooter(text)
    if not who then return end

    -- drop z loot okna, ktorý ešte nemá majiteľa
    local key
    for _, d in ipairs(raid.drops or {}) do
        if d.item == id and not d.holder and d.status ~= "de" and d.status ~= "bank" then
            ns:DoOp({ op = "dropset", id = raid.id, key = d.key, holder = who })
            key = d.key
            if d.status ~= "pending" then return end
            break
        end
    end
    -- nový drop (napr. group loot roll bez otvorenia loot okna officerom)
    if not key then
        key = "L:" .. id .. ":" .. who .. ":" .. math.floor(ns.Now() / 30)
        if ns.FindDrop(raid, key) then return end
        ns:DoOp({ op = "drop", id = raid.id, key = key, item = id, boss = "", holder = who })
    end
    -- výhra už je zapísaná (roll prebehol skôr, ako item prišiel do tašky): spojiť ju s dropom
    LM:LinkAwards(raid, key)
    local nd = ns.FindDrop(raid, key)
    if nd and nd.status ~= "pending" then return end
    -- Voľný loot (bez collectora a bez master lootu): každý si rolloval need/greed sám.
    -- Zapíšeme, kto item vyhral. Ak ho mal v SR, je to výhra SR itemu -> bonus sa resetuje.
    if not raid.collector and not LM:IsMasterLoot() then
        local holders = ns.Points.Holders(ns:S(), raid, id)
        local srName
        for n in pairs(holders) do if ns.SameName(n, who) then srName = n end end
        if srName then
            ns:DoOp({ op = "award", id = raid.id, name = srName, item = id, key = key, sr = true })
            ns:DoOp({ op = "dropset", id = raid.id, key = key, how = "group" })
            ns:Print(string.format("%s won %s (group loot) - it was in their SR, bonus reset.", srName, ns.ItemColored(id)))
        else
            ns:DoOp({ op = "dropset", id = raid.id, key = key, status = "done", winner = who, how = "group" })
        end
    end
end)

-- Výhra bez dropu: roll a award prebehli skôr, ako sa drop zapísal (drop vznikol až zo správy
-- "receives loot", keď item prišiel výhercovi cez master loot). Také výhry spojí s pending dropmi
-- toho istého itemu, aby v Loot záložke nezostali ako "pending" (a nedali sa prideliť druhýkrát).
-- onlyKey: spojiť len tento drop (správa "receives loot"); repair: oprava starých raidov - len drop,
-- ktorý je už u výhercu ("done"), nikdy "awarded" (to by neskôr vkladalo item do trade okna)
function LM:LinkAwards(raid, onlyKey, repair)
    if type(raid) ~= "table" or type(raid.drops) ~= "table" or type(raid.awards) ~= "table" then return 0 end
    if not ns:CanManage(raid) then return 0 end
    -- výhry, ktoré už nejaký drop má (meno:item, aj viackrát)
    local linked = {}
    for _, d in ipairs(raid.drops) do
        if d.winner and d.item and d.status ~= "pending" then
            local k = ns.Short(d.winner) .. ":" .. d.item
            linked[k] = (linked[k] or 0) + 1
        end
    end
    local free = {}
    for _, a in ipairs(raid.awards) do
        -- výhra s kľúčom dropu, ktorý existuje, k nemu už patrí
        if type(a) == "table" and a.name and a.item and not (a.key and ns.FindDrop(raid, a.key)) then
            local k = ns.Short(a.name) .. ":" .. a.item
            if (linked[k] or 0) > 0 then linked[k] = linked[k] - 1 else free[#free + 1] = a end
        end
    end
    if #free == 0 then return 0 end
    local n = 0
    -- 1. kolo: drop je u výhercu (master loot mu ho dal); 2. kolo: drop je u niekoho iného (treba trade) -
    -- len keď loot zbiera collector alebo master looter, inak by sa výhra mohla prilepiť na cudzí drop
    local passes = (not repair and (raid.collector or LM:IsMasterLoot())) and 2 or 1
    for pass = 1, passes do
        for _, d in ipairs(raid.drops) do
            if d.status == "pending" and not d.winner and d.item and (not onlyKey or d.key == onlyKey) then
                local pick
                for i, a in ipairs(free) do
                    local near = math.abs((tonumber(d.t) or 0) - (tonumber(a.t) or 0)) < 3600
                    local own = d.holder and ns.SameName(a.name, d.holder)
                    if a.item == d.item and near and (pass == 2 or own) then pick = i break end
                end
                if pick then
                    local a = table.remove(free, pick)
                    local own = d.holder and ns.SameName(a.name, d.holder)
                    if ns:DoOp({ op = "dropset", id = raid.id, key = d.key, winner = a.name, status = own and "done" or "awarded" }) then
                        n = n + 1
                    end
                end
            end
        end
    end
    return n
end

function LM:IsMasterLoot()
    local f = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
    if not f then return false end
    local ok, method = pcall(f)
    if not ok then return false end
    if method == "master" then return true end
    local ML = Enum and Enum.LootMethod and (Enum.LootMethod.Masterlooter or Enum.LootMethod.MasterLooter)
    return ML ~= nil and method == ML
end

---------------------------------------------------------------------------
-- Zberač: auto-pass pre ostatných, need/greed pre zberača
---------------------------------------------------------------------------
local collectorRolls = {}

ns:On("START_LOOT_ROLL", function(rollID)
    if GuildSRDB.ui.autoPass == false then return end
    local raid = LM:ActiveRaid()
    if not raid or not raid.collector then return end
    if raid.collector ~= ns.PlayerName() and not LM:UnitOf(raid.collector) then return end -- zberač nie je v skupine
    local _, name, _, quality, _, canNeed, canGreed = GetLootRollItemInfo(rollID)
    if (quality or 0) < ns.Loot:MinQuality(raid.instance) then return end
    local link = GetLootRollItemLink and GetLootRollItemLink(rollID) or name
    if raid.collector == ns.PlayerName() then
        local rollType = canNeed and 1 or (canGreed and 2 or nil)
        if rollType then
            collectorRolls[rollID] = true
            RollOnLoot(rollID, rollType)
        end
    else
        RollOnLoot(rollID, 0)
        ns:Print(string.format("Auto-passed %s - %s collects the loot (GuildSR).", tostring(link), raid.collector))
    end
end)

ns:On("CONFIRM_LOOT_ROLL", function(rollID, rollType)
    if collectorRolls[rollID] then
        collectorRolls[rollID] = nil
        ConfirmLootRoll(rollID, rollType)
        StaticPopup_Hide("CONFIRM_LOOT_ROLL")
    end
end)

---------------------------------------------------------------------------
-- Master loot (ak ho hra dovolí)
---------------------------------------------------------------------------
-- Pokus dať item cez Master Loot. Vráti true, alebo false + dôvod.
-- Forever: kandidát môže prísť iba s krstným menom ("Metapal"), preto ns.SameName.
local GetLootLink = (C_Loot and C_Loot.GetLootSlotLink) or GetLootSlotLink
function LM:TryMasterLoot(itemID, winner)
    if not GiveMasterLoot or not GetMasterLootCandidate or not GetNumLootItems then return false, "api" end
    local n = GetNumLootItems() or 0
    if n == 0 then return false, "closed" end
    local foundSlot
    for slot = 1, n do
        local ok, link = pcall(GetLootLink, slot)
        if ok and link and not ns.IsSecret(link) and ns.ItemIDFromLink(link) == itemID then
            foundSlot = slot
            local max = math.max(40, GetNumGroupMembers() or 0)
            for i = 1, max do
                local okc, c = pcall(GetMasterLootCandidate, slot, i)
                if okc and c and not ns.IsSecret(c) and ns.SameName(c, winner) then
                    GiveMasterLoot(slot, i)
                    return true
                end
            end
        end
    end
    if not foundSlot then return false, "notInWindow" end
    if IsMasterLooter and not IsMasterLooter() then return false, "notML" end
    return false, "notEligible"
end

function LM:NotGivenHint(why)
    if why == "closed" or why == "notInWindow" then
        if GuildSRDB.ui.autoMasterLoot ~= false then
            return "Open the corpse loot again - GuildSR gives it to them automatically (or trade it)."
        end
        return "Trade it to them - GuildSR puts it into the trade window for you."
    elseif why == "notML" then
        return "You are not the master looter - the master looter or the holder has to give it."
    elseif why == "notEligible" then
        return "They are not eligible for this loot (too far away, or not in the group?). Trade it to them."
    end
    return "Trade it to them - GuildSR puts it into the trade window for you."
end

-- Pri otvorení lootu: automaticky rozdať už pridelené itemy (napr. loot okno sa zavrelo počas rollu)
ns:On("LOOT_OPENED", function()
    if GuildSRDB.ui.autoMasterLoot == false then return end
    if not IsMasterLooter or not IsMasterLooter() then return end
    C_Timer.After(0.3, function()
        local me = ns.PlayerName()
        local pug = ns.Pug:Active()
        for _, a in ipairs(pug and pug.awards or {}) do
            if a.status == "awarded" and (ns.Now() - (a.t or 0)) < 4 * 3600 and LM:TryMasterLoot(a.item, a.winner) then
                a.status = "done"
                ns:Print(ns.ItemColored(a.item) .. " given to " .. a.winner .. " (master loot).", "important")
            end
        end
        for _, r in ipairs(ns:AllRaids()) do
            if r.status ~= "closed" then
                for _, d in ipairs(r.drops or {}) do
                    local recent = (ns.Now() - (d.t or 0)) < 4 * 3600
                    if recent and d.status == "awarded" and d.winner and (d.holder == nil or d.holder == me) then
                        if LM:TryMasterLoot(d.item, d.winner) then
                            -- označiť ako odovzdané, aby sa rovnaký item nedal z ďalšieho loot okna znova
                            if ns:CanManage(r) then
                                ns:DoOp({ op = "dropset", id = r.id, key = d.key, holder = d.winner, status = "done", how = "master loot" })
                            end
                            ns:Print(ns.ItemColored(d.item) .. " given to " .. d.winner .. " (master loot).", "important")
                        end
                    end
                end
            end
        end
    end)
end)

---------------------------------------------------------------------------
-- Trade: vloženie pridelených itemov do trade okna
---------------------------------------------------------------------------
local tradeTarget
local tradeSnapshot = {}

-- Pridelené itemy, ktoré mám ja odovzdať hráčovi
function LM:PendingFor(name)
    local me, out = ns.PlayerName(), {}
    for _, r in ipairs(ns:AllRaids()) do
        for _, d in ipairs(r.drops or {}) do
            if d.status == "awarded" and ns.SameName(d.winner, name) and (d.holder == nil or d.holder == me) then
                table.insert(out, { raid = r, drop = d })
            end
        end
    end
    local pug = ns.Pug:Active()
    for _, a in ipairs(pug and pug.awards or {}) do
        if a.status == "awarded" and ns.SameName(a.winner, name) then
            table.insert(out, { pug = true, drop = a })
        end
    end
    return out
end

function LM:FindInBags(itemID, used)
    local lastBag = NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, slots do
            if not used[bag .. ":" .. slot] and C_Container.GetContainerItemID(bag, slot) == itemID then
                return bag, slot
            end
        end
    end
    return nil
end

function LM:FillTrade()
    if not tradeTarget or not (TradeFrame and TradeFrame:IsShown()) then return end
    if InCombatLockdown() then return end
    local pending = self:PendingFor(tradeTarget)
    if #pending == 0 then return end
    local used, placed, missing = {}, {}, {}
    local tradeSlot = 1
    for _, p in ipairs(pending) do
        local bag, slot = self:FindInBags(p.drop.item, used)
        if not bag then
            table.insert(missing, ns.ItemColored(p.drop.item))
        else
            while tradeSlot <= 6 and GetTradePlayerItemLink(tradeSlot) do tradeSlot = tradeSlot + 1 end
            if tradeSlot > 6 then break end
            ClearCursor()
            C_Container.PickupContainerItem(bag, slot)
            ClickTradeButton(tradeSlot)
            ClearCursor()
            used[bag .. ":" .. slot] = true
            table.insert(placed, ns.ItemColored(p.drop.item))
            tradeSlot = tradeSlot + 1
        end
    end
    if #placed > 0 then
        ns:Print("Added to trade for " .. tradeTarget .. ": " .. table.concat(placed, ", ") .. ". Check and accept.", "important")
    end
    if #missing > 0 then
        ns:Print("|cffff8040Not in your bags:|r " .. table.concat(missing, ", "), "important")
    end
end

local function SnapshotTrade()
    wipe(tradeSnapshot)
    for i = 1, 6 do
        local id = ns.ItemIDFromLink(GetTradePlayerItemLink(i))
        if id then table.insert(tradeSnapshot, id) end
    end
end

ns:On("TRADE_SHOW", function()
    local name = UnitName("NPC")
    tradeTarget = (name and not ns.IsSecret(name)) and ns.Short(name) or nil
    wipe(tradeSnapshot)
    if tradeTarget and GuildSRDB.ui.autoTrade ~= false then
        C_Timer.After(0.5, function() LM:FillTrade() end)
    end
end)
ns:On("TRADE_PLAYER_ITEM_CHANGED", SnapshotTrade)
ns:On("TRADE_ACCEPT_UPDATE", SnapshotTrade)

ns:On("UI_INFO_MESSAGE", function(_, msg)
    if msg ~= ERR_TRADE_COMPLETE or not tradeTarget then return end
    local target = tradeTarget
    local items = {}
    for _, id in ipairs(tradeSnapshot) do items[#items + 1] = id end
    tradeTarget = nil
    for _, id in ipairs(items) do
        for _, p in ipairs(LM:PendingFor(target)) do
            if p.drop.item == id and p.pug then
                p.drop.status = "done"
                ns:Print(ns.ItemColored(id) .. " handed over to " .. target .. ".", "important")
                ns:Fire("GSR_STATE_CHANGED")
                break
            elseif p.drop.item == id then
                ns:DoOp({ op = "handed", id = p.raid.id, key = p.drop.key })
                ns:Print(ns.ItemColored(id) .. " handed over to " .. target .. ".", "important")
                break
            end
        end
    end
end)

ns:On("TRADE_CLOSED", function()
    C_Timer.After(1, function() if not (TradeFrame and TradeFrame:IsShown()) then tradeTarget = nil end end)
end)

function LM:StartTrade(name)
    local unit = self:UnitOf(name)
    if not unit then ns:Print(name .. " is not in your group.", "important") return end
    if not CheckInteractDistance(unit, 2) then
        ns:Print(name .. " is too far away to trade.", "important")
        return
    end
    InitiateTrade(unit)
end

---------------------------------------------------------------------------
-- Alt+klik na item = roll
---------------------------------------------------------------------------
if HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link)
        if GuildSRDB and GuildSRDB.ui.altClickRoll == false then return end
        if type(link) ~= "string" or not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown() then return end
        if not ns:IsOfficer() and not ns.Pug:Active() then return end
        local id = ns.ItemIDFromLink(link)
        if id then ns.Roll:Start(id, link) end
    end)
end

---------------------------------------------------------------------------
-- Začiatok raidu: raid leader si vyberie, ako sa bude rozdávať loot (master loot alebo collector)
---------------------------------------------------------------------------
-- raid, ktorý práve začal / beží (od času raidu do 3 h po ňom), ktorý smiem viesť a ktorý patrí mojej skupine:
-- prednosť má raid, ktorý vediem (manager), potom raid v inštancii, kde som, potom ten s najviac prihlásenými zo skupiny
function LM:StartingRaid(any)
    local now = ns.Now()
    local here = ns.Loot.CurrentInstance and ns.Loot:CurrentInstance()
    local inGroup = {}
    for _, m in ipairs(self:GroupMembers()) do inGroup[m.name] = true end
    local best, bestScore
    for _, r in pairs(ns:S().raids) do
        local dd = now - (ns.RaidDate(r) or 0)
        if r.status ~= "closed" and dd >= 0 and dd < 3 * 3600 and ns:CanManage(r) then
            local overlap = 0
            for n in pairs(inGroup) do
                local su = r.signups and r.signups[n]
                if (su and su.status ~= "absent") or (r.sr and r.sr[n] and #r.sr[n] > 0) then overlap = overlap + 1 end
            end
            local mine = r.manager and ns.SameName(r.manager, ns.PlayerName())
            local score = (mine and 1000 or 0) + ((here and r.instance == here) and 500 or 0) + overlap * 10 - dd / 3600
            -- automaticky iba pre skupinu, ktorá k raidu patrí (nie cudzia partia / PUG v rovnakom čase)
            local fits = any or mine or (here and r.instance == here) or overlap >= math.min(3, math.max(1, #self:GroupMembers() - 1))
            if fits and (not bestScore or score > bestScore) then best, bestScore = r, score end
        end
    end
    return best
end

function LM:SetMasterLoot(name)
    name = name or UnitName("player")
    local ok = false
    if SetLootMethod then ok = pcall(SetLootMethod, "master", name) end
    if not ok and C_PartyInfo and C_PartyInfo.SetLootMethod then
        local ML = Enum and Enum.LootMethod and (Enum.LootMethod.Masterlooter or Enum.LootMethod.MasterLooter)
        ok = ML ~= nil and pcall(C_PartyInfo.SetLootMethod, ML, name)
    end
    C_Timer.After(1.5, function()
        if LM:IsMasterLoot() then
            ns:Print("Loot: master loot (" .. name .. "). GuildSR gives the items to the winners when you open the boss loot.", "important")
        else
            ns:Print("Loot: couldn't switch to master loot - set it in the raid (right-click your portrait > Loot method).", "important")
        end
    end)
end

local anchor
function LM:AskLootMode(raid, manual)
    raid = raid or self:StartingRaid(manual)
    if not raid then
        if manual then ns:Print("No raid that starts now (or you can't run it).", "important") end
        return
    end
    if not anchor then
        anchor = CreateFrame("Frame", nil, UIParent)
        anchor:SetSize(1, 1)
        anchor:SetPoint("CENTER", UIParent, "CENTER", -120, 80)
    end
    local me = ns.PlayerName()
    local entries = {
        { text = ns.UI.W.HEX.yellow .. "How do you hand out the loot?|r  " .. ns.UI.W.HEX.muted .. ns:RaidLabel(raid) .. "|r" },
        { text = "Master loot - I loot the boss", checked = raid.collector == nil and self:IsMasterLoot(), fn = function()
            if raid.collector then ns:DoOp({ op = "collector", id = raid.id }) end
            LM:SetMasterLoot(UnitName("player"))
        end },
        { text = ns.UI.W.HEX.muted .. "Collector - one player loots everything and trades the winners:|r" },
    }
    local names = {}
    for _, m in ipairs(self:GroupMembers()) do names[#names + 1] = m.name end
    table.sort(names)
    for _, n in ipairs(names) do
        entries[#entries + 1] = { text = "   " .. ns:ClassColorName(n) .. (ns.SameName(n, me) and ns.UI.W.HEX.muted .. " (me)|r" or ""),
            checked = raid.collector ~= nil and ns.SameName(raid.collector, n), fn = function()
                if ns:DoOp({ op = "collector", id = raid.id, name = n }) then
                    ns:Print("Loot: " .. n .. " is the collector. Players with GuildSR pass on loot rolls; the collector trades items to the winners.", "important")
                end
            end }
    end
    entries[#entries + 1] = { text = ns.UI.W.HEX.muted .. "Later (Loot tab > Collector, or /gsr loot)|r" }
    ns.UI:ShowMenu(anchor, entries)
end

-- automatická otázka: okno hry (neblokuje klikanie mimo neho, ako menu)
StaticPopupDialogs["GUILDSR_LOOTMODE"] = {
    text = "%s has started.\n\nHow do you hand out the loot?",
    button1 = "Master loot (me)",
    button2 = "Later",
    button3 = "Collector...",
    OnAccept = function(_, data)
        local raid = data and ns:GetRaid(data.id)
        if raid and raid.collector then ns:DoOp({ op = "collector", id = raid.id }) end
        LM:SetMasterLoot(UnitName("player"))
    end,
    OnAlt = function(_, data)
        local raid = data and ns:GetRaid(data.id)
        if raid then C_Timer.After(0, function() LM:AskLootMode(raid, true) end) end
    end,
    OnCancel = function() ns:Print("Loot: choose later with /gsr loot (or Loot tab > Collector).") end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- automaticky raz za termín raidu, keď vediem skupinu a raid začal
local function Check()
    -- raid aj partia (napr. 5-10 man dungeon), vždy iba vedúci skupiny
    if InCombatLockdown() or not IsInGroup() or not UnitIsGroupLeader("player") then return end
    local r = LM:StartingRaid()
    if not r then return end
    local db = ns:CharDB()
    db.lootAsked = type(db.lootAsked) == "table" and db.lootAsked or {}
    -- pamätá si termín, pre ktorý sa už pýtal (presunutý raid sa opýta znova v novom čase)
    if db.lootAsked[r.id] == ns.RaidDate(r) then return end
    db.lootAsked[r.id] = ns.RaidDate(r)
    for id, t in pairs(db.lootAsked) do if ns.Now() - (tonumber(t) or 0) > 30 * 86400 then db.lootAsked[id] = nil end end
    StaticPopup_Show("GUILDSR_LOOTMODE", ns:RaidLabel(r), nil, { id = r.id })
end
local pendingCheck
local function CheckSoon()
    if pendingCheck then return end
    pendingCheck = true
    C_Timer.After(3, function() pendingCheck = false pcall(Check) end)
end
ns:On("GROUP_ROSTER_UPDATE", CheckSoon)
ns:On("PLAYER_REGEN_ENABLED", CheckSoon)
ns:On("GSR_READY", function()
    if C_Timer.NewTicker then C_Timer.NewTicker(60, CheckSoon) end
    -- oprava starších raidov (v0.7.3 a staršie): výhry bez dropu -> drop už nie je "pending"
    local tries = 0
    local function Repair()
        tries = tries + 1
        if (InCombatLockdown and InCombatLockdown()) or not ns:IsOfficer() then
            if tries < 10 then C_Timer.After(60, Repair) end
            return
        end
        -- robí to len data owner (bez data ownera GM), nie každý officer
        local leader = ns:Leader()
        local me = ns.PlayerName()
        if leader then
            if not ns.SameName(leader, me) then return end
        elseif not ns:IsGM(me) then return end
        local n = 0
        for _, r in ipairs(ns:AllRaids()) do
            if (ns.Now() - (tonumber(r.date) or 0)) < 45 * 86400 then n = n + LM:LinkAwards(r, nil, true) end
        end
        if n > 0 then ns:Print(n .. " awarded item(s) in the Loot tab were still shown as pending - fixed.") end
    end
    C_Timer.After(20, Repair)
end)
