-- GuildSR - záložka Points (v0.3): rebríček "kto je na rade" pre každý item
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX

local LEFT_W = 420

function UI:BuildPointsPage(p)
    self.ph = self:PageHeader(p, false)
    self.ph.title:SetText("Item leaderboard")
    self.ph.sub:SetText("Who is next in line for each item")
    self.pHist = W.Btn(p, "Change history", 130, function()
        UI.showHistory = not UI.showHistory
        UI:Refresh()
    end, nil, 26)
    self.pHist:SetPoint("TOPRIGHT", p, "TOPRIGHT", -40, -12)

    self.pInstBtns = {}
    local x = 20
    for _, key in ipairs(ns.Loot:Instances()) do
        local d = ns.LootData[key]
        if (d.size or 0) >= 10 then
            local short = key == "UBRS" and "UBRS" or d.name:gsub("^The ", "")
            local w = math.max(90, #short * 7 + 24)
            local b = W.Btn(p, short, w, function() UI.pointsInst = key UI.pointsItem = nil UI:Refresh() end, nil, 24)
            b:SetPoint("TOPLEFT", p, "TOPLEFT", x, -96)
            x = x + w + 6
            self.pInstBtns[key] = b
        end
    end
    -- dungeony: jedno tlačidlo s menu (je ich veľa)
    self.pDungeonBtn = W.Btn(p, "Dungeons", 190, function(btn)
        UI:InstanceMenu(btn, UI.pointsInst, function(key) UI.pointsInst = key UI.pointsItem = nil UI:Refresh() end, "Dungeons")
    end, nil, 24)
    self.pDungeonBtn:SetPoint("TOPLEFT", p, "TOPLEFT", x, -96)

    -- vľavo zoznam itemov
    self.pScroll = W.Scroll(p)
    self.pScroll:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -132)
    self.pScroll:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16, 22)
    self.pScroll:SetWidth(LEFT_W)
    self.pRows = {}

    -- vpravo poradie
    local rp = W.Panel(p)
    rp:SetPoint("TOPLEFT", p, "TOPLEFT", LEFT_W + 32, -132)
    rp:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -16, 22)
    self.pRight = rp
    rp.icon = W.ItemIcon(rp, 52)
    rp.icon:SetPoint("TOPLEFT", rp, "TOPLEFT", 20, -20)
    rp.name = W.Label(rp, "", "GameFontNormalLarge")
    rp.name:SetPoint("TOPLEFT", rp.icon, "TOPRIGHT", 12, -4)
    rp.sub = W.Label(rp, "", "GameFontHighlightSmall", C.muted)
    rp.sub:SetPoint("TOPLEFT", rp.name, "BOTTOMLEFT", 0, -6)
    rp.empty = W.Label(rp, "", "GameFontHighlight", C.muted)
    rp.empty:SetPoint("CENTER")
    rp.rankScroll = W.Scroll(rp)
    rp.rankScroll:SetPoint("TOPLEFT", rp, "TOPLEFT", 16, -90)
    rp.rankScroll:SetPoint("BOTTOMRIGHT", rp, "BOTTOMRIGHT", -10, 40)
    rp.ranks = {}
    rp.foot = W.Label(rp, "", "GameFontHighlightSmall", C.muted)
    rp.foot:SetPoint("BOTTOMLEFT", rp, "BOTTOMLEFT", 20, 14)

    -- história zmien (prepína ľavý zoznam)
    self.pHistList = W.CreateList(p, { { w = 120 }, { w = 260 }, { w = 90 }, { w = 220 } }, nil, 28)
    self.pHistList.sf:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -132)
    self.pHistList.sf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -16, 22)
end

