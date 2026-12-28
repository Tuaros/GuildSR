-- GuildSR - záložka Raid (v0.3, iba officeri): dochádzka, karty hráčov s SR itemami a bonusmi
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX

local STATUS_SORT = { present = 1, late = 2, bench = 3, excused = 4, noshow = 5 }
local STATUS_KIND = { present = "green", late = "yellow", bench = "blue", excused = "muted", noshow = "red" }
local STATUS_TEXT = { present = "Present", late = "Late", bench = "Bench", excused = "Excused", noshow = "No-show" }
local SEG_COLOR = {
    present = { 0.086, 0.639, 0.290 }, late = { 0.792, 0.541, 0.016 }, bench = { 0.145, 0.388, 0.922 },
    excused = { 0.42, 0.45, 0.5 }, noshow = { 0.863, 0.149, 0.149 }, none = { 0.25, 0.28, 0.33 },
}

function UI:BuildRaidPage(p)
    self.rh = self:PageHeader(p, true)
    self.rh.title:SetText("Raid roster")

    -- prázdny stav
    self.rEmpty = W.Label(p, "", "GameFontHighlight", C.muted)
    self.rEmpty:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -110)
    self.rCreate = W.Btn(p, "Plan a raid", 140, function() UI.page = "officer" UI:Refresh() end, "primary", 30)
    self.rCreate:SetPoint("TOPLEFT", self.rEmpty, "BOTTOMLEFT", 0, -12)
    self.rRH = W.Btn(p, "Import from Raid-Helper", 180, function() UI:ShowRaidHelperImport() end, nil, 30)
    self.rRH:SetPoint("LEFT", self.rCreate, "RIGHT", 8, 0)

    -- lišta dochádzky
    self.rBar = CreateFrame("Frame", nil, p)
    self.rBar:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -96)
    self.rBar:SetPoint("TOPRIGHT", p, "TOPRIGHT", -20, -96)
    self.rBar:SetHeight(12)
    self.rBar.bg = self.rBar:CreateTexture(nil, "BACKGROUND")
    self.rBar.bg:SetAllPoints()
    W.Fill(self.rBar.bg, C.panel2)
    self.rSegs, self.rLegend = {}, {}
    for i, key in ipairs({ "present", "late", "bench", "excused", "noshow", "none" }) do
        local t = self.rBar:CreateTexture(nil, "ARTWORK")
        local c = SEG_COLOR[key]
        t:SetColorTexture(c[1], c[2], c[3], 1)
        self.rSegs[key] = t
        if key ~= "none" then
            local sw = p:CreateTexture(nil, "ARTWORK")
            sw:SetSize(10, 10)
            sw:SetColorTexture(c[1], c[2], c[3], 1)
            sw:SetPoint("TOPLEFT", p, "TOPLEFT", 20 + (i - 1) * 130, -118)
            local lbl = W.Label(p, "", "GameFontHighlightSmall", C.text)
            lbl:SetPoint("LEFT", sw, "RIGHT", 6, 0)
            self.rLegend[key] = { sw = sw, lbl = lbl }
        end
    end
    self.rNone = W.Label(p, "", "GameFontHighlightSmall")
    self.rNone:SetPoint("TOPLEFT", p, "TOPLEFT", 670, -116)

    -- tlačidlá
    local bx = 20
    local function add(text, w, fn, style)
        local b = W.Btn(p, text, w, fn, style, 28)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", bx, -140)
        bx = bx + w + 6
        return b
    end
    self.rSync = add("Sync SRs", 86, function() ns.Comm:RequestSR() end)
    self.rSync:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Sync SRs")
        GameTooltip:AddLine(ns.L("Only COLLECTS, nothing is overwritten: asks all online players to send their SRs and signups again (also the ones they set while you were offline) gets the data of raids run by a substitute, and reads the in-game calendar replies for the next raid.\n\nUse it a few minutes before the raid, then Lock SR."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.rSync:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.rLoad = add("Group = Present", 116, function() UI:LoadPresent() end)
    self.rLoad:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Mark the group as Present")
        GameTooltip:AddLine(ns.L("Everyone who is in your party / raid group right now (and online) gets Present. Players who already have a status keep it."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.rLoad:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.rLock = add("Lock SR", 90, function()
        local r = ns:GetRaid(UI.selectedRaid)
        if r then ns:DoOp({ op = "status", id = r.id, status = r.status == "open" and "locked" or "open" }) end
    end)
    W.Tip(self.rLock, "Lock / Unlock SR", "Locked SRs can't be changed by players (officers can still edit them).\n\nAuto lock: with the rule \"Auto lock SR\" on (Officer tab), the data owner's addon locks the SRs by itself 2 minutes after the raid start time (at least 30 minutes after the raid was planned). A raid that was locked once is not locked again - if you unlock it here, it stays open.")
    self.rAnnounce = add("Announce SR", 106, function() ns.Whisper:Announce(ns:GetRaid(UI.selectedRaid)) end)
    self.rAdd = add("Add player", 96, function()
        W.Ask("Player name (added as Present):", "", function(txt)
            local name = ns.Short(strtrim(txt or ""))
            local r = ns:GetRaid(UI.selectedRaid)
            if name and r then ns:DoOp({ op = "attend", id = r.id, name = name, status = "present" }) end
        end)
    end)
    self.rApplySU = add("Apply signups", 110, function() ns.Signups:ApplyToAttendance(ns:GetRaid(UI.selectedRaid)) end)
    self.rApplySU:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Apply signups")
        GameTooltip:AddLine(ns.L("Writes the answers from the Signups tab into the attendance, only for players who have NO status yet:\n- Can't come -> Excused (no penalty, no absence)\n- Bench OK -> Bench (+bench bonus if they have an SR)\nSign up and Tentative stay without status. Players who already have a status are not changed.\n\nUse it after Group = Present, so the players who are not in the group are sorted out. Then check the rest and mark real no-shows as No-show. (At Close raid, signed-up players without a status get Bench anyway.)"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.rApplySU:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.rManager = add("Raid lead: none", 160, function(btn) UI:ManagerMenu(btn) end)
    self.rManager:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Raid lead (this raid)")
        GameTooltip:AddLine(ns.L("The officer who runs this raid in the addon: attendance, lock, rolls and awarding loot. Normally the data owner (Officer tab); if they cannot come, another officer takes over. The data owner closes the raid. This is not the person who picks up the loot - that is the Collector (Loot tab)."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.rManager:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.rMove = add("Move", 64, function(btn) UI:RescheduleMenu(btn, ns:GetRaid(UI.selectedRaid)) end)
    W.Tip(self.rMove, "Move raid", "Moves the raid to another day or time (for example not enough players today). Signups and SRs stay; locked SRs open again (if the raid hasn't started yet) and lock at the new time. You can announce the new date in guild chat.")
    self.rClose = add("Close raid", 110, function() UI:CloseRaid() end, "primary")

    self.rPage = p
    -- filter: iba hráči, ktorí majú SR na vybraný item (koľko ľudí SR-lo konkrétny item)
    self.rFilter = W.Btn(p, "Item: all", 200, function(btn) UI:RaidFilterMenu(btn) end, nil, 22)
    -- textové hľadanie: časť mena itemu (alebo hráča), aj shift-klik link
    self.rRC = W.Btn(p, "Ready check", 100, function() ns.RaidCheck:Start() end, nil, 22)
    W.Tip(self.rRC, "Ready check", "Starts a ready check (group leader or assistant). You get an overview of buffs and consumables: flask, elixirs, food, weapon oil / stone (players with GuildSR), world buffs and missing class buffs. Players see in chat what they are missing.")
    self.rBuffs = W.Btn(p, "Buffs", 64, function() ns.RaidCheck:Toggle() end, nil, 22)
    W.Tip(self.rBuffs, "Buff overview", "Opens / closes the overview of buffs and consumables in your group (raid leader and assistants). It also opens by itself on a ready check - you can turn that off in Settings.")
    self.rSearch = W.EditBox(p, 200, "Search item or player")
    self.rSearch:SetHeight(22)
    self.rSearch:HookScript("OnTextChanged", function(eb, user)
        -- text z kódu (napr. Shift-klik na predmet) tiež filtruje; iba prázdne nastavenie z kódu nie
        if user == false and eb:GetText() == "" then return end
        UI.rFilterItem = nil -- text a výber zo zoznamu sa nemiešajú
        UI:Refresh()
    end)
    UI:RegisterLinkTarget(self.rSearch)
    self.rInfo = W.Label(p, "", "GameFontHighlightSmall", C.muted)
    self.rInfo:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -176)

    self.rScroll = W.Scroll(p)
    self.rScroll:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -196)
    self.rScroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -12, 22)
    self.rCards = {}
    self.rAwardRows = {}
end

function UI:ManagerMenu(anchor)
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    -- raid leader je nastavený a ja nie som on: môžem raid iba prevziať (zástup)
    if ns:Leader() and not ns:IsSource() then
        local me = ns.PlayerName()
        local entries = {}
        if not raid.manager then
            table.insert(entries, { text = "Take over this raid (" .. me .. ")", fn = function()
                ns:DoOp({ op = "manager", id = raid.id, name = me })
            end })
        elseif ns.SameName(raid.manager, me) then
            table.insert(entries, { text = H.muted .. "You run this raid. The data owner (" .. ns:Leader() .. ") closes it later.|r", fn = function() end })
        else
            table.insert(entries, { text = H.muted .. raid.manager .. " runs this raid.|r", fn = function() end })
        end
        self:ShowMenu(anchor, entries)
        return
    end
    if raid.status ~= "locked" and not raid.manager and not ns:Leader() then
        ns:Print("Lock the SRs first, then pick the raid lead.", "important")
        return
    end
    local names, me = {}, ns.PlayerName()
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do
        if ns:IsOfficer(m.name) then table.insert(names, m.name) end
    end
    local hasMe = false
    for _, n in ipairs(names) do if n == me then hasMe = true end end
    if not hasMe and ns:IsOfficer() then table.insert(names, me) end
    table.sort(names)
    local entries = {}
    for _, n in ipairs(names) do
        table.insert(entries, { text = ns:ClassColorName(n) .. (n == me and ("  " .. H.muted .. "(me)|r") or ""), checked = raid.manager == n,
            fn = function() ns:DoOp({ op = "manager", id = raid.id, name = n }) end })
    end
    table.insert(entries, { text = H.muted .. "None - every officer can manage|r", checked = raid.manager == nil,
        fn = function() ns:DoOp({ op = "manager", id = raid.id }) end })
    self:ShowMenu(anchor, entries)
end

function UI:StatusMenu(anchor, raidId, name)
    local r = ns:GetRaid(raidId)
    if not r then return end
    local cur = r.attendance[name]
    local entries = {}
    for _, s in ipairs(ns.ATT_ORDER) do
        table.insert(entries, { text = ns.ATT_LABEL[s], checked = cur == s, fn = function()
            ns:DoOp({ op = "attend", id = raidId, name = name, status = s })
        end })
    end
    table.insert(entries, { text = H.muted .. "(clear)|r", checked = cur == nil, fn = function()
        ns:DoOp({ op = "attend", id = raidId, name = name })
    end })
    self:ShowMenu(anchor, entries)
end

---------------------------------------------------------------------------
-- Karta hráča
---------------------------------------------------------------------------
local function Card(parent)
    local c = CreateFrame("Frame", nil, parent)
    W.Skin(c, C.panel, C.border)
    c.cls = W.ClassIcon(c, 34)
    c.cls:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -12)
    c.name = W.Label(c, "", "GameFontNormalLarge")
    c.name:SetPoint("TOPLEFT", c.cls, "TOPRIGHT", 10, -1)
    c.sub = W.Label(c, "", "GameFontHighlightSmall", C.muted)
    c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
    c.edit = W.Btn(c, "Edit SR", 70, nil, nil, 22)
    c.edit:SetPoint("TOPRIGHT", c, "TOPRIGHT", -12, -12)
    c.status = W.Btn(c, "", 96, nil, nil, 22)
    c.status:SetPoint("RIGHT", c.edit, "LEFT", -6, 0)
    c.statusPill = W.Pill(c, 80, 22)
    c.statusPill:SetPoint("TOPRIGHT", c, "TOPRIGHT", -12, -12)
    c.items = {}
    return c
end

local function CardItem(card, i)
    local it = card.items[i]
    if it then return it end
    it = CreateFrame("Frame", nil, card)
    it:SetHeight(24)
    it:EnableMouse(true)
    it.icon = W.ItemIcon(it, 20)
    it.icon:SetPoint("LEFT", it, "LEFT", 0, 0)
    it.name = W.Label(it, "", "GameFontHighlightSmall")
    it.name:SetPoint("LEFT", it.icon, "RIGHT", 8, 0)
    it.name:SetWordWrap(false)
    it.bonus = W.Label(it, "", "GameFontHighlight")
    it.bonus:SetPoint("RIGHT", it, "RIGHT", 0, 0)
    it.name:SetPoint("RIGHT", it.bonus, "LEFT", -8, 0)
    it:SetScript("OnEnter", function(self)
        if self.itemID then GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetItemByID(self.itemID) GameTooltip:Show() end
    end)
    it:SetScript("OnLeave", function() GameTooltip:Hide() end)
    card.items[i] = it
    return it
end

function UI:RefreshRaid()
    if not self.rScroll then return end
    local raid = ns:GetRaid(self.selectedRaid)
    if raid and raid.pug and not ns:IsOfficer() then raid = nil end -- PUG má vlastnú záložku
    local canManage = ns:IsOfficer() and ns:CanManage(raid)
    local closed = raid and raid.status == "closed"
    local h = self.rh
    h.chip:SetText(self:RaidChipText(raid))

    local hasRaid = raid ~= nil
    -- bežní hráči vidia raid iba na čítanie (kto má aké SR, kto bol na raide) - bez tlačidiel
    local officer = ns:IsOfficer()
    self.rEmpty:SetShown(not hasRaid)
    self.rCreate:SetShown(not hasRaid and officer)
    self.rRH:SetShown(not hasRaid and officer and ns:IsSource())
    for _, el in ipairs({ self.rBar, self.rInfo, self.rScroll, self.rNone }) do
        el:SetShown(hasRaid)
    end
    for _, el in ipairs({ self.rSync, self.rLoad, self.rLock, self.rAnnounce, self.rAdd, self.rApplySU, self.rManager, self.rMove, self.rClose }) do
        el:SetShown(hasRaid and officer)
    end
    -- bez tlačidiel posunúť zoznam vyššie
    local top = officer and 0 or 36
    self.rInfo:ClearAllPoints()
    self.rInfo:SetPoint("TOPLEFT", self.rPage, "TOPLEFT", 20, -176 + top)
    self.rFilter:ClearAllPoints()
    self.rFilter:SetPoint("TOPRIGHT", self.rPage, "TOPRIGHT", -20, -171 + top)
    self.rFilter:SetShown(hasRaid)
    self.rSearch:ClearAllPoints()
    self.rSearch:SetPoint("RIGHT", self.rFilter, "LEFT", -6, 0)
    self.rSearch:SetShown(hasRaid)
    self.rRC:ClearAllPoints()
    local lead = IsInGroup() and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) and true or false
    self.rBuffs:ClearAllPoints()
    self.rBuffs:SetPoint("RIGHT", self.rSearch, "LEFT", -6, 0)
    self.rBuffs:SetShown(IsInGroup() and (lead or ns.RaidCheck:CanView()) and true or false)
    self.rRC:SetPoint("RIGHT", self.rBuffs, "LEFT", -6, 0)
    self.rRC:SetShown(lead)
    self.rScroll:ClearAllPoints()
    self.rScroll:SetPoint("TOPLEFT", self.rPage, "TOPLEFT", 16, -196 + top)
    self.rScroll:SetPoint("BOTTOMRIGHT", self.rPage, "BOTTOMRIGHT", -12, 22)
    for _, l in pairs(self.rLegend) do l.sw:SetShown(hasRaid) l.lbl:SetShown(hasRaid) end
    if not raid then
        h.crumb:SetText("Raid")
        h.sub:SetText(officer and "Attendance and SRs" or "View only")
        self.rEmpty:SetText(officer and "No raid selected. Plan one in the Officer tab, or pick one with the button at the top right."
            or "No raid selected. Pick one with the button at the top right.")
        return
    end
    local section = (ns.LootData[raid.instance] and (ns.LootData[raid.instance].size or 0) >= 10) and "Raids" or "Dungeons"
    h.crumb:SetText(string.format("%s  >  %s  >  %s%s|r", section, ns.Loot:InstanceName(raid.instance), H.text, date("%a %d.%m. %H:%M", ns.RaidDate(raid))))

    for _, b in ipairs({ self.rSync, self.rLoad, self.rLock, self.rAnnounce, self.rAdd, self.rApplySU, self.rMove, self.rClose }) do
        b:SetShown(not closed and officer)
        b:SetEnabled(canManage)
    end
    -- raid (body) zatvára iba raid leader; zástupca raid len vedie
    if ns:Leader() and not ns:IsSource() then self.rClose:SetEnabled(false) end
    self.rManager:SetShown(not closed and officer)
    self.rManager:SetText("Raid lead: " .. (raid.manager and raid.manager:match("^(%S+)") or "none"))
    local canTake = ns:Leader() and ns:IsOfficer() and not raid.manager
    self.rManager:SetEnabled((canManage and (raid.status == "locked" or raid.manager ~= nil or ns:Leader() ~= nil)) or canTake)
    self.rLock:SetText(raid.status == "locked" and "Unlock SR" or "Lock SR")

    local st = ns:S()
    local change = {}
    if closed then
        for _, e in ipairs(st.log or {}) do
            if e.raid == raid.id and e.name and e.item then
                local k = e.name .. ":" .. e.item
                if not change[k] then change[k] = { old = e.old } end
                change[k].new = e.new
            end
        end
    end

    -- hráči
    local names = {}
    for n in pairs(raid.sr) do names[n] = true end
    for n in pairs(raid.attendance) do names[n] = true end
    local players = {}
    -- filter podľa itemu (pre tento raid)
    local fItem = self.rFilterItem and self.rFilterItem.raid == raid.id and self.rFilterItem.id or nil
    local fCount = 0
    -- textové hľadanie: link -> presný item, inak časť mena itemu alebo hráča
    local q = strtrim(self.rSearch:GetText() or "")
    local qLink = q:match("item:(%d+)")
    if qLink and not fItem then fItem = tonumber(qLink) q = "" end
    q = q:lower()
    local function textMatch(n, items)
        if q == "" then return true end
        if n:lower():find(q, 1, true) then return true end
        for _, id in ipairs(items) do
            local nm = ns.Loot:ItemName(id)
            if nm and nm:lower():find(q, 1, true) then return true end
        end
        return false
    end
    for n in pairs(names) do
        local status = raid.attendance[n]
        if closed and raid.result then status = raid.result[n] or status end
        local items = raid.sr[n] or {}
        local keep = textMatch(n, items)
        if keep and fItem then
            keep = false
            for _, id in ipairs(items) do if id == fItem then keep = true end end
            if keep then fCount = fCount + 1 end
        end
        if keep then table.insert(players, { name = n, status = status, items = items }) end
    end
    if fItem then
        self.rFilter:SetText("Item: " .. (ns.Loot:ItemName(fItem) or ("#" .. fItem)))
    else
        self.rFilter:SetText("Item: all")
    end
    table.sort(players, function(a, b)
        local sa, sb = STATUS_SORT[a.status or ""] or 9, STATUS_SORT[b.status or ""] or 9
        if sa ~= sb then return sa < sb end
        return a.name < b.name
    end)

    local counts = { present = 0, late = 0, bench = 0, excused = 0, noshow = 0, none = 0 }
    local srPlayers = 0
    for _, pl in ipairs(players) do
        local k = (pl.status and counts[pl.status]) and pl.status or "none"
        counts[k] = counts[k] + 1
        if #pl.items > 0 then srPlayers = srPlayers + 1 end
    end
    if fItem then
        h.sub:SetText(string.format("%s  ·  %s  reserved by %d player%s", officer and "Raid roster" or "View only",
            ns.ItemColored(fItem), fCount, fCount == 1 and "" or "s"))
    elseif q ~= "" then
        h.sub:SetText(string.format("%s  ·  \"%s\": %d player%s", officer and "Raid roster" or "View only",
            q, #players, #players == 1 and "" or "s"))
    else
        h.sub:SetText(string.format("%s  ·  %d players  ·  %d with SR  ·  %d SR per player", officer and "Raid roster" or "View only",
            #players, srPlayers, raid.srCount))
    end

    -- lišta dochádzky
    local total = math.max(1, #players)
    local bw = self.rBar:GetWidth()
    if not bw or bw <= 0 then bw = 900 end
    local x = 0
    for _, key in ipairs({ "present", "late", "bench", "excused", "noshow", "none" }) do
        local seg = self.rSegs[key]
        local w = bw * counts[key] / total
        seg:ClearAllPoints()
        if w > 0 then
            seg:SetPoint("TOPLEFT", self.rBar, "TOPLEFT", x, 0)
            seg:SetPoint("BOTTOMLEFT", self.rBar, "BOTTOMLEFT", x, 0)
            seg:SetWidth(w)
            seg:Show()
        else
            seg:Hide()
        end
        x = x + w
    end
    for key, l in pairs(self.rLegend) do l.lbl:SetText(STATUS_TEXT[key] .. " " .. counts[key]) end
    self.rNone:SetText(counts.none > 0 and not closed and officer
        and (H.yellow .. counts.none .. " without status (signed up = Bench, otherwise No-show on close)|r") or "")

    if closed then
        self.rInfo:SetText(string.format("Closed %s - points applied. Each item shows the change and (bonus before -> after).", date("%d.%m. %H:%M", raid.closedAt or 0)))
    elseif not officer then
        self.rInfo:SetText((raid.status == "locked" and "SRs are locked." or "SRs are open.")
            .. (raid.manager and ("  Raid run by " .. raid.manager .. ".") or "") .. "  Attendance is set by the raid lead.")
    elseif raid.manager and not canManage then
        self.rInfo:SetText(H.yellow .. "Managed by " .. raid.manager .. " - view only.|r")
    else
        self.rInfo:SetText(raid.status == "locked" and "SRs are locked." or "SRs are open - players can still change them.")
    end

    -- karty v dvoch stĺpcoch
    local content = self.rScroll.content
    local cw = content:GetWidth()
    if not cw or cw < 100 then cw = 1000 end
    local colW = (cw - 12) / 2
    local colY = { 0, 0 }
    local a = self:Accent()
    for i, pl in ipairs(players) do
        local card = self.rCards[i]
        if not card then card = Card(content) self.rCards[i] = card end
        local col = (colY[1] <= colY[2]) and 1 or 2
        local nItems = math.max(1, #pl.items)
        local ch = 58 + nItems * 26 + 6
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", content, "TOPLEFT", (col - 1) * (colW + 12), -colY[col])
        card:SetSize(colW, ch)
        colY[col] = colY[col] + ch + 10

        W.SetClassIcon(card.cls, pl.name)
        local cc = W.ClassColor(pl.name)
        card.name:SetText(pl.name)
        card.name:SetTextColor(cc[1], cc[2], cc[3])
        card.sub:SetText(W.ClassName(pl.name))
        local raidId, name = raid.id, pl.name
        if canManage and not closed then
            card.status:Show() card.edit:Show() card.statusPill:Hide()
            card.status:SetText(STATUS_TEXT[pl.status] or "no status")
            card.status:SetScript("OnClick", function(btn) UI:StatusMenu(btn, raidId, name) end)
            local sc = SEG_COLOR[pl.status or "none"]
            card.status.bgTex:SetColorTexture(sc[1] * 0.35, sc[2] * 0.35, sc[3] * 0.35, 1)
            W.SetBorderColor(card.status, { sc[1] * 0.7, sc[2] * 0.7, sc[3] * 0.7, 1 })
            card.edit:SetScript("OnClick", function()
                UI.srTarget = (name ~= ns.PlayerName()) and name or nil
                UI:SelectRaid(raidId)
                UI.page = "sr"
                UI:Refresh()
            end)
        else
            card.status:Hide() card.edit:Hide() card.statusPill:Show()
            W.SetPill(card.statusPill, STATUS_TEXT[pl.status] or "no status", STATUS_KIND[pl.status] or "muted")
        end

        for j, it in ipairs(card.items) do it:Hide() end
        if #pl.items == 0 then
            local it = CardItem(card, 1)
            it:ClearAllPoints()
            it:SetPoint("TOPLEFT", card, "TOPLEFT", 56, -56)
            it:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -56)
            it.itemID = nil
            it.icon:Hide()
            it.name:SetText(H.muted .. "no SR|r")
            it.bonus:SetText("")
            it:Show()
        else
            for j, id in ipairs(pl.items) do
                local it = CardItem(card, j)
                it:ClearAllPoints()
                it:SetPoint("TOPLEFT", card, "TOPLEFT", 56, -56 - (j - 1) * 26)
                it:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -56 - (j - 1) * 26)
                it.itemID = id
                it.icon:Show()
                W.SetItemIcon(it.icon, id)
                local won = raid.awarded[name .. ":" .. id]
                it.name:SetText(ns.ItemColored(id) .. (won and ("  " .. H.green .. "(won)|r") or ""))
                local chg = change[name .. ":" .. id]
                if chg then
                    local function fmt(v) return v and ("+" .. v) or "-" end
                    local col2 = (chg.new or 0) > (chg.old or 0) and H.green or (((chg.new or 0) < (chg.old or 0)) and H.red or H.muted)
                    local delta = (chg.new or 0) - (chg.old or 0)
                    local dtxt = delta > 0 and ("+" .. delta) or (delta < 0 and tostring(delta) or "0")
                    if chg.new == nil and chg.old then dtxt = "reset" end
                    it.bonus:SetText(string.format("%s%s|r  %s(%s -> %s)|r", col2, dtxt, H.muted, fmt(chg.old), fmt(chg.new)))
                else
                    local b = ns.Points.Get(st, name, raid.instance, id)
                    it.bonus:SetText((b > 0 and H.green or H.muted) .. "+" .. b .. "|r")
                end
                it:Show()
            end
        end
        card:Show()
    end
    for i = #players + 1, #self.rCards do self.rCards[i]:Hide() end

    -- pridelené itemy
    local y = math.max(colY[1], colY[2])
    local nr = 0
    if #raid.awards > 0 then
        nr = 1
        local hdr = self.rAwardRows[1]
        if not hdr then
            hdr = W.Label(content, "", "GameFontNormal")
            self.rAwardRows[1] = hdr
        end
        hdr:ClearAllPoints()
        hdr:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -(y + 8))
        hdr:SetText("Awarded items")
        hdr:Show()
        y = y + 30
        for _, aw in ipairs(raid.awards) do
            nr = nr + 1
            local row = self.rAwardRows[nr]
            if not row then
                row = CreateFrame("Frame", nil, content)
                row:SetHeight(26)
                row.icon = W.ItemIcon(row, 20)
                row.icon:SetPoint("LEFT", 2, 0)
                row.text = W.Label(row, "", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
                self.rAwardRows[nr] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
            row:SetHeight(26)
            W.SetItemIcon(row.icon, aw.item)
            local how = aw.sr and aw.roll and string.format("SR roll %d + %d = %d", aw.roll, aw.bonus or 0, aw.roll + (aw.bonus or 0))
                or (aw.roll and ((aw.os and "OS roll " or "MS roll ") .. aw.roll)) or ("awarded by " .. tostring(aw.by or "officer"))
            row.text:SetText(string.format("%s  ->  %s   %s%s|r", ns.ItemColored(aw.item), ns:ClassColorName(aw.name), H.muted, how))
            row:Show()
            y = y + 28
        end
    end
    for i = nr + 1, #self.rAwardRows do self.rAwardRows[i]:Hide() end
    self.rScroll:SetContentHeight(y + 10)
end

function UI:LoadPresent()
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then ns:Print("Plan a raid first (Officer tab).", "important") return end
    if raid.status == "closed" then ns:Print("This raid is already closed.", "important") return end
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    local map = {}
    for i = 1, GetNumGroupMembers() do
        local name, online
        if IsInRaid() then
            local n, _, _, _, _, _, _, isOnline = GetRaidRosterInfo(i)
            name, online = n, isOnline
        else
            local unit = (i == GetNumGroupMembers()) and "player" or ("party" .. i)
            name, online = UnitName(unit), UnitIsConnected(unit)
        end
        name = ns.Short(name)
        -- kto je v raide, je prítomný: aj keď ho prihlášky označili Can't come (Excused) alebo Bench
        local cur = name and raid.attendance[name]
        if name and not ns.IsSecret(name) and online and (not cur or cur == "excused" or cur == "bench") then map[name] = "present" end
    end
    ns:DoOp({ op = "attendBulk", id = raid.id, map = map })
end

function UI:CloseRaid()
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    -- hráči bez statusu: prihlásení dostanú Bench, ostatní s SR No-show
    local toBench, toNoShow = {}, {}
    for n, items in pairs(raid.sr) do
        if #items > 0 and not raid.attendance[n] then
            local su = raid.signups and raid.signups[n]
            if su and (su.status == "signed" or su.status == "bench") then table.insert(toBench, n)
            elseif not su then table.insert(toNoShow, n) end
        end
    end
    for n, su in pairs(raid.signups or {}) do
        if not raid.attendance[n] and not (raid.sr[n] and #raid.sr[n] > 0) and (su.status == "signed" or su.status == "bench") then
            table.insert(toBench, n)
        end
    end
    table.sort(toBench) table.sort(toNoShow)
    local text = "Close the raid and recalculate points?\n\nThis cannot be undone."
    if #toNoShow > 0 then
        text = text .. "\n\n" .. H.yellow .. "SR, not signed up, no status (No-show -" .. ns:S().config.noShowPenalty .. ", unless they were in a parallel group at the same time):|r\n" .. table.concat(toNoShow, ", ")
    end
    if #toBench > 0 then
        text = text .. "\n\n" .. H.yellow .. "Signed up but no status (will get Bench):|r\n" .. table.concat(toBench, ", ")
            .. "\n" .. H.muted .. "If someone did not come without notice, mark them No-show first.|r"
    end
    W.Confirm(text, function()
        if ns:DoOp({ op = "close", id = raid.id }) then
            -- výsledok (raid + body) pošleme všetkým, aby mali rovnaké body aj pri trochu iných dátach
            local closed = ns:GetRaid(raid.id)
            if closed then
                ns:DoOp({ op = "closesync", id = raid.id, data = ns.Points.ExportClose(ns:S(), closed) })
            end
            ns:Print("Raid closed, points recalculated and sent to the guild.")
        end
    end)
end

-- Menu filtra: všetky SR itemy raidu s počtom hráčov (najviac SR-nuté hore)
function UI:RaidFilterMenu(anchor)
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    local count = {}
    for _, items in pairs(raid.sr or {}) do
        for _, id in ipairs(items) do count[id] = (count[id] or 0) + 1 end
    end
    local list = {}
    for id, n in pairs(count) do table.insert(list, { id = id, n = n }) end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return (ns.Loot:ItemName(a.id) or "") < (ns.Loot:ItemName(b.id) or "")
    end)
    local cur = self.rFilterItem and self.rFilterItem.raid == raid.id and self.rFilterItem.id or nil
    local entries = {
        { text = "All items (everyone)", checked = cur == nil, fn = function()
            UI.rFilterItem = nil
            UI.rSearch:SetText("")
            UI:Refresh()
        end },
    }
    for i, e in ipairs(list) do
        if i > 30 then break end -- menu sa musí zmestiť na obrazovku
        table.insert(entries, {
            text = string.format("%s  %s(%d)|r", ns.ItemColored(e.id), H.muted, e.n),
            checked = cur == e.id,
            fn = function()
                UI.rFilterItem = { raid = raid.id, id = e.id }
                UI.rSearch:SetText("")
                UI:Refresh()
            end,
        })
    end
    if #list == 0 then
        table.insert(entries, { text = H.muted .. "Nobody has an SR in this raid yet.|r", fn = function() end })
    end
    self:ShowMenu(anchor, entries)
end
