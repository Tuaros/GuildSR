-- GuildSR - prístup k loot tabuľkám (zabudované + ručne/automaticky pridané itemy)
local ADDON, ns = ...

local Loot = {}
ns.Loot = Loot

function Loot:Instances()
    return ns.LootData.order
end

-- Mená itemov z tabuľky (na vyhľadávanie a kým hra item nenačíta)
Loot.names = {}
for _, key in ipairs(ns.LootData.order) do
    for _, boss in ipairs(ns.LootData[key].bosses) do
        for _, entry in ipairs(boss.items) do
            if type(entry) == "table" then Loot.names[entry[1]] = entry[2] end
        end
    end
end

-- Najlepšie dostupné meno itemu (z hry, inak z tabuľky)
function Loot:ItemName(id)
    local name = GetItemInfo and GetItemInfo(id)
    if C_Item and C_Item.GetItemInfo then name = C_Item.GetItemInfo(id) end
    return name or self.names[id]
end

function Loot:InstanceName(inst)
    local d = ns.LootData[inst]
    return d and d.name or tostring(inst)
end

-- Vráti zoznam { id = itemID, boss = "meno" } pre inštanciu
-- Inštancia, v ktorej hráč práve je (podľa názvu z GetInstanceInfo)
-- názov zóny bez rozdielov, ktoré sa medzi hrou a loot tabuľkou líšia ("The ", veľké písmená, interpunkcia)
local function NormZone(n)
    n = tostring(n or ""):lower():gsub("^the%s+", ""):gsub("[%p%s]+", " ")
    return (n:gsub("^%s+", ""):gsub("%s+$", ""))
end

function Loot:CurrentInstance()
    local name, instType = GetInstanceInfo()
    if (instType ~= "raid" and instType ~= "party") or not name or ns.IsSecret(name) then return nil end
    local want = NormZone(name)
    for _, key in ipairs(ns.LootData.order) do
        local d = ns.LootData[key]
        if d.name == name or d.zone == name then return key end
        for _, alias in ipairs(d.aliases or {}) do
            if alias == name then return key end
        end
    end
    for _, key in ipairs(ns.LootData.order) do
        local d = ns.LootData[key]
        if NormZone(d.name) == want or (d.zone and NormZone(d.zone) == want) then return key end
        for _, alias in ipairs(d.aliases or {}) do
            if NormZone(alias) == want then return key end
        end
    end
    return nil
end

-- V inštancii, ktorej názov GuildSR nepozná: otvorený raid, ku ktorému patrí aspoň jeden item
-- z loot okna (vybraný raid má prednosť). Mimo inštancie nič.
function Loot:RaidForLootWindow(items)
    local _, instType = GetInstanceInfo()
    if instType ~= "raid" and instType ~= "party" then return nil end
    local open = ns:OpenRaids()
    local sel = ns.UI and ns.UI.selectedRaid
    table.sort(open, function(a, b) return (a.id == sel) and b.id ~= sel end)
    for _, r in ipairs(open) do
        for _, it in ipairs(items) do
            if self:IsInInstance(r.instance, it.id) then return r end
        end
    end
    return nil
end

-- Poradie inštancií pre zoznamy: raidy ako v tabuľke, dungeony podľa nastavenia
-- (GuildSRDB.ui.dungeonSort: "levelDesc" = od najvyšších levelov, "levelAsc", "name")
Loot.SORTS = { { "levelDesc", "Highest level first" }, { "levelAsc", "Lowest level first" }, { "name", "A - Z" } }
function Loot:DungeonSort()
    return (GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.dungeonSort) or "levelDesc"
end
function Loot:Levels(inst)
    local d = ns.LootData[inst]
    local l = d and d.levels
    if type(l) == "table" then return l[1], l[2] end