local function ItemRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(48)
    W.Skin(r, C.panel, C.border)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.04)
    r.icon = W.ItemIcon(r, 32)
    r.icon:SetPoint("LEFT", 8, 0)
    r.name = W.Label(r, "", "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -1)
    r.name:SetWidth(LEFT_W - 160)
    r.name:SetWordWrap(false)
    r.sub = W.Label(r, "", "GameFontHighlightSmall", C.muted)
    r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
    r.top = W.Label(r, "", "GameFontHighlight", C.green)
    r.top:SetPoint("RIGHT", r, "RIGHT", -12, 0)
    return r
end

local function RankRow(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(58)
    r.rank = W.Label(r, "", "GameFontNormalLarge")
    r.rank:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -4)
    r.cls = W.ClassIcon(r, 20)
    r.cls:SetPoint("TOPLEFT", r, "TOPLEFT", 44, -4)
    r.name = W.Label(r, "", "GameFontHighlight")
    r.name:SetPoint("LEFT", r.cls, "RIGHT", 8, 0)
    r.pts = W.Label(r, "", "GameFontNormalLarge", C.green)
    r.pts:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -4)
    r.edit = W.Btn(r, "Edit", 48, nil, nil, 20)
    r.edit:SetPoint("RIGHT", r.pts, "LEFT", -10, 0)
    r.bar = W.Bar(r, 8)
    r.bar:SetPoint("TOPLEFT", r, "TOPLEFT", 44, -32)
    r.bar:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -32)
    r.note = W.Label(r, "", "GameFontHighlightSmall", C.muted)
    r.note:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 0, -5)
    return r
end

