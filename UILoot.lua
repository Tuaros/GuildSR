-- GuildSR - záložka Loot (v0.3): dropy z raidu, collector, čas na roll; panel pri loot okne
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX

UI.ROLL_TIMES = { 10, 15, 20, 30, 45, 60 }

function UI:RollTimeOf(raid)
    return tonumber(raid and raid.rollTime) or ns:S().config.rollTime or 20
end

function UI:RollTimeMenu(anchor)
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    local cur = self:RollTimeOf(raid)
    local entries = {}
    for _, s in ipairs(self.ROLL_TIMES) do
        table.insert(entries, { text = s .. " seconds", checked = cur == s, fn = function()
            ns:DoOp({ op = "rolltime", id = raid.id, sec = s })
        end })
    end
    table.insert(entries, { text = H.muted .. "Default (" .. (ns:S().config.rollTime or 20) .. " s, Officer tab)|r", checked = raid.rollTime == nil,
        fn = function() ns:DoOp({ op = "rolltime", id = raid.id }) end })
    self:ShowMenu(anchor, entries)
end

local function TimeTooltip(btn)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Roll time")
        GameTooltip:AddLine(ns.L("How many seconds players have to /roll after the raid lead starts a roll. Everyone with GuildSR gets the roll window with a countdown."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI:BuildLootPage(p)
    self.lh = self:PageHeader(p, true)
    self.lh.title:SetText("Loot")

    self.lCollector = W.Btn(p, "Collector: none", 200, function(btn) UI:CollectorMenu(btn) end, nil, 28)
    self.lCollector:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -96)
    self.lCollector:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Loot collector")
        GameTooltip:AddLine(ns.L("The player who collects all loot (epic+ by default). Raiders with GuildSR auto-pass on group loot rolls in this raid, the collector rolls need/greed."), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Awarded items are handed over by trade - GuildSR puts them into the trade window."), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    self.lCollector:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.lTime = W.Btn(p, "Roll time: 20 s", 140, function(btn) UI:RollTimeMenu(btn) end, nil, 28)
    self.lTime:SetPoint("LEFT", self.lCollector, "RIGHT", 6, 0)
    TimeTooltip(self.lTime)
    self.lTest = W.Btn(p, "Test roll", 110, function(btn) ns.Roll:TestMenu(btn) end, nil, 28)
    self.lTest:SetPoint("LEFT", self.lTime, "RIGHT", 6, 0)
    self.lTest:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Test roll")
        GameTooltip:AddLine(ns.L("Try the roll window without anything real happening: nothing is posted to raid chat, nothing is awarded and no points change."), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Group members with GuildSR see it too, marked TEST. Use 'Add fake rolls' to test alone and 'Player view' to see what raiders see."), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    self.lTest:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- štatistiky
    self.lStats = {}
    local x = 20
    for _, key in ipairs({ "drops", "pending", "trade", "done" }) do
        local box = W.Panel(p)
        box:SetSize(150, 54)
        box:SetPoint("TOPLEFT", p, "TOPLEFT", x, -136)
        box.val = W.Label(box, "0", "GameFontNormalHuge")
        box.val:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -8)
        box.lbl = W.Label(box, "", "GameFontHighlightSmall", C.muted)
        box.lbl:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 12, 8)
        self.lStats[key] = box
        x = x + 158
    end
    self.lStats.drops.lbl:SetText("Drops")
    self.lStats.pending.lbl:SetText("Pending")
    self.lStats.trade.lbl:SetText("To trade by you")
    self.lStats.done.lbl:SetText("Handed over")

    self.lList = W.CreateList(p, { { w = 260 }, { w = 150 }, { w = 60, align = "RIGHT" }, { w = 220 } }, nil, 40)
    self.lList.sf:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -204)
    self.lList.sf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -16, 34)

    self.lHint = W.Label(p, "Alt+click an item (bags, loot window, chat) to roll it.  Trade the winner and GuildSR fills the trade window.", "GameFontHighlightSmall", C.muted)
    self.lHint:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 20, 12)
end

function UI:CollectorMenu(anchor)
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    local entries = {
        { text = H.muted .. "None (normal loot)|r", checked = raid.collector == nil, fn = function()
            ns:DoOp({ op = "collector", id = raid.id })
        end },
    }
    local names = {}
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do table.insert(names, m.name) end
    table.sort(names)
    for _, n in ipairs(names) do
        table.insert(entries, { text = ns:ClassColorName(n), checked = raid.collector == n, fn = function()
            ns:DoOp({ op = "collector", id = raid.id, name = n })
        end })
    end
    self:ShowMenu(anchor, entries)
end

