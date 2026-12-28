-- GuildSR - záložka My SR (v0.3): strom raidov s dátumami, itemy s filtrami, detail itemu
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX

local TREE_W, DETAIL_W = 260, 320
local ROW_ITEM, ROW_HEAD = 54, 28
-- zoznam mojich SR a jeho hlavička: svetlejšia modrá, aby sa nezlievali s pozadím
local HDR_BG, DRAWER_BG = { 0.17, 0.22, 0.31, 1 }, { 0.12, 0.15, 0.21, 0.98 }

UI.srFilterCat = "all"

---------------------------------------------------------------------------
-- Kto čo môže nosiť (filter "My class")
---------------------------------------------------------------------------
local ARMOR_MAX = { WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1 }
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local RELIC = { PALADIN = 7, DRUID = 8, SHAMAN = 9 }
local WEAPONS = {
    WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 },
    PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
    HUNTER  = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },
    ROGUE   = { 2, 3, 4, 7, 13, 15, 16, 18 },
    PRIEST  = { 4, 10, 15, 19 },
    SHAMAN  = { 0, 1, 4, 5, 10, 13, 15 },
    MAGE    = { 7, 10, 15, 19 },
    WARLOCK = { 7, 10, 15, 19 },
    DRUID   = { 4, 5, 6, 10, 13, 15 },
}
local JEWELRY = { INVTYPE_FINGER = true, INVTYPE_NECK = true, INVTYPE_TRINKET = true }

local function UsableBy(cls, itemID)
    if not cls then return true end
    local _, _, _, equipLoc, _, classID, subID = ns.ItemInstant(itemID)
    if classID == 2 then
        for _, s in ipairs(WEAPONS[cls] or {}) do if s == subID then return true end end
        return false
    elseif classID == 4 then
        if equipLoc == "INVTYPE_CLOAK" or subID == 0 then return true end
        if subID == 6 then return SHIELD[cls] or false end
        if subID == 7 or subID == 8 or subID == 9 then return RELIC[cls] == subID end
        return subID <= (ARMOR_MAX[cls] or 1)
    end
    return true -- tokeny, recepty a pod.
end

local function Category(itemID)
    local _, _, _, equipLoc, _, classID = ns.ItemInstant(itemID)
    if JEWELRY[equipLoc] then return "jewelry" end
    if classID == 2 then return "weapons" end
    if classID == 4 then return "armor" end
    return "other"
end

---------------------------------------------------------------------------
-- Výber SR (rozpracovaný, kým sa neodošle)
---------------------------------------------------------------------------
function UI:SRTarget()
    local me = ns.PlayerName()
    if self.selectedRaid == "pug" then return me end
    if not self.srTarget or not ns:IsOfficer() then return me end
    return self.srTarget
end

function UI:SelKey(raid)
    return raid.id .. ":" .. self:SRTarget()
end

local function SameList(a, b)
    a, b = a or {}, b or {}
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end

-- Rozpracovaný výber SR. Kým hráč nič nezmenil, ukazuje sa vždy aktuálne uložené SR
-- (napr. keď ho medzitým zmenil raid leader).
function UI:GetSel(raid)
    local key = self:SelKey(raid)
    self.selBase = self.selBase or {}
    local cur = raid.sr[self:SRTarget()] or {}
    local sel = self.sel[key]
    if not sel or (SameList(sel, self.selBase[key]) and not SameList(cur, self.selBase[key])) then
        self.sel[key] = ns.DeepCopy(cur)
        self.selBase[key] = ns.DeepCopy(cur)
    end
    return self.sel[key]
end

-- officer zmenil SR hráča: zahodiť rozpracovaný výber pre tento raid a hráča
function UI:DropSel(raidId, name)
    for key in pairs(self.sel) do
        local id, n = key:match("^(.-):(.*)$")
        if id == raidId and n and ns.SameName(n, name) then
            self.sel[key] = nil
            if self.selBase then self.selBase[key] = nil end
        end
    end
end

function UI:ToggleSel(raid, id)
    local sel = self:GetSel(raid)
    for i = #sel, 1, -1 do
        if sel[i] == id then table.remove(sel, i) self:Refresh() return end
    end
    if #sel >= raid.srCount then
        ns:Print("At most " .. raid.srCount .. " SR on this raid. Remove one first.", "important")
        return
    end
    table.insert(sel, id)
    self.srItem = id
    self:Refresh()
end

-- PUG s "multi SR": ešte jedno SR na ten istý item (= ešte jeden roll)
function UI:AddSel(raid, id)
    local sel = self:GetSel(raid)
    if #sel >= raid.srCount then
        ns:Print("At most " .. raid.srCount .. " SR. Remove one first.", "important")
        return
    end
    table.insert(sel, id)
    self.srItem = id
    self:Refresh()
end

function UI:TargetMenu(anchor)
    local me = ns.PlayerName()
    local raid = self:SRRaid()
    local names, seen = {}, { [me] = true }
    local function add(n)
        n = ns.Short(n)
        if n and not ns.IsSecret(n) and not seen[n] then seen[n] = true table.insert(names, n) end
    end
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do add(m.name) end
    if raid then
        for n in pairs(raid.sr) do add(n) end
        for n in pairs(raid.attendance) do add(n) end
    end
    table.sort(names)
    local cur = self:SRTarget()
    local entries = { { text = "Me (" .. me .. ")", checked = cur == me, fn = function() UI.srTarget = nil UI:Refresh() end } }
    for i, n in ipairs(names) do
        if i > 40 then break end
        local has = raid and raid.sr[n] and #raid.sr[n] > 0
        table.insert(entries, { text = ns:ClassColorName(n) .. (has and ("  " .. H.green .. "(SR)|r") or ""), checked = cur == n,
            fn = function() UI.srTarget = n UI:Refresh() end })
    end
    table.insert(entries, { text = H.yellow .. "Other player...|r", fn = function()
        W.Ask("Player name:", "", function(txt)
            local n = ns.Short(strtrim(txt or ""))
            if n then UI.srTarget = n UI:Refresh() end
        end)
    end })
    self:ShowMenu(anchor, entries)
end

function UI:AckText(raid)
    if raid.pug then return ns.Pug:AckText() end
    local ack = ns:CharDB().ackSR
    local by = ack and ack[raid.id]
    if by then return H.green .. "Confirmed by " .. by .. "|r" end
    if ns.Comm.awaitAck[raid.id] then return H.yellow .. "Sent - waiting for an officer to confirm...|r" end
    return H.red .. "Sent - not confirmed by an officer yet|r"