function UI:RefreshPoints()
    if not self.pScroll then return end
    local st = ns:S()
    local officer = ns:IsOfficer()
    if not self.pointsInst then
        local r = ns:GetRaid(self.selectedRaid)
        self.pointsInst = r and r.instance or ns.Loot:Instances()[1]
    end
    local inst = self.pointsInst
    for key, b in pairs(self.pInstBtns) do W.SetActive(b, key == inst) end
    local isDungeon = (ns.LootData[inst] and (ns.LootData[inst].size or 0) < 10)
    self.pDungeonBtn:SetText(isDungeon and (ns.Loot:InstanceName(inst) .. "  v") or "Dungeons  v")
    W.SetActive(self.pDungeonBtn, isDungeon)
    self.ph.crumb:SetText("Points  >  " .. H.text .. ns.Loot:InstanceName(inst) .. "|r")
    self.pHist:SetText(self.showHistory and "Leaderboard" or "Change history")

    self.pScroll:SetShown(not self.showHistory)
    self.pRight:SetShown(not self.showHistory)
    self.pHistList.sf:SetShown(self.showHistory)

    if self.showHistory then
        self.ph.sub:SetText("Recent point changes (newest first)")
        local data = {}
        for i = #st.log, math.max(1, #st.log - 300), -1 do
            local e = st.log[i]
            if e.inst == inst then
                local chg = string.format("%s -> %s", e.old and tostring(e.old) or "-", e.new and tostring(e.new) or "-")
                table.insert(data, { itemID = e.item,
                    cols = { ns:ClassColorName(e.name or "?"), e.item and ns.ItemColored(e.item) or "", chg,
                        H.muted .. date("%d.%m. ", e.t or 0) .. tostring(e.reason or "") .. "|r" } })
            end
        end
        if #data == 0 then table.insert(data, { wide = true, cols = { H.muted .. "No changes yet.|r" } }) end
        self.pHistList:SetData(data)
        return
    end
    self.ph.sub:SetText("Who is next in line for each item")

    -- itemy s bodmi v inštancii
    local byItem = {}
    for name, pl in pairs(st.players) do
        local b = pl.bonus and pl.bonus[inst]
        if b then
            for id, pts in pairs(b) do
                byItem[id] = byItem[id] or {}
                table.insert(byItem[id], { name = name, pts = pts, miss = pl.miss and pl.miss[inst] or 0 })
            end
        end
    end
    local items = {}
    for id, list in pairs(byItem) do
        table.sort(list, function(a, b) if a.pts ~= b.pts then return a.pts > b.pts end return a.name < b.name end)
        table.insert(items, { id = id, list = list, top = list[1] and list[1].pts or 0 })
    end
    table.sort(items, function(a, b)
        if a.top ~= b.top then return a.top > b.top end
        return #a.list > #b.list
    end)
    if not self.pointsItem and items[1] then self.pointsItem = items[1].id end

    local content = self.pScroll.content
    local a = self:Accent()
    local y = 0
    local selected
    for i, it in ipairs(items) do
        local r = self.pRows[i]
        if not r then r = ItemRow(content) self.pRows[i] = r end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
        r:SetHeight(48)
        W.SetItemIcon(r.icon, it.id)
        r.name:SetText(ns.ItemColored(it.id))
        r.sub:SetText(string.format("%d player%s with points", #it.list, #it.list == 1 and "" or "s"))
        r.top:SetText("top +" .. it.top)
        local id = it.id
        if id == self.pointsItem then
            selected = it
            r.bgTex:SetColorTexture(a[1] * 0.18, a[2] * 0.18, a[3] * 0.22, 1) W.SetBorderColor(r, a)
        else
            W.Fill(r.bgTex, C.panel) W.SetBorderColor(r, C.border)
        end
        r:SetScript("OnClick", function() UI.pointsItem = id UI:RefreshPoints() end)
        r:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetItemByID(id) GameTooltip:Show() end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:Show()
        y = y + 54
    end
    for i = #items + 1, #self.pRows do self.pRows[i]:Hide() end
    self.pScroll:SetContentHeight(y)

    -- poradie vpravo
    local rp = self.pRight
    local has = selected ~= nil
    rp.icon:SetShown(has) rp.name:SetShown(has) rp.sub:SetShown(has) rp.rankScroll:SetShown(has) rp.foot:SetShown(has)
    rp.empty:SetShown(not has)
    if not has then
        rp.empty:SetText("Nobody has points in " .. ns.Loot:InstanceName(inst) .. " yet.\nPoints appear after the first closed raid.")
        return
    end
    local id = selected.id
    W.SetItemIcon(rp.icon, id)
    rp.name:SetText(ns.ItemColored(id))
    local drops = 0
    for _, r in pairs(st.raids) do
        for _, aw in ipairs(r.awards or {}) do if aw.item == id then drops = drops + 1 end end
    end
    rp.sub:SetText(string.format("%s  ·  %s  ·  awarded %dx so far", ns.Loot:BossOf(inst, id) or "?", W.ItemSlotText(id), drops))
    local per = st.config.bonusPerRaid or 100
    local top = math.max(per, selected.top)
    local rc = rp.rankScroll.content
    local ry = 0
    for i, e in ipairs(selected.list) do
        local r = rp.ranks[i]
        if not r then r = RankRow(rc) rp.ranks[i] = r end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", rc, "TOPLEFT", 0, -ry)
        r:SetPoint("TOPRIGHT", rc, "TOPRIGHT", 0, -ry)
        r:SetHeight(58)
        r.rank:SetText((i == 1 and H.yellow or H.text) .. "#" .. i .. "|r")
        W.SetClassIcon(r.cls, e.name)
        local c = W.ClassColor(e.name)
        r.name:SetText(e.name)
        r.name:SetTextColor(c[1], c[2], c[3])
        r.pts:SetText("+" .. e.pts)
        W.SetBar(r.bar, e.pts / top, i == 1 and { 0.98, 0.8, 0.08 } or self:Accent())
        local n = per > 0 and math.floor(e.pts / per + 0.5) or 0
        local note = e.pts > 0 and string.format("about %d raid%s", n, n == 1 and "" or "s") or "first SR"
        if e.miss > 0 then note = note .. "   " .. H.yellow .. "absences in a row: " .. e.miss .. "|r" end
        r.note:SetText(note)
        if officer then
            r.edit:Show()
            local nm, pts = e.name, e.pts
            r.edit:SetScript("OnClick", function()
                W.Ask(string.format("New points for %s (empty = delete):", nm), tostring(pts), function(txt)
                    txt = strtrim(txt or "")
                    local v = tonumber(txt)
                    if txt ~= "" and not v then
                        ns:Print("\"" .. txt .. "\" is not a number - points not changed.", "important")
                        return
                    end
                    ns:DoOp({ op = "adjust", name = nm, inst = inst, item = id, value = v })
                end)
            end)
        else
            r.edit:Hide()
        end
        r:Show()
        ry = ry + 62
    end
    for i = #selected.list + 1, #rp.ranks do rp.ranks[i]:Hide() end
    rp.rankScroll:SetContentHeight(ry)
    rp.foot:SetText("Points grow +" .. per .. " for every raid you attend with the same SR. Winning the item resets them.")
end