function UI:AwardMenu(anchor, raid, drop)
    local st = ns:S()
    local entries, seen = {}, {}
    local holders = ns.Points.Holders(st, raid, drop.item)
    local srList = {}
    for n, b in pairs(holders) do table.insert(srList, { n = n, b = b }) end
    table.sort(srList, function(a, b) return a.b > b.b end)
    -- drop už má víťaza -> najprv zrušiť jeho výhru (vráti mu bonus)
    local function undo(status)
        if drop.winner and (drop.status == "awarded" or drop.status == "done") then
            return ns:DoOp({ op = "unaward", id = raid.id, key = drop.key, name = drop.winner, item = drop.item, status = status })
        end
        return nil
    end
    local function award(name)
        if drop.winner and ns.SameName(drop.winner, name) and drop.status ~= "pending" then return end
        undo()
        if ns:DoOp({ op = "award", id = raid.id, name = name, item = drop.item, key = drop.key, sr = holders[name] ~= nil }) then
            local given, why = ns.LootMaster:TryMasterLoot(drop.item, name)
            if given then
                ns:Print(ns.ItemColored(drop.item) .. " given to " .. name .. " (master loot).", "important")
            else
                ns:Print(ns.ItemColored(drop.item) .. " awarded to " .. name .. ". " .. ns.LootMaster:NotGivenHint(why), "important")
            end
        end
    end
    for _, e in ipairs(srList) do
        seen[e.n] = true
        table.insert(entries, { text = ns:ClassColorName(e.n) .. "  " .. H.green .. "SR +" .. e.b .. "|r", checked = drop.winner == e.n,
            fn = function() award(e.n) end })
    end
    local names = {}
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do
        if not seen[m.name] then table.insert(names, m.name) end
    end
    table.sort(names)
    for _, n in ipairs(names) do
        table.insert(entries, { text = ns:ClassColorName(n), checked = drop.winner == n, fn = function() award(n) end })
    end
    table.insert(entries, { text = "|cffa335eeDisenchant|r", checked = drop.status == "de", fn = function()
        undo()
        ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "de", winner = "" })
    end })
    table.insert(entries, { text = "|cffffd100Guild bank|r", checked = drop.status == "bank", fn = function()
        undo()
        ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "bank", winner = "" })
    end })
    table.insert(entries, { text = H.white .. "Mark as handed over|r", fn = function()
        ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "done", holder = drop.winner or "" })
    end })
    table.insert(entries, { text = H.muted .. "Reset to pending (undo award)|r", fn = function()
        if not undo("pending") then
            ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "pending", winner = "" })
        end
    end })
    table.insert(entries, { text = H.red .. "Remove from list|r", fn = function()
        undo()
        ns:DoOp({ op = "dropdel", id = raid.id, key = drop.key })
    end })
    self:ShowMenu(anchor, entries)
end

local function DropStatusText(d, me)
    if d.status == "done" then
        if d.how == "group" then
            return ns:ClassColorName(d.winner or d.holder or "?") .. " " .. H.muted .. "(won need/greed)|r"
        end
        return H.green .. (d.winner or d.holder or "?") .. " (done)|r"
    elseif d.status == "awarded" then
        local extra = ""
        if d.holder == me or d.holder == nil then
            extra = " |cffff8040(trade)|r"
        elseif d.holder ~= d.winner then
            extra = " |cffff8040(" .. d.holder .. " has it)|r"
        end
        return "-> " .. ns:ClassColorName(d.winner or "?") .. extra
    elseif d.status == "de" then
        return "|cffa335eeDisenchant|r"
    elseif d.status == "bank" then
        return "|cffffd100Guild bank|r"
    end
    return H.yellow .. "pending|r" .. (d.holder and (" " .. H.muted .. "(" .. d.holder .. ")|r") or "")
end