end
function Loot:SortedInstances()
    local raids, dungeons = {}, {}
    for i, key in ipairs(self:Instances()) do
        local d = ns.LootData[key]
        if (d.size or 0) >= 10 then raids[#raids + 1] = key else dungeons[#dungeons + 1] = { key = key, i = i } end
    end
    local mode = self:DungeonSort()
    local function nm(k) return (ns.LootData[k].name or k):gsub("^The ", "") end
    table.sort(dungeons, function(a, b)
        if mode ~= "name" then
            local _, ha = self:Levels(a.key)
            local _, hb = self:Levels(b.key)
            local la, lb = self:Levels(a.key), self:Levels(b.key)
            ha, hb = ha or 0, hb or 0
            if ha ~= hb then if mode == "levelDesc" then return ha > hb else return ha < hb end end
            la, lb = la or 0, lb or 0
            if la ~= lb then if mode == "levelDesc" then return la > lb else return la < lb end end
        end
        return nm(a.key) < nm(b.key)
    end)
    for _, e in ipairs(dungeons) do raids[#raids + 1] = e.key end
    return raids
end

-- Sú dve tabuľky z tej istej hernej inštancie? (Stratholme - Living / Undead)
function Loot:Zone(inst)
    local d = inst and ns.LootData[inst]
    return d and (d.zone or d.name) or inst
end
function Loot:SameZone(a, b)
    return a ~= nil and b ~= nil and (a == b or self:Zone(a) == self:Zone(b))
end

-- Najnižšia sledovaná kvalita lootu (dungeony majú rare, raidy podľa nastavenia)
function Loot:MinQuality(inst)
    local cfg = ns:S().config.minQuality
    local d = inst and ns.LootData[inst]
    if d and d.minQuality then return math.min(cfg, d.minQuality) end
    return cfg
end

-- Zoznam itemov inštancie sa ráta často -> cache, zmaže sa pri zmene loot tabuľky
local itemCache, cacheState = {}, nil
function Loot:Invalidate() itemCache = {} end

function Loot:IsHidden(inst, id)
    local h = ns:S().hiddenItems
    return h and h[inst] and h[inst][id] and true or false
end

function Loot:GetItems(inst)
    local st = ns:S()
    if cacheState ~= st then itemCache, cacheState = {}, st end
    if itemCache[inst or ""] then return itemCache[inst or ""] end
    local out = self:BuildItems(inst)
    itemCache[inst or ""] = out
    return out
end

function Loot:BuildItems(inst)
    local hidden = ns:S().hiddenItems
    hidden = hidden and hidden[inst] or {}
    local out, seen = {}, {}
    for id in pairs(hidden) do seen[id] = true end
    local d = ns.LootData[inst]
    if d then
        for _, boss in ipairs(d.bosses) do
            for _, entry in ipairs(boss.items) do
                local id = type(entry) == "table" and entry[1] or entry
                if not seen[id] then
                    seen[id] = true
                    table.insert(out, { id = id, boss = boss.name })
                end
            end
        end
    end
    local custom = ns:S().customItems[inst]
    if custom then
        local extra = {}
        for id, boss in pairs(custom) do
            if not seen[id] then
                seen[id] = true
                table.insert(extra, { id = id, boss = boss ~= "" and boss or "Other" })
            end
        end
        table.sort(extra, function(a, b)
            if a.boss ~= b.boss then return a.boss < b.boss end
            return a.id < b.id
        end)
        for _, e in ipairs(extra) do table.insert(out, e) end
    end
    return out
end

function Loot:IsInInstance(inst, id)
    for _, e in ipairs(self:GetItems(inst)) do
        if e.id == id then return true end
    end
    return false
end

function Loot:BossOf(inst, id)
    for _, e in ipairs(self:GetItems(inst)) do
        if e.id == id then return e.boss end
    end
    return nil
end

---------------------------------------------------------------------------
-- Loot okno: officer vidí itemy a môže spustiť roll; addon sa nové itemy naučí
---------------------------------------------------------------------------
function Loot:ScanLootWindow(inst, minOverride)
    local items = {}
    local n = GetNumLootItems and GetNumLootItems() or 0
    local minQ = minOverride or self:MinQuality(inst)
    local seen = {}
    for slot = 1, n do
        local link = GetLootSlotLink(slot)
        if link and not ns.IsSecret(link) then
            local _, _, _, quality = GetLootSlotInfo(slot)
            local id = ns.ItemIDFromLink(link)
            if id and (quality or 0) >= minQ then
                -- kľúč dropu: zdroj lootu (GUID bossa) + item + poradie rovnakého itemu
                seen[id] = (seen[id] or 0) + 1
                local src = GetLootSourceInfo and GetLootSourceInfo(slot)
                if not src or ns.IsSecret(src) then
                    -- bez zdroja lootu: GUID cieľa (mŕtvola), až potom časové okno
                    local g = UnitGUID and UnitGUID("target")
                    src = (g and not ns.IsSecret(g)) and g or ("?" .. math.floor(ns.Now() / 600))
                end
                table.insert(items, { id = id, link = link, slot = slot, key = src .. ":" .. id .. ":" .. seen[id] })
            end
        end
    end
    return items
end

ns:On("LOOT_OPENED", function()
    -- PUG session: iba panel s Roll tlačidlami (nič sa neposiela guilde)
    local pug = ns.Pug:Active()
    if pug then
        local items = Loot:ScanLootWindow(pug.instance)
        if #items > 0 then ns.UI:ShowLootPanel(items) end
        return
    end
    if not ns:IsOfficer() then return end
    -- loot zapisovať iba v inštancii, ku ktorej patrí otvorený raid (nie pri farmení vonku)
    local here = Loot:CurrentInstance()
    local raid, guessed
    if here then
        local open = ns:OpenRaids()
        for i = #open, 1, -1 do
            if Loot:SameZone(open[i].instance, here) then raid = open[i] break end
        end
    else
        -- názov zóny nepoznáme: raid podľa itemov v loot okne
        raid = Loot:RaidForLootWindow(Loot:ScanLootWindow(nil, 2))
        guessed = true
    end
    if not raid or raid.status == "closed" then return end
    if not ns:CanManage(raid) then return end -- raid má iného správcu
    local items = Loot:ScanLootWindow(raid.instance)
    if #items == 0 then return end

    -- naučiť sa nové itemy do loot tabuľky inštancie
    local boss = UnitExists("target") and UnitName("target") or ""
    if ns.IsSecret(boss) then boss = "" end
    if guessed then
        -- raid len odhadnutý podľa itemov: neučiť nové itemy, zapísať len itemy z jeho loot tabuľky
        local own = {}
        for _, it in ipairs(items) do if Loot:IsInInstance(raid.instance, it.id) then own[#own + 1] = it end end
        items = own
        if #items == 0 then return end
    end
    for _, it in ipairs(items) do
        if not guessed and not Loot:IsInInstance(raid.instance, it.id) and not Loot:IsHidden(raid.instance, it.id) then
            ns:DoOp({ op = "additem", inst = raid.instance, item = it.id, boss = boss })
        end
        -- zapísať drop do zoznamu lootu raidu
        if not ns.FindDrop(raid, it.key) then
            ns:DoOp({ op = "drop", id = raid.id, key = it.key, item = it.id, boss = boss })
        end
    end
    ns.UI:ShowLootPanel(items)
end)

ns:On("LOOT_CLOSED", function()
    ns.UI:HideLootPanel()
end)