end

function UI:SubmitSR()
    local raid = self:SRRaid()
    if not raid then return end
    local target = self:SRTarget()
    -- itemy, ktoré officer medzitým odstránil z loot tabuľky, sa vynechajú
    local items = {}
    for _, id in ipairs(self:GetSel(raid)) do
        if ns.Loot:IsInInstance(raid.instance, id) then table.insert(items, id) end
    end
    if raid.pug then
        ns.Pug:SubmitMySR(items)
        self.sel[self:SelKey(raid)] = nil
        self:Refresh()
        return
    end
    local at = ns.Now()
    if ns:DoOp({ op = "sr", id = raid.id, name = target, items = items, at = at }) then
        if target == ns.PlayerName() then
            local chr = ns:CharDB()
            chr.pendingSR[raid.id] = items
            chr.pendingSRAt = chr.pendingSRAt or {}
            chr.pendingSRAt[raid.id] = at
            if ns:IsOfficer() then
                ns:Print("SR saved (" .. #items .. ").", "important")
            else
                ns:Print("SR submitted (" .. #items .. "). Waiting for an officer to confirm...", "important")
                ns.Comm:ExpectAck(raid.id)
            end
        else
            ns:Print("SR for " .. target .. " saved (" .. #items .. ").", "important")
            -- hráč bez addonu sa o zmene dozvie šepotom (s addonom to uvidí sám)
            if not ns.Comm.versions[target] and ns.SendWhisper then
                local names = {}
                for _, id in ipairs(items) do
                    local nm = ns.Loot:ItemName(id)
                    table.insert(names, nm or ("item " .. id))
                end
                ns.SendWhisper("[GuildSR] " .. ns.PlayerName() .. " set your SR for " .. ns.Loot:InstanceName(raid.instance) .. ": "
                    .. (#names > 0 and table.concat(names, ", ") or "none"), target)
            end
        end
        self.sel[self:SelKey(raid)] = nil
    end
    self:Refresh()
end

-- Inštancia, ktorú práve prezerám, a raid (termín), na ktorý dávam SR
function UI:SRInstance()
    if not self.srInst then
        local r = ns:GetRaid(self.selectedRaid)
        self.srInst = r and r.instance or ns.Loot:Instances()[1]
        self.treeOpen[self.srInst] = true
    end
    return self.srInst
end

function UI:SRRaid()
    local r = ns:GetRaid(self.selectedRaid)
    if r and r.instance == self:SRInstance() then return r end
    return nil
end

---------------------------------------------------------------------------
-- Stavba stránky
---------------------------------------------------------------------------
function UI:BuildSRPage(p)
    -- strom vľavo
    local tree = CreateFrame("Frame", nil, p)
    tree:SetPoint("TOPLEFT") tree:SetPoint("BOTTOMLEFT")
    tree:SetWidth(TREE_W)
    local line = W.Line(p, true)
    line:SetPoint("TOPLEFT", tree, "TOPRIGHT") line:SetPoint("BOTTOMLEFT", tree, "BOTTOMRIGHT")
    self.srSearch = W.EditBox(tree, TREE_W - 28, "Search items or bosses")
    self.srSearch:SetPoint("TOPLEFT", tree, "TOPLEFT", 14, -14)
    self.srSearch:HookScript("OnTextChanged", function(eb)
        UI.srFilter = strtrim(eb:GetText() or ""):lower()
        UI:RefreshSR()
    end)
    self.treeScroll = W.Scroll(tree)
    self.srClosedBtn = W.Btn(tree, "Closed raids: hidden", TREE_W - 28, function()
        GuildSRDB.ui.showClosed = not GuildSRDB.ui.showClosed
        UI:RefreshSR()
    end, nil, 22)
    self.srClosedBtn:SetPoint("TOPLEFT", tree, "TOPLEFT", 14, -44)
    self.treeScroll:SetPoint("TOPLEFT", tree, "TOPLEFT", 6, -74)
    self.treeScroll:SetPoint("BOTTOMRIGHT", tree, "BOTTOMRIGHT", -4, 8)
    self.treeRows = {}

    -- stred
    local center = CreateFrame("Frame", nil, p)
    center:SetPoint("TOPLEFT", p, "TOPLEFT", TREE_W + 1, 0)
    center:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -DETAIL_W, 0)
    self.srCenter = center
    self.srCrumb = W.Label(center, "", "GameFontHighlight", C.muted)
    self.srCrumb:SetPoint("TOPLEFT", center, "TOPLEFT", 20, -18)
    self.srFor = W.Btn(center, "SR for: -", 190, function(btn) UI:TargetMenu(btn) end)
    self.srFor:SetPoint("TOPRIGHT", center, "TOPRIGHT", -16, -12)
    self.srTitle = W.Label(center, "", "GameFontNormalHuge", { 0.953, 0.961, 0.973 })
    self.srTitle:SetPoint("TOPLEFT", center, "TOPLEFT", 20, -44)
    self.srSub = W.Label(center, "", "GameFontHighlightSmall", C.muted)
    self.srSub:SetPoint("TOPLEFT", self.srTitle, "BOTTOMLEFT", 0, -6)

    self.srCats = {}
    local cats = { { "all", "All", 44 }, { "weapons", "Weapons", 70 }, { "armor", "Armor", 58 }, { "jewelry", "Jewelry", 64 }, { "class", "My class", 70 } }
    local x = 20
    for _, c in ipairs(cats) do
        local w = c[3]
        local b = W.Btn(center, c[2], w, function() UI.srFilterCat = c[1] UI:RefreshSR() end, nil, 24)
        b:SetPoint("TOPLEFT", center, "TOPLEFT", x, -96)
        x = x + w + 6
        self.srCats[c[1]] = b
    end

    self.itemScroll = W.Scroll(center)
    self.itemScroll:SetPoint("TOPLEFT", center, "TOPLEFT", 16, -130)
    self.itemScroll:SetPoint("BOTTOMRIGHT", center, "BOTTOMRIGHT", -12, 132)
    self.itemRows, self.headRows = {}, {}

    -- spodný panel s postupom: hlavička (klik = vysunie zoznam mojich SR), pruh, počet, stav
    local bp = W.Panel(center)
    bp:SetPoint("BOTTOMLEFT", center, "BOTTOMLEFT", 16, 12)
    bp:SetPoint("BOTTOMRIGHT", center, "BOTTOMRIGHT", -16, 12)
    bp:SetHeight(112)
    self.srBottom = bp
    -- hlavička je "rukoväť" zoznamu: pri vysunutí ide hore spolu s ním (poloha sa nastavuje v BuildResDrawer)
    local hdr = CreateFrame("Button", nil, center)
    hdr:SetHeight(30)
    W.Skin(hdr, HDR_BG, UI:Accent())
    local hl = hdr:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    hdr.arrow = hdr:CreateTexture(nil, "ARTWORK")
    hdr.arrow:SetSize(22, 22)
    hdr.arrow:SetPoint("RIGHT", -8, 0)
    hdr:SetScript("OnClick", function() UI:ToggleResDrawer() end)
    W.Tip(hdr, "Your reserves", "Click to show or hide the items you reserved for this raid.")
    self.srResHdr = hdr
    self.srResLabel = W.Label(hdr, "", "GameFontHighlight")
    self.srResLabel:SetPoint("LEFT", hdr, "LEFT", 12, 0)
    self.srResLabel:SetPoint("RIGHT", hdr.arrow, "LEFT", -8, 0)
    self.srResLabel:SetJustifyH("LEFT")
    self.srResLabel:SetWordWrap(false)
    self.srSubmit = W.Btn(bp, "Submit SR", 130, function() UI:SubmitSR() end, "primary", 36)
    self.srSubmit:SetPoint("RIGHT", bp, "RIGHT", -14, -16)
    self.srRevert = W.Btn(bp, "Revert", 70, function()
        local r = UI:SRRaid()
        if r then UI.sel[UI:SelKey(r)] = nil end
        UI:Refresh()
    end, nil, 30)
    self.srRevert:SetPoint("RIGHT", self.srSubmit, "LEFT", -8, 0)
    self.srBar = self:RoundBar(bp, 10)
    self.srBar:SetPoint("TOPLEFT", bp, "TOPLEFT", 16, -46)
    self.srBar:SetPoint("RIGHT", self.srRevert, "LEFT", -14, 0)
    self.srCount = W.Label(bp, "", "GameFontHighlightSmall")
    self.srCount:SetPoint("TOPLEFT", self.srBar, "BOTTOMLEFT", 0, -5)
    self.srStatus = W.Label(bp, "", "GameFontHighlightSmall")
    self.srStatus:SetPoint("TOPLEFT", self.srCount, "BOTTOMLEFT", 0, -4)
    self.srStatus:SetPoint("RIGHT", self.srRevert, "LEFT", -14, 0)
    self.srStatus:SetJustifyH("LEFT")
    self.srStatus:SetJustifyV("TOP")
    self.srStatus:SetHeight(26)
    self:BuildResDrawer(center, bp)

    -- detail vpravo
    self:BuildDetail(p)
end

---------------------------------------------------------------------------
-- Strom
---------------------------------------------------------------------------
local function TreeRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(24)
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetAllPoints()
    r.bar = r:CreateTexture(nil, "ARTWORK")
    r.bar:SetPoint("TOPLEFT") r.bar:SetPoint("BOTTOMLEFT") r.bar:SetWidth(3)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    r.exp = r:CreateTexture(nil, "ARTWORK")
    r.exp:SetSize(12, 12)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.pill = W.Pill(r, 40, 16)
    r.pill:SetPoint("RIGHT", r, "RIGHT", -6, 0)
    return r
end

function UI:TreeData()
    local out = {}
    local inst0 = self:SRInstance()
    local sections = { { "RAIDS", function(d) return (d.size or 0) >= 10 end }, { "DUNGEONS", function(d) return (d.size or 0) < 10 end } }
    local showClosed = GuildSRDB.ui.showClosed
    GuildSRDB.ui.collapsed = GuildSRDB.ui.collapsed or {}
    local collapsed = GuildSRDB.ui.collapsed
    for _, sec in ipairs(sections) do
        local any = false
        for _, key in ipairs(ns.Loot:SortedInstances()) do
            local d = ns.LootData[key]
            if sec[2](d) then
                if not any then table.insert(out, { kind = "header", text = sec[1] }) any = true end
            end
            if sec[2](d) and not collapsed[sec[1]] then
                local raids = self:RaidsByDate(key)
                local hasOpen = false
                for _, r in ipairs(raids) do if r.status ~= "closed" then hasOpen = true end end
                local lo, hi = ns.Loot:Levels(key)
                local lv = lo and string.format("  %s%d-%d|r", W.HEX.muted, lo, hi) or ""
                table.insert(out, { kind = "inst", inst = key, text = d.name .. lv, open = hasOpen })
                if self.treeOpen[key] then
                    local shown, hidden = 0, 0
                    for _, r in ipairs(raids) do
                        if r.status ~= "closed" or (showClosed and shown < 10) or r.id == self.selectedRaid then
                            table.insert(out, { kind = "date", raid = r })
                            if r.status == "closed" then shown = shown + 1 end
                        else
                            hidden = hidden + 1
                        end
                    end
                    if #raids == hidden then table.insert(out, { kind = "empty", inst = key, hidden = hidden }) end
                    if key == inst0 then
                        table.insert(out, { kind = "boss", boss = nil, text = "All bosses" })
                        local seen = {}
                        for _, e in ipairs(ns.Loot:GetItems(key)) do
                            if not seen[e.boss] then
                                seen[e.boss] = true
                                table.insert(out, { kind = "boss", boss = e.boss, text = e.boss })
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

function UI:RefreshTree()
    local data = self:TreeData()
    local content = self.treeScroll.content
    local a = self:Accent()
    local y = 0
    for i, d in ipairs(data) do
        local r = self.treeRows[i]
        if not r then r = TreeRow(content) self.treeRows[i] = r end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
        r.exp:Hide() r.pill:Hide() r.bar:Hide()
        r.sel:SetColorTexture(0, 0, 0, 0)
        r.text:ClearAllPoints()
        r:SetScript("OnClick", nil)
        r:EnableMouse(true)
        local h = 24
        if d.kind == "header" then
            r.text:SetPoint("LEFT", r, "LEFT", 12, -4)
            local col = GuildSRDB.ui.collapsed and GuildSRDB.ui.collapsed[d.text]
            local sortTxt = ""
            if d.text == "DUNGEONS" then
                for _, srt in ipairs(ns.Loot.SORTS) do if srt[1] == ns.Loot:DungeonSort() then sortTxt = "  ·  " .. srt[2] .. " (right-click)" end end
            end
            r.text:SetText(H.muted .. d.text .. (col and "  (+)" or "") .. sortTxt .. "|r")
            r.text:SetFontObject("GameFontNormalSmall")
            local sec = d.text
            r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            r:SetScript("OnClick", function(btn, mouse)
                -- pravý klik na DUNGEONS: poradie dungeonov
                if mouse == "RightButton" and sec == "DUNGEONS" then UI:DungeonSortMenu(btn) return end
                GuildSRDB.ui.collapsed = GuildSRDB.ui.collapsed or {}
                GuildSRDB.ui.collapsed[sec] = not GuildSRDB.ui.collapsed[sec] or nil
                UI:RefreshSR()
            end)
            h = 30
        elseif d.kind == "inst" then
            r.text:SetFontObject("GameFontHighlight")
            r.exp:SetPoint("LEFT", r, "LEFT", 10, 0)
            r.exp:SetTexture(self.treeOpen[d.inst] and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
            r.exp:Show()
            r.text:SetPoint("LEFT", r, "LEFT", 28, 0)
            r.text:SetPoint("RIGHT", r, "RIGHT", -52, 0)
            r.text:SetText(d.text)
            if d.open then W.SetPill(r.pill, "open", "green") r.pill:Show() end
            r:SetScript("OnClick", function()
                local inst = d.inst
                if UI.srInst == inst then
                    UI.treeOpen[inst] = not UI.treeOpen[inst]
                else
                    UI.treeOpen[inst] = true
                    UI.srInst = inst
                    UI.srBoss = nil
                    local raids = UI:RaidsByDate(inst)
                    local pick
                    for _, rr in ipairs(raids) do if rr.status ~= "closed" then pick = rr end end
                    pick = pick or raids[1]
                    if pick then UI.selectedRaid = pick.id GuildSRDB.ui.selectedRaid = pick.id end
                end
                UI:Refresh()
            end)
        elseif d.kind == "date" then
            local rd = d.raid
            local sel = rd.id == self.selectedRaid and rd.instance == self:SRInstance()
            r.text:SetFontObject("GameFontHighlightSmall")
            r.text:SetPoint("LEFT", r, "LEFT", 32, 0)
            r.text:SetPoint("RIGHT", r, "RIGHT", -70, 0)
            if rd.pug then
                r.text:SetText((sel and H.white or H.text) .. "PUG - " .. tostring(rd.leader) .. "|r")
            else
                r.text:SetText((sel and H.white or H.text) .. date("%a %d.%m. %H:%M", ns.RaidDate(rd)) .. "|r")
            end
            if rd.status == "open" then W.SetPill(r.pill, "SR open", "green")
            elseif rd.status == "locked" then W.SetPill(r.pill, "locked", "yellow")
            else W.SetPill(r.pill, "closed", "muted") end
            r.pill:Show()
            if sel then
                r.sel:SetColorTexture(a[1] * 0.22, a[2] * 0.22, a[3] * 0.22, 1)
                r.bar:SetColorTexture(a[1], a[2], a[3], 1) r.bar:Show()
            end
            r:SetScript("OnClick", function() UI:SelectRaid(rd.id) end)
        elseif d.kind == "empty" then
            r.text:SetFontObject("GameFontDisableSmall")
            r.text:SetPoint("LEFT", r, "LEFT", 32, 0)
            if d.hidden and d.hidden > 0 then
                r.text:SetText(d.hidden .. " closed raid" .. (d.hidden == 1 and "" or "s") .. " hidden")
            else
                r.text:SetText(ns:IsOfficer() and "No raid planned - Officer tab" or "No raid planned yet")
            end
            if ns:IsOfficer() then
                r:SetScript("OnClick", function() UI.page = "officer" UI.newInst = d.inst UI:Refresh() end)
            end
        elseif d.kind == "boss" then
            local sel = (self.srBoss == d.boss)
            r.text:SetFontObject("GameFontHighlightSmall")
            r.text:SetPoint("LEFT", r, "LEFT", 46, 0)
            r.text:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            r.text:SetText((sel and H.white or (d.boss and H.text or H.muted)) .. d.text .. "|r")
            if sel then
                r.sel:SetColorTexture(1, 1, 1, 0.06)
                r.bar:SetColorTexture(a[1], a[2], a[3], 1) r.bar:Show()
            end
            r:SetScript("OnClick", function() UI.srBoss = d.boss UI:RefreshSR() end)
        end
        r:SetHeight(h)
        r:Show()
        y = y + h + 2
    end
    for i = #data + 1, #self.treeRows do self.treeRows[i]:Hide() end
    self.treeScroll:SetContentHeight(y)
end

---------------------------------------------------------------------------
-- Riadky itemov
---------------------------------------------------------------------------
local function ItemRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_ITEM - 6)
    W.Skin(r, C.panel, C.border)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.04)
    r.icon = W.ItemIcon(r, 34)
    r.icon:SetPoint("LEFT", r, "LEFT", 8, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -2)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.slot = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.slot:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 2)
    r.slot:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    r.reserve = W.Btn(r, "+ Reserve", 104, nil, nil, 28)
    r.reserve:SetPoint("RIGHT", r, "RIGHT", -10, 0)
    r.plus = W.Btn(r, "+1", 34, nil, nil, 28)
    r.plus:SetPoint("RIGHT", r.reserve, "LEFT", -4, 0)
    r.plus:Hide()
    r.plus:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("One more SR on this item")
        GameTooltip:AddLine(ns.L("PUG: every SR on the same item gives you one more /roll. Your highest roll counts."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    r.plus:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.bonus = W.Pill(r, 50, 20)
    r.bonus:SetPoint("RIGHT", r.reserve, "LEFT", -8, 0)
    r.cnt = W.Pill(r, 50, 20)
    r.cnt:SetPoint("RIGHT", r.bonus, "LEFT", -6, 0)
    r.name:SetPoint("RIGHT", r.cnt, "LEFT", -8, 0)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        if IsModifiedClick("CHATLINK") then
            local _, link = ns.ItemInfo(self.itemID)
            if link then ns.InsertLink(link) end
            return
        end
        UI.srItem = self.itemID
        UI:RefreshSR()
    end)
    return r
end

local function HeadRow(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW_HEAD)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.text:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 4, 6)
    local l = W.Line(r)
    l:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 2) l:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 2)
    return r