function UI:RefreshLoot()
    if not self.lList then return end
    local raid = ns:GetRaid(self.selectedRaid)
    local officer = ns:IsOfficer() and ns:CanManage(raid)
    local me = ns.PlayerName()
    self.lh.chip:SetText(self:RaidChipText(raid))
    self.lCollector:SetShown(officer)
    self.lTime:SetShown(officer)
    self.lTest:SetShown(ns:IsOfficer())
    if not raid then
        self.lh.crumb:SetText("Loot")
        self.lh.sub:SetText("No raid selected")
        for _, b in pairs(self.lStats) do b.val:SetText("-") end
        self.lList:SetData({ { wide = true, cols = { H.muted .. "No raid. Plan one in the Officer tab or pick one at the top right.|r" } } })
        return
    end
    self.lh.crumb:SetText("Loot  >  " .. ns.Loot:InstanceName(raid.instance) .. "  >  " .. H.text .. date("%a %d.%m. %H:%M", ns.RaidDate(raid)) .. "|r")
    self.lh.sub:SetText(string.format("Collector: %s  ·  Roll time: %d s%s", raid.collector or "none", self:RollTimeOf(raid),
        raid.manager and ("  ·  Raid lead: " .. raid.manager) or ""))
    self.lCollector:SetText("Collector: " .. (raid.collector or "none"))
    self.lCollector:SetEnabled(raid.status ~= "closed")
    self.lTime:SetText("Roll time: " .. self:RollTimeOf(raid) .. " s")
    self.lTime:SetEnabled(raid.status ~= "closed")

    local st = ns:S()
    local drops = raid.drops or {}
    local data, pending, toTrade, done = {}, 0, 0, 0
    for i = #drops, 1, -1 do
        local d = drops[i]
        if d.status == "pending" then pending = pending + 1 end
        if d.status == "done" then done = done + 1 end
        if d.status == "awarded" and (d.holder == me or d.holder == nil) then toTrade = toTrade + 1 end
        local n = 0
        for _ in pairs(ns.Points.Holders(st, raid, d.item)) do n = n + 1 end
        local btn, btn2
        if officer then
            if d.status == "pending" then
                btn = { text = "Roll", w = 70, style = "primary", fn = function() ns.Roll:Start(d.item, nil, nil, d.key) end }
            elseif d.status == "awarded" and d.winner and (d.holder == me or d.holder == nil) then
                local winner = d.winner
                btn = { text = "Trade", w = 70, style = "success", fn = function() ns.LootMaster:StartTrade(winner) end }
            end
            btn2 = { text = "Award...", w = 84, fn = function(anchor)
                local r = ns:GetRaid(raid.id)
                local cur = r and ns.FindDrop(r, d.key)
                if cur then UI:AwardMenu(anchor, r, cur) end
            end }
        end
        table.insert(data, {
            itemID = d.item,
            cols = { ns.ItemColored(d.item), H.muted .. (d.boss ~= "" and d.boss or date("%H:%M", d.t or 0)) .. "|r",
                n > 0 and (H.green .. n .. " SR|r") or "", DropStatusText(d, me) },
            btn = btn, btn2 = btn2,
        })
    end
    if #data == 0 then
        table.insert(data, { wide = true, cols = { H.muted .. (raid.status == "closed" and "No drops were recorded in this raid. Pick another raid at the top right." or "Nothing looted yet. Drops appear here when the raid lead opens a boss loot window, or Alt+clicks an item.") .. "|r" } })
    end
    self.lList:SetData(data)
    self.lStats.drops.val:SetText(#drops)
    self.lStats.pending.val:SetText((pending > 0 and H.yellow or "") .. pending)
    self.lStats.trade.val:SetText((toTrade > 0 and "|cffff8040" or "") .. toTrade)
    self.lStats.done.val:SetText((done > 0 and H.green or "") .. done)
end

---------------------------------------------------------------------------
-- Panel pri loot okne (officer / správca raidu)
---------------------------------------------------------------------------
function UI:ShowLootPanel(items)
    if not self.lootPanel then
        local f = W.Window("GuildSRLootPanel", 420, 260, "GUILDSR LOOT")
        f.time = W.Btn(f, "Roll time: 20 s", 120, function(btn) UI:RollTimeMenu(btn) end, nil, 22)
        f.time:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -8)
        TimeTooltip(f.time)
        f.list = W.CreateList(f, { { w = 220 }, { w = 40 } }, nil, 34)
        f.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -38)
        f.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
        self.lootPanel = f
        f:SetScale(self:Scale())
    end
    local f = self.lootPanel
    f:ClearAllPoints()
    if LootFrame and LootFrame:IsShown() then
        f:SetPoint("TOPLEFT", LootFrame, "TOPRIGHT", 8, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 250, 0)
    end
    local pug = ns.Pug:Active()
    local raid = not pug and ns:GetRaid(self.selectedRaid) or nil
    f.time:SetShown(not pug)
    f.time:SetText("Roll time: " .. self:RollTimeOf(raid) .. " s")
    f.time:SetEnabled(raid ~= nil and ns:CanManage(raid))
    f.title:SetText(pug and "GUILDSR LOOT - PUG" or "GUILDSR LOOT")
    local st = ns:S()
    local data = {}
    for _, it in ipairs(items) do
        local holders = pug and ns.Pug:Holders(it.id) or (raid and ns.Points.Holders(st, raid, it.id)) or {}
        local n = 0
        for _ in pairs(holders) do n = n + 1 end
        local hr = pug and ns.Pug:HRFor(it.id)
        table.insert(data, {
            itemID = it.id,
            cols = { it.link, hr and (H.yellow .. "HR|r") or (n > 0 and (H.green .. n .. " SR|r") or "") },
            btn = { text = "Roll", w = 64, style = "primary", fn = function() ns.Roll:Start(it.id, it.link, nil, it.key) end },
        })
    end
    f.list:SetData(data)
    f:SetHeight(math.min(360, 52 + #data * 34))
    f:Show()
end

function UI:HideLootPanel()
    if self.lootPanel then self.lootPanel:Hide() end
end