end

function UI:RefreshSR()
    if not self.treeScroll then return end
    local st = ns:S()
    local officer = ns:IsOfficer()
    local me = ns.PlayerName()
    local target = self:SRTarget()
    local forOther = target ~= me
    local inst = self:SRInstance()
    local raid = self:SRRaid()
    local d = ns.LootData[inst]
    if self.srBoss then
        local ok = false
        for _, e in ipairs(ns.Loot:GetItems(inst)) do if e.boss == self.srBoss then ok = true break end end
        if not ok then self.srBoss = nil end
    end

    self.srClosedBtn:SetText(GuildSRDB.ui.showClosed and "Closed raids: shown" or "Closed raids: hidden")
    W.SetActive(self.srClosedBtn, GuildSRDB.ui.showClosed)
    self:RefreshTree()

    -- hlavička
    local section = (d and (d.size or 0) >= 10) and "Raids" or "Dungeons"
    self.srCrumb:SetText(string.format("%s  >  %s  >  %s%s|r", section, ns.Loot:InstanceName(inst), H.text, self.srBoss or "All bosses"))
    self.srTitle:SetText(self.srBoss or ns.Loot:InstanceName(inst))
    self.srFor:SetShown(officer and raid ~= nil and not raid.pug)
    if raid and raid.pug then target = me forOther = false end
    self.srFor:SetText("SR for: " .. target)
    W.SetActive(self.srFor, forOther)
    for key, b in pairs(self.srCats) do W.SetActive(b, key == self.srFilterCat) end

    local closed = raid and raid.status == "closed"
    local locked = (not raid) or closed or (raid.status ~= "open" and (not officer or raid.pug))
    local sel = raid and self:GetSel(raid) or {}
    local selSet, selCount = {}, {}
    for _, id in ipairs(sel) do selSet[id] = true selCount[id] = (selCount[id] or 0) + 1 end

    -- itemy podľa filtrov
    local filter = self.srFilter or ""
    local cat = self.srFilterCat
    local cls = W.ClassOf(target) or select(2, UnitClass("player"))
    local list = {}
    for _, e in ipairs(ns.Loot:GetItems(inst)) do
        local ok = (not self.srBoss or e.boss == self.srBoss)
        if ok and filter ~= "" then
            local nm = (ns.Loot:ItemName(e.id) or ""):lower()
            ok = nm:find(filter, 1, true) ~= nil or e.boss:lower():find(filter, 1, true) ~= nil
        end
        if ok and cat ~= "all" then
            if cat == "reserved" then ok = selSet[e.id] or false
            elseif cat == "class" then ok = UsableBy(cls, e.id)
            else ok = Category(e.id) == cat end
        end
        if ok then table.insert(list, e) end
    end

    local nItems = #list
    if raid then
        self.srSub:SetText(string.format("%d items  ·  SR for raid %s%s|r  ·  %d SR per player", nItems,
            H.text, date("%a %d.%m. %H:%M", ns.RaidDate(raid)), raid.srCount))
    else
        self.srSub:SetText(string.format("%d items  ·  %sbrowsing only - no raid planned for this instance|r", nItems, H.yellow))
    end

    -- vykreslenie zoznamu
    local content = self.itemScroll.content
    local y, ni, nh = 0, 0, 0
    local lastBoss
    local showHeads = not self.srBoss
    for _, e in ipairs(list) do
        if showHeads and e.boss ~= lastBoss then
            nh = nh + 1
            local hr = self.headRows[nh]
            if not hr then hr = HeadRow(content) self.headRows[nh] = hr end
            hr:ClearAllPoints()
            hr:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            hr:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
            hr:SetHeight(ROW_HEAD)
            hr.text:SetText(e.boss)
            hr:Show()
            y = y + ROW_HEAD + 4
            lastBoss = e.boss
        end
        ni = ni + 1
        local r = self.itemRows[ni]
        if not r then r = ItemRow(content) self.itemRows[ni] = r end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
        r:SetHeight(ROW_ITEM - 6)
        local id = e.id
        r.itemID = id
        W.SetItemIcon(r.icon, id)
        r.name:SetText(ns.ItemColored(id))
        r.slot:SetText(W.ItemSlotText(id))
        local isSel = selSet[id]
        local focus = self.srItem == id
        local a = self:Accent()
        if focus then
            r.bgTex:SetColorTexture(a[1] * 0.18, a[2] * 0.18, a[3] * 0.22, 1) W.SetBorderColor(r, a)
        elseif isSel then
            r.bgTex:SetColorTexture(a[1] * 0.12, a[2] * 0.12, a[3] * 0.16, 1) W.SetBorderColor(r, { a[1] * 0.6, a[2] * 0.6, a[3] * 0.6, 1 })
        else
            W.Fill(r.bgTex, C.panel) W.SetBorderColor(r, C.border)
        end
        -- počet SR a bonus
        local n = 0
        if raid then for _ in pairs(ns.Points.Holders(st, raid, id)) do n = n + 1 end end
        if n > 0 then W.SetPill(r.cnt, n .. " SR", "muted") r.cnt:Show() else r.cnt:Hide() end
        local b = (raid and raid.pug) and 0 or ns.Points.Get(st, target, inst, id)
        if b > 0 then W.SetPill(r.bonus, "+" .. b, "green") r.bonus:Show() else r.bonus:Hide() end
        r.bonus:ClearAllPoints()
        local showPlus = raid and raid.pug and raid.multi and isSel and not locked and #sel < raid.srCount
        r.plus:SetShown(showPlus and true or false)
        r.plus:SetScript("OnClick", function() UI:AddSel(raid, id) end)
        if raid then
            r.reserve:Show()
            r.bonus:SetPoint("RIGHT", showPlus and r.plus or r.reserve, "LEFT", -8, 0)
            local cntSel = selCount[id] or 0
            r.reserve:SetText(isSel and (cntSel > 1 and ("Reserved x" .. cntSel) or "Reserved") or "+ Reserve")
            W.SetStyle(r.reserve, isSel and "primary" or nil)
            r.reserve:SetEnabled(not locked)
            r.reserve:SetScript("OnClick", function() UI:ToggleSel(raid, id) end)
        else
            r.reserve:Hide()
            r.bonus:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        end
        r.cnt:ClearAllPoints()
        if r.bonus:IsShown() then r.cnt:SetPoint("RIGHT", r.bonus, "LEFT", -6, 0)
        elseif raid then r.cnt:SetPoint("RIGHT", showPlus and r.plus or r.reserve, "LEFT", -8, 0)
        else r.cnt:SetPoint("RIGHT", r, "RIGHT", -10, 0) end
        r:Show()
        y = y + ROW_ITEM
    end
    for i = ni + 1, #self.itemRows do self.itemRows[i]:Hide() end
    for i = nh + 1, #self.headRows do self.headRows[i]:Hide() end
    if ni == 0 then
        nh = nh + 1
        local hr = self.headRows[nh]
        if not hr then hr = HeadRow(content) self.headRows[nh] = hr end
        hr:ClearAllPoints()
        hr:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        hr:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, 0)
        hr:SetHeight(ROW_HEAD)
        hr.text:SetText(H.muted .. (filter ~= "" and ("No item matches \"" .. filter .. "\".") or "No items match this filter.") .. "|r")
        hr:Show()
        y = ROW_HEAD
    end
    self.itemScroll:SetContentHeight(y)

    -- spodný panel
    if raid then
        local saved = raid.sr[target] or {}
        local changed = #saved ~= #sel
        if not changed then for i = 1, #sel do if saved[i] ~= sel[i] then changed = true end end end
        self.srResLabel:SetText(string.format("%s for %s", forOther and (target .. "'s reserves") or "Your reserves",
            date("%A %d.%m. %H:%M", ns.RaidDate(raid))))
        self:SetRoundBar(self.srBar, #sel / math.max(1, raid.srCount))
        self.srCount:SetText(string.format("%s%d|r of %d SR reserved", H.white, #sel, raid.srCount))
        self:FillResDrawer(raid, sel, locked)
        local status
        if closed then status = H.muted .. "Raid closed - SRs can no longer be changed.|r"
        elseif forOther then status = H.yellow .. "Officer: editing the SR of " .. target .. "|r"
        elseif changed then status = H.yellow .. "Unsaved changes - press Submit SR.|r"
        elseif raid.status ~= "open" then status = officer and (H.yellow .. "SRs are locked (officers can still edit).|r") or (H.yellow .. "SRs are locked by the raid manager.|r")
        elseif #saved > 0 then status = officer and (H.green .. "Saved.|r") or self:AckText(raid)
        else status = H.muted .. "Pick your items with + Reserve, then Submit SR.|r" end
        self.srStatus:SetText(status)
        self.srSubmit:SetText(forOther and "Save for player" or "Submit SR")
        self.srSubmit:SetEnabled(not locked and changed)
        self.srRevert:SetEnabled(changed)
        self.srBottom:Show()
    else
        self.srResLabel:SetText("No raid planned for " .. ns.Loot:InstanceName(inst))
        self:SetRoundBar(self.srBar, 0)
        self.srCount:SetText("")
        self:FillResDrawer(nil, {}, true)
        self.srStatus:SetText(H.muted .. "When an officer plans a raid, its date appears in the list on the left.|r")
        self.srSubmit:SetEnabled(false)
        self.srRevert:SetEnabled(false)
    end

    self:RefreshDetail()
end

---------------------------------------------------------------------------
-- Detail itemu
---------------------------------------------------------------------------
function UI:BuildDetail(p)
    local d = CreateFrame("Frame", nil, p)
    d:SetPoint("TOPRIGHT") d:SetPoint("BOTTOMRIGHT")
    d:SetWidth(DETAIL_W)
    local line = W.Line(p, true)
    line:SetPoint("TOPRIGHT", d, "TOPLEFT") line:SetPoint("BOTTOMRIGHT", d, "BOTTOMLEFT")
    self.dt = d
    local cap = W.Caption(d, "ITEM DETAIL")
    cap:SetPoint("TOPLEFT", d, "TOPLEFT", 20, -18)
    d.empty = W.Label(d, "Click an item to see your progress,\nwho reserved it and its loot history.", "GameFontHighlightSmall", C.muted)
    d.empty:SetPoint("TOP", d, "TOP", 0, -120)
    d.empty:SetJustifyH("CENTER")

    local body = CreateFrame("Frame", nil, d)
    body:SetAllPoints()
    d.body = body
    d.icon = W.ItemIcon(body, 58)
    d.icon:SetPoint("TOPLEFT", body, "TOPLEFT", 20, -44)
    d.icon:EnableMouse(true)
    d.icon:SetScript("OnEnter", function(self)
        if UI.srItem then GameTooltip:SetOwner(self, "ANCHOR_LEFT") GameTooltip:SetItemByID(UI.srItem) GameTooltip:Show() end
    end)
    d.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    d.name = W.Label(body, "", "GameFontNormalLarge")
    d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 12, -2)
    d.name:SetWidth(DETAIL_W - 110)
    d.slot = W.Label(body, "", "GameFontHighlightSmall", C.text)
    d.slot:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -4)
    d.src = W.Label(body, "", "GameFontHighlightSmall", C.muted)
    d.src:SetPoint("TOPLEFT", d.slot, "BOTTOMLEFT", 0, -3)

    local c2 = W.Caption(body, "YOUR PROGRESS")
    c2:SetPoint("TOPLEFT", body, "TOPLEFT", 20, -128)
    d.big = W.Label(body, "", "GameFontNormalHuge", C.green)
    d.big:SetPoint("TOPLEFT", body, "TOPLEFT", 20, -146)
    d.bigSub = W.Label(body, "", "GameFontHighlightSmall", C.text)
    d.bigSub:SetPoint("TOPLEFT", d.big, "TOPRIGHT", 10, -2)
    d.bigSub2 = W.Label(body, "", "GameFontHighlightSmall", C.muted)
    d.bigSub2:SetPoint("TOPLEFT", d.bigSub, "BOTTOMLEFT", 0, -3)
    d.bar = W.Bar(body, 8)
    d.bar:SetPoint("TOPLEFT", body, "TOPLEFT", 20, -186)
    d.bar:SetWidth(DETAIL_W - 40)
    d.bar.wantWidth = DETAIL_W - 40
    d.next = W.Label(body, "", "GameFontHighlightSmall", C.muted)
    d.next:SetPoint("TOPLEFT", d.bar, "BOTTOMLEFT", 0, -8)
    d.next:SetWidth(DETAIL_W - 40)

    d.qCap = W.Caption(body, "PRIORITY QUEUE")
    d.qCap:SetPoint("TOPLEFT", body, "TOPLEFT", 20, -238)
    d.queue = {}
    for i = 1, 6 do
        local q = CreateFrame("Frame", nil, body)
        q:SetSize(DETAIL_W - 40, 32)
        q:SetPoint("TOPLEFT", body, "TOPLEFT", 20, -254 - (i - 1) * 36)
        W.Skin(q, C.panel, C.border)
        q.rank = W.Label(q, "", "GameFontHighlight")
        q.rank:SetPoint("LEFT", q, "LEFT", 10, 0)
        q.cls = W.ClassIcon(q, 18)
        q.cls:SetPoint("LEFT", q, "LEFT", 32, 0)
        q.name = W.Label(q, "", "GameFontHighlightSmall")
        q.name:SetPoint("LEFT", q.cls, "RIGHT", 8, 0)
        q.bonus = W.Label(q, "", "GameFontHighlight", C.green)
        q.bonus:SetPoint("RIGHT", q, "RIGHT", -10, 0)
        d.queue[i] = q
    end
    d.hCap = W.Caption(body, "LOOT HISTORY")
    d.hist = {}
    for i = 1, 4 do
        local hl = W.Label(body, "", "GameFontHighlightSmall", C.text)
        hl:SetWidth(DETAIL_W - 40)
        hl:SetWordWrap(false)
        d.hist[i] = hl
    end
end

function UI:RefreshDetail()
    local d = self.dt
    local id = self.srItem
    local inst = self:SRInstance()
    if id and not ns.Loot:IsInInstance(inst, id) then id = nil self.srItem = nil end
    d.empty:SetShown(id == nil)
    d.body:SetShown(id ~= nil)
    if not id then return end
    local st = ns:S()
    local cfg = st.config
    local raid = self:SRRaid()
    local target = self:SRTarget()

    W.SetItemIcon(d.icon, id)
    d.name:SetText(ns.ItemColored(id))
    d.slot:SetText(W.ItemSlotText(id))
    d.src:SetText((ns.Loot:BossOf(inst, id) or "?") .. "  ·  " .. ns.Loot:InstanceName(inst))

    -- progres
    local b = (raid and raid.pug) and 0 or ns.Points.Get(st, target, inst, id)
    local per = cfg.bonusPerRaid or 100
    d.big:SetText("+" .. b)
    d.bigSub:SetText("roll bonus")
    if b > 0 and per > 0 then
        local n = math.floor(b / per + 0.5)
        d.bigSub2:SetText(string.format("about %d raid%s in a row", n, n == 1 and "" or "s"))
    else
        d.bigSub2:SetText("no bonus yet")
    end
    local reserved = false
    if raid then for _, x in ipairs(self:GetSel(raid)) do if x == id then reserved = true end end end
    local holders = {}
    if raid then
        holders = ns.Points.Holders(st, raid, id)
    else
        for n, p in pairs(st.players) do
            local v = p.bonus and p.bonus[inst] and p.bonus[inst][id]
            if v then holders[n] = v end
        end
    end
    local top = math.max(per * 5, b)
    for _, v in pairs(holders) do top = math.max(top, v) end
    W.SetBar(d.bar, b / top, C.green)
    if raid and raid.status ~= "closed" then
        if reserved then
            d.next:SetText(string.format("Next raid: %s+%d|r if you attend and keep this SR.", H.green, b + per))
        else
            d.next:SetText("Reserve this item to start (or keep) building your bonus.")
        end
    else
        d.next:SetText("Bonus grows +" .. per .. " for every raid you attend with this SR.")
    end

    -- poradie
    local q = {}
    for n, v in pairs(holders) do table.insert(q, { name = n, b = v }) end
    table.sort(q, function(x, y) if x.b ~= y.b then return x.b > y.b end return x.name < y.name end)
    d.qCap:SetText(string.format("PRIORITY QUEUE (%d)", #q))
    local a = self:Accent()
    for i, row in ipairs(d.queue) do
        local e = q[i]
        if e then
            row.rank:SetText((i == 1 and H.yellow or H.text) .. i .. "|r")
            W.SetClassIcon(row.cls, e.name)
            local c = W.ClassColor(e.name)
            row.name:SetText(e.name)
            row.name:SetTextColor(c[1], c[2], c[3])
            row.bonus:SetText("+" .. e.b)
            if e.name == target then
                row.bgTex:SetColorTexture(a[1] * 0.18, a[2] * 0.18, a[3] * 0.22, 1) W.SetBorderColor(row, { a[1] * 0.6, a[2] * 0.6, a[3] * 0.6, 1 })
            else
                W.Fill(row.bgTex, C.panel) W.SetBorderColor(row, C.border)
            end
            row:Show()
        else
            row:Hide()
        end
    end
    local last = math.min(#q, #d.queue)
    d.hCap:ClearAllPoints()
    if last > 0 then
        d.hCap:SetPoint("TOPLEFT", d.queue[last], "BOTTOMLEFT", 0, -16)
    else
        d.hCap:SetPoint("TOPLEFT", d.qCap, "BOTTOMLEFT", 0, -16)
    end

    -- história dropov
    local hist = {}
    for _, r in pairs(st.raids) do
        for _, aw in ipairs(r.awards or {}) do
            if aw.item == id then
                local how = aw.sr and aw.roll and string.format("SR roll %d + %d", aw.roll, aw.bonus or 0)
                    or (aw.roll and ((aw.gold and "Gold roll " or aw.os and "OS roll " or "MS roll ") .. aw.roll)) or "awarded"
                table.insert(hist, { t = aw.t or ns.RaidDate(r), name = aw.name, how = how })
            end
        end
    end
    table.sort(hist, function(x, y) return x.t > y.t end)
    for i, hl in ipairs(d.hist) do
        hl:ClearAllPoints()
        hl:SetPoint("TOPLEFT", d.hCap, "BOTTOMLEFT", 0, -8 - (i - 1) * 20)
        local e = hist[i]
        if e then
            hl:SetText(string.format("%s%s|r   %s  %s·  %s|r", H.muted, date("%d.%m.", e.t), ns:ClassColorName(e.name), H.muted, e.how))
            hl:Show()
        elseif i == 1 then
            hl:SetText(H.muted .. "Not looted yet.|r")
            hl:Show()
        else
            hl:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Zaoblený pruh (konce sú polkruhy)
---------------------------------------------------------------------------
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local function Piece(f, layer)
    local t = f:CreateTexture(nil, layer)
    return t
end
local function Cap(f, layer, h)
    local t = f:CreateTexture(nil, layer)
    t:SetSize(h, h)
    if f.CreateMaskTexture then
        local m = f:CreateMaskTexture()
        m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(t)
        t:AddMaskTexture(m)
    end
    return t
end
function UI:RoundBar(parent, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(h)
    f.h = h
    local c = UI.W.C.panel2
    f.bgL, f.bgR, f.bgM = Cap(f, "BACKGROUND", h), Cap(f, "BACKGROUND", h), Piece(f, "BACKGROUND")
    f.bgL:SetPoint("LEFT") f.bgR:SetPoint("RIGHT")
    f.bgM:SetPoint("TOPLEFT", h / 2, 0) f.bgM:SetPoint("BOTTOMRIGHT", -h / 2, 0)
    for _, t in ipairs({ f.bgL, f.bgR, f.bgM }) do t:SetColorTexture(c[1], c[2], c[3], 1) end
    f.fL, f.fR, f.fM = Cap(f, "ARTWORK", h), Cap(f, "ARTWORK", h), Piece(f, "ARTWORK")
    f.fL:SetPoint("LEFT")
    f.fM:SetPoint("TOPLEFT", h / 2, 0) f.fM:SetPoint("BOTTOMLEFT", h / 2, 0)
    f.fR:SetPoint("LEFT", f.fM, "RIGHT", -h / 2, 0)
    f:SetScript("OnSizeChanged", function(self) UI:SetRoundBar(self, self.value or 0, self.color) end)
    return f
end
function UI:SetRoundBar(f, value, color)
    value = math.max(0, math.min(1, value or 0))
    f.value, f.color = value, color
    local w = f:GetWidth()
    if not w or w <= 0 then w = 200 end
    local h = f.h
    local c = color or UI:Accent()
    for _, t in ipairs({ f.fL, f.fR, f.fM }) do t:SetColorTexture(c[1], c[2], c[3], 1) t:SetShown(value > 0) end
    f.fM:SetWidth(math.max(0.01, w * value - h))
end

---------------------------------------------------------------------------
-- Zoznam mojich SR: vysunie sa nahor nad spodný panel
---------------------------------------------------------------------------
local DR_ROW = 34
local HDR_Y = -36 -- spodok hlavičky v zatvorenom stave (od vrchu spodného panelu)
function UI:BuildResDrawer(parent, bp)
    local W, C = self.W, self.W.C
    local d = CreateFrame("Frame", nil, parent)
    d:SetPoint("BOTTOMLEFT", bp, "TOPLEFT", 4, HDR_Y + 1)
    d:SetPoint("BOTTOMRIGHT", bp, "TOPRIGHT", -4, HDR_Y + 1)
    d:SetHeight(0.01)
    d:SetFrameLevel((parent:GetFrameLevel() or 1) + 50)
    if d.SetClipsChildren then d:SetClipsChildren(true) end
    W.Skin(d, DRAWER_BG, C.border2)
    local hdr = self.srResHdr
    hdr:SetFrameLevel((d:GetFrameLevel() or 1) + 10)
    local function placeHdr(y)
        hdr:ClearAllPoints()
        hdr:SetPoint("BOTTOMLEFT", bp, "TOPLEFT", 4, HDR_Y + y)
        hdr:SetPoint("BOTTOMRIGHT", bp, "TOPRIGHT", -4, HDR_Y + y)
    end
    placeHdr(0)
    d:EnableMouse(true)
    d:Hide()
    d.cur, d.target, d.rows = 0, 0, {}
    d.empty = W.Label(d, "No items reserved yet - use + Reserve.", "GameFontHighlightSmall", C.muted)
    d.empty:SetPoint("TOPLEFT", 16, -14)
    d:SetScript("OnUpdate", function(self, el)
        local diff = self.target - self.cur
        if math.abs(diff) < 0.5 then self.cur = self.target else self.cur = self.cur + diff * math.min(1, el * 14) end
        self:SetHeight(math.max(0.01, self.cur))
        placeHdr(self.cur)
        if self.cur <= 0.5 and self.target == 0 then self:Hide() end
    end)
    self.srDrawer = d
end

function UI:ToggleResDrawer(open)
    local d = self.srDrawer
    if not d then return end
    if open == nil then open = not self.srDrawerOpen end
    self.srDrawerOpen = open and true or false
    self:LayoutResDrawer()
end

function UI:LayoutResDrawer()
    local d = self.srDrawer
    local n = d.n or 0
    d.target = self.srDrawerOpen and (n > 0 and (n * DR_ROW + 12) or 40) or 0
    if self.srDrawerOpen then d:Show() end
    local hdr = self.srResHdr
    hdr.arrow:SetTexture(self.srDrawerOpen and "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up" or "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up")
end

function UI:FillResDrawer(raid, sel, locked)
    local d = self.srDrawer
    if not d then return end
    local W, C = self.W, self.W.C
    for i, id in ipairs(sel) do
        local r = d.rows[i]
        if not r then
            r = CreateFrame("Button", nil, d)
            r:SetHeight(DR_ROW - 4)
            r:SetPoint("TOPLEFT", d, "TOPLEFT", 8, -6 - (i - 1) * DR_ROW)
            r:SetPoint("TOPRIGHT", d, "TOPRIGHT", -8, -6 - (i - 1) * DR_ROW)
            W.Skin(r, C.panel2, C.border2)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.06)
            r.icon = W.ItemIcon(r, 24)
            r.icon:SetPoint("LEFT", 4, 0)
            r.name = W.Label(r, "", "GameFontHighlight")
            r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
            r.info = W.Label(r, "", "GameFontHighlightSmall", C.muted)
            r.info:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
            r.rm = W.Btn(r, "Remove", 70, nil, nil, 22)
            r.rm:SetPoint("RIGHT", -4, 0)
            r:SetScript("OnClick", function(self) UI.srItem = self.itemID UI:Refresh() end)
            r:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetItemByID(self.itemID) GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
            d.rows[i] = r
        end
        r.itemID = id
        W.SetItemIcon(r.icon, id)
        r.name:SetText(ns.ItemColored(id))
        r.info:SetText(W.ItemSlotText(id) or "")
        r.rm:SetScript("OnClick", function() UI:ToggleSel(raid, id) end)
        r.rm:SetEnabled(not locked)
        r:Show()
    end
    for i = #sel + 1, #d.rows do d.rows[i]:Hide() end
    d.n = #sel
    d.empty:SetShown(#sel == 0)
    if not raid then self.srDrawerOpen = false end
    self:LayoutResDrawer()
end
