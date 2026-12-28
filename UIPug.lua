-- GuildSR - záložka PUG: SR pre skupinu z worldu (lokálne, bez guildových bodov)
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX

local FROM_TEXT = { whisper = "whisper", softres = "softres", leader = "added by you", addon = "addon" }

local function Section(parent, title)
    local box = W.Panel(parent)
    local cap = W.Caption(box, title)
    cap:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -14)
    box.cap = cap
    return box
end

local function ItemLinks(items)
    local out, cnt, order = {}, {}, {}
    for _, id in ipairs(items or {}) do
        if not cnt[id] then table.insert(order, id) end
        cnt[id] = (cnt[id] or 0) + 1
    end
    for _, id in ipairs(order) do table.insert(out, ns.ItemColored(id) .. (cnt[id] > 1 and (" |cff4ade80x" .. cnt[id] .. "|r") or "")) end
    return table.concat(out, ", ")
end

function UI:BuildPugPage(p)
    self.ph2 = self:PageHeader(p, false)
    self.ph2.crumb:SetText("PUG")
    self.ugInst = self.ugInst or ns.Loot:CurrentInstance() or ns.Loot:Instances()[1]
    self.ugCount = self.ugCount or 1
    self.ugTime = self.ugTime or 20

    -------------------------------------------------------------------
    -- bez session: nastavenie + história
    -------------------------------------------------------------------
    local setup = CreateFrame("Frame", nil, p)
    setup:SetAllPoints()
    self.ugSetup = setup
    local s1 = Section(setup, "START A PUG SESSION")
    s1:SetPoint("TOPLEFT", setup, "TOPLEFT", 20, -96)
    s1:SetSize(480, 320)
    local info = W.Label(s1, "For groups from the world. SRs come by whisper (!sr [item]), from a softres.it import, or you add them. Nothing is sent to your guild and guild points do not change.", "GameFontHighlightSmall", C.text)
    info:SetPoint("TOPLEFT", s1, "TOPLEFT", 16, -38)
    info:SetPoint("RIGHT", s1, "RIGHT", -16, 0)
    info:SetJustifyH("LEFT")
    local l1 = W.Label(s1, "Instance", "GameFontHighlightSmall", C.muted)
    l1:SetPoint("TOPLEFT", s1, "TOPLEFT", 16, -96)
    self.ugInstBtn = W.Btn(s1, "", 240, function(btn)
        UI:InstanceMenu(btn, UI.ugInst, function(key) UI.ugInst = key UI:Refresh() end)
    end, nil, 28)
    self.ugInstBtn:SetPoint("TOPLEFT", l1, "BOTTOMLEFT", 0, -4)
    local l2 = W.Label(s1, "SR per player", "GameFontHighlightSmall", C.muted)
    l2:SetPoint("TOPLEFT", s1, "TOPLEFT", 16, -156)
    self.ugCountBtns = {}
    for n = 1, 3 do
        local b = W.Btn(s1, tostring(n), 44, function() UI.ugCount = n UI:Refresh() end, nil, 26)
        b:SetPoint("TOPLEFT", l2, "BOTTOMLEFT", (n - 1) * 50, -4)
        self.ugCountBtns[n] = b
    end
    local l3 = W.Label(s1, "Roll time", "GameFontHighlightSmall", C.muted)
    l3:SetPoint("TOPLEFT", s1, "TOPLEFT", 200, -156)
    self.ugTimeBtns = {}
    for i, sec in ipairs({ 15, 20, 30 }) do
        local b = W.Btn(s1, sec .. " s", 54, function() UI.ugTime = sec UI:Refresh() end, nil, 26)
        b:SetPoint("TOPLEFT", l3, "BOTTOMLEFT", (i - 1) * 60, -4)
        self.ugTimeBtns[sec] = b
    end
    self.ugMulti = W.Btn(s1, "", 300, function() UI.ugMultiOn = not UI.ugMultiOn UI:Refresh() end, nil, 26)
    self.ugMulti:SetPoint("TOPLEFT", s1, "TOPLEFT", 16, -216)
    self.ugMulti:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("SR the same item more times")
        GameTooltip:AddLine(ns.L("With 3 SR a player can put all 3 on one item. Every SR on the item = one more /roll, the highest roll counts."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.ugMulti:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local start = W.Btn(s1, "Start PUG session", 170, function()
        ns.Pug:Start(UI.ugInst, UI.ugCount)
        ns.Pug:Active().rollTime = UI.ugTime
        ns.Pug:Active().multiSR = UI.ugMultiOn and true or nil
        ns.Pug:Broadcast()
        UI:Refresh()
    end, "primary", 34)
    start:SetPoint("BOTTOMRIGHT", s1, "BOTTOMRIGHT", -16, 16)
    local imp = W.Btn(s1, "Import softres.it", 150, function() UI:ShowPugImport() end, nil, 34)
    imp:SetPoint("RIGHT", start, "LEFT", -8, 0)
    imp:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Start from softres.it")
        GameTooltip:AddLine(ns.L("Paste the softres.it export: the session starts by itself with the raid, SR count and all reserves from softres.it."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    imp:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local s2 = Section(setup, "PUG HISTORY (last 10)")
    s2:SetPoint("TOPLEFT", setup, "TOPLEFT", 516, -96)
    s2:SetPoint("BOTTOMRIGHT", setup, "BOTTOMRIGHT", -20, 22)
    self.ugHist = W.CreateList(s2, { { w = 210 }, { w = 150 } }, 12, 30)
    self.ugHist.sf:SetPoint("TOPLEFT", s2, "TOPLEFT", 6, -36)
    self.ugHist.sf:SetPoint("BOTTOMRIGHT", s2, "BOTTOMRIGHT", -6, 8)

    -------------------------------------------------------------------
    -- PUG vedie niekto iný v mojej skupine
    -------------------------------------------------------------------
    local rem = CreateFrame("Frame", nil, p)
    rem:SetAllPoints()
    self.ugRemote = rem
    local rb = Section(rem, "PUG IN YOUR GROUP")
    rb:SetPoint("TOPLEFT", rem, "TOPLEFT", 20, -96)
    rb:SetSize(560, 250)
    rem.head = W.Label(rb, "", "GameFontNormalLarge")
    rem.head:SetPoint("TOPLEFT", rb, "TOPLEFT", 16, -40)
    rem.info = W.Label(rb, "", "GameFontHighlight", C.text)
    rem.info:SetPoint("TOPLEFT", rem.head, "BOTTOMLEFT", 0, -10)
    rem.info:SetPoint("RIGHT", rb, "RIGHT", -16, 0)
    rem.info:SetJustifyH("LEFT")
    rem.mine = W.Label(rb, "", "GameFontHighlight", C.text)
    rem.mine:SetPoint("TOPLEFT", rem.info, "BOTTOMLEFT", 0, -14)
    rem.mine:SetPoint("RIGHT", rb, "RIGHT", -16, 0)
    rem.mine:SetJustifyH("LEFT")
    local open = W.Btn(rb, "Pick my SR (My SR)", 170, function()
        local r = ns.Pug.remote
        if not r then return end
        UI.srInst = r.inst
        UI.treeOpen[r.inst] = true
        UI.selectedRaid = "pug"
        UI.page = "sr"
        UI:Refresh()
    end, "primary", 34)
    open:SetPoint("BOTTOMLEFT", rb, "BOTTOMLEFT", 16, 16)
    rem.note = W.Label(rb, "Only the PUG leader can change the session. You can also whisper the leader: !sr [item].", "GameFontHighlightSmall", C.muted)
    rem.note:SetPoint("LEFT", open, "RIGHT", 12, 0)
    rem.note:SetPoint("RIGHT", rb, "RIGHT", -16, 0)
    rem.note:SetJustifyH("LEFT")

    -------------------------------------------------------------------
    -- aktívna session
    -------------------------------------------------------------------
    local act = CreateFrame("Frame", nil, p)
    act:SetAllPoints()
    self.ugAct = act
    local bx = 20
    local function add(text, w, fn, style)
        local b = W.Btn(act, text, w, fn, style, 28)
        b:SetPoint("TOPLEFT", act, "TOPLEFT", bx, -96)
        bx = bx + w + 6
        return b
    end
    add("Post rules (/rw)", 124, function() ns.Pug:PostRules() end)
    self.ugLock = add("Lock SR", 84, function()
        local s = ns.Pug:Active()
        if s then ns.Pug:SetLocked(s.status == "open") end
    end)
    add("Remind", 72, function() ns.Pug:Remind() end)
    add("Import softres.it", 128, function() UI:ShowPugImport() end)
    self.ugTimeBtn = add("Roll time: 20 s", 120, function(btn)
        local s = ns.Pug:Active()
        if not s then return end
        local entries = {}
        for _, sec in ipairs(UI.ROLL_TIMES) do
            table.insert(entries, { text = sec .. " seconds", checked = (s.rollTime or 20) == sec, fn = function()
                s.rollTime = sec UI:Refresh()
            end })
        end
        UI:ShowMenu(btn, entries)
    end)
    add("Test roll", 80, function(btn) ns.Roll:TestMenu(btn) end)
    local endBtn = W.Btn(act, "End session", 104, function()
        W.Confirm("End the PUG session?\nIt stays in the PUG history.", function() ns.Pug:End() UI:Refresh() end)
    end, "danger", 28)
    endBtn:SetPoint("TOPRIGHT", act, "TOPRIGHT", -20, -96)

    self.ugStats = {}
    local x = 20
    for _, key in ipairs({ "group", "sr", "nosr", "hr" }) do
        local box = W.Panel(act)
        box:SetSize(130, 50)
        box:SetPoint("TOPLEFT", act, "TOPLEFT", x, -134)
        box.val = W.Label(box, "0", "GameFontNormalLarge")
        box.val:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -8)
        box.lbl = W.Label(box, "", "GameFontHighlightSmall", C.muted)
        box.lbl:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 12, 7)
        self.ugStats[key] = box
        x = x + 138
    end
    self.ugStats.group.lbl:SetText("In group")
    self.ugStats.sr.lbl:SetText("With SR")
    self.ugStats.nosr.lbl:SetText("No SR yet")
    self.ugStats.hr.lbl:SetText("Hard reserves")

    -- hráči a ich SR
    self.ugList = W.CreateList(act, { { w = 140 }, { w = 290 }, { w = 90 } }, nil, 30)
    self.ugList.sf:SetPoint("TOPLEFT", act, "TOPLEFT", 16, -196)
    self.ugList.sf:SetPoint("BOTTOMRIGHT", act, "BOTTOMRIGHT", -400, 22)

    -- vpravo: pridanie SR / HR, zoznam HR, výhry
    local r1 = Section(act, "ADD SR OR HARD RESERVE")
    r1:SetPoint("TOPLEFT", act, "TOPRIGHT", -384, -196)
    r1:SetSize(364, 118)
    self.ugItem = W.EditBox(r1, 180, "Item: shift-click or name")
    self.ugItem:SetPoint("TOPLEFT", r1, "TOPLEFT", 16, -38)
    -- výber hráča zo zoznamu (skupina + kto má SR), predvolene ja
    self.ugWho = W.Btn(r1, "", 140, function(btn) UI:PugPlayerMenu(btn) end, nil, 24)
    self.ugWho:SetPoint("LEFT", self.ugItem, "RIGHT", 8, 0)
    self.ugPick = W.Btn(r1, "Pick item", 80, function(btn) UI:PugItemMenu(btn) end, nil, 26)
    local addSR = W.Btn(r1, "Add SR", 100, function()
        local id = UI:ItemFromText(UI.ugItem:GetText(), ns.Pug:Active().instance)
        local who = UI.ugWhoName or ns.PlayerName()
        if not id then ns:Print("Enter an item: shift-click it, type its name, or use Pick item.", "important") return end
        local s = ns.Pug:Active()
        local key = ns.Pug:FindName(who) or ns.Pug.Norm(who)
        local cur = ns.DeepCopy(s.sr[key] or {})
        if not s.multiSR then
            for _, x2 in ipairs(cur) do if x2 == id then ns:Print("Already in their SR.", "important") return end end
        end
        if #cur >= s.srCount then ns:Print(key .. " already has " .. #cur .. " SR (max " .. s.srCount .. ").", "important") return end
        table.insert(cur, id)
        ns.Pug:SetSR(key, cur, "leader")
        UI.ugItem:SetText("")
    end, nil, 26)
    addSR:SetPoint("TOPLEFT", self.ugItem, "BOTTOMLEFT", 0, -10)
    local addHR = W.Btn(r1, "Add hard reserve", 140, function()
        local id = UI:ItemFromText(UI.ugItem:GetText(), ns.Pug:Active().instance)
        if not id then ns:Print("Enter an item: shift-click it, its ItemID or its name.", "important") return end
        ns.Pug:AddHR(id, UI.ugWhoName or ns.PlayerName())
        UI.ugItem:SetText("")
    end, nil, 26)
    addHR:SetPoint("LEFT", addSR, "RIGHT", 6, 0)
    self.ugPick:SetPoint("LEFT", addHR, "RIGHT", 6, 0)
    local hint = W.Label(r1, "Players add their own SR by whisper or in My SR.", "GameFontHighlightSmall", C.muted)
    hint:SetPoint("TOPLEFT", addSR, "BOTTOMLEFT", 0, -6)
    UI.pugItemEdit = self.ugItem

    local r2 = Section(act, "HARD RESERVES")
    r2:SetPoint("TOPLEFT", r1, "BOTTOMLEFT", 0, -10)
    r2:SetSize(364, 150)
    self.ugHR = W.CreateList(r2, { { w = 190 }, { w = 80 } }, 12, 28)
    self.ugHR.sf:SetPoint("TOPLEFT", r2, "TOPLEFT", 6, -34)
    self.ugHR.sf:SetPoint("BOTTOMRIGHT", r2, "BOTTOMRIGHT", -6, 6)

    local r3 = Section(act, "AWARDED")
    r3:SetPoint("TOPLEFT", r2, "BOTTOMLEFT", 0, -10)
    r3:SetPoint("BOTTOMRIGHT", act, "BOTTOMRIGHT", -20, 22)
    self.ugAw = W.CreateList(r3, { { w = 170 }, { w = 150 } }, 12, 28)
    self.ugAw.sf:SetPoint("TOPLEFT", r3, "TOPLEFT", 6, -34)
    self.ugAw.sf:SetPoint("BOTTOMRIGHT", r3, "BOTTOMRIGHT", -6, 6)

    UI:RegisterLinkTarget(self.ugItem)
end

function UI:RefreshPug()
    if not self.ugSetup then return end
    local s = ns.Pug:Active()
    local remote = not s and ns.Pug.remote
    self.ugSetup:SetShown(not s and not remote)
    self.ugAct:SetShown(s ~= nil)
    self.ugRemote:SetShown(remote and true or false)
    if remote then
        local rem = self.ugRemote
        self.ph2.title:SetText("PUG: " .. ns.Loot:InstanceName(remote.inst))
        self.ph2.sub:SetText("Run by " .. tostring(remote.leader))
        rem.head:SetText(tostring(remote.leader) .. " runs this PUG")
        rem.info:SetText(string.format("%s  ·  %d SR per player%s  ·  %s", ns.Loot:InstanceName(remote.inst), remote.n or 1,
            remote.multi and " (same item allowed)" or "", remote.st == "locked" and (H.yellow .. "SR locked|r") or (H.green .. "SR open|r")))
        local mine = {}
        for _, id in ipairs(remote.mySR or {}) do table.insert(mine, ns.ItemColored(id)) end
        rem.mine:SetText("Your SR: " .. (#mine > 0 and table.concat(mine, ", ") or (H.yellow .. "none yet|r")) .. "\n" .. ns.Pug:AckText())
        return
    end
    if not s then
        self.ph2.title:SetText("PUG")
        self.ph2.sub:SetText("Soft reserves for groups from the world")
        self.ugInstBtn:SetText(ns.Loot:InstanceName(self.ugInst))
        for n, b in pairs(self.ugCountBtns) do W.SetActive(b, n == self.ugCount) end
        for sec, b in pairs(self.ugTimeBtns) do W.SetActive(b, sec == self.ugTime) end
        self.ugMulti:SetText("Same item more times (best roll): " .. (self.ugMultiOn and "ON" or "OFF"))
        W.SetActive(self.ugMulti, self.ugMultiOn)
        local data = {}
        for _, h in ipairs(ns.Pug:History()) do
            local np = 0
            for _ in pairs(h.sr or {}) do np = np + 1 end
            local sess = h
            table.insert(data, {
                cols = { string.format("%s  %s%s|r", ns.Loot:InstanceName(h.instance), H.muted, date("%d.%m. %H:%M", h.started or 0)),
                    string.format("%s%d SR · %d awarded|r", H.muted, np, #(h.awards or {})) },
                btn = { text = "Report", w = 64, fn = function() UI:PugReport(sess) end },
            })
        end
        -- data owner: PUG-y ostatných členov guildy (prišli šepotom po ich skončení)
        if ns:Leader() and ns:IsSource() then
            for _, h in ipairs(ns.Pug:Reports()) do
                local np = 0
                for _ in pairs(h.sr or {}) do np = np + 1 end
                local sess = h
                table.insert(data, {
                    cols = { string.format("%s  %s%s|r", ns.Loot:InstanceName(h.instance), H.muted, date("%d.%m. %H:%M", h.started or 0)),
                        string.format("%s%s|r %s· %d awarded|r", H.text, ((h.from or h.leader or "?"):match("^(%S+)")), H.muted, #(h.awards or {})) },
                    btn = { text = "Report", w = 64, fn = function() UI:PugReport(sess) end },
                })
            end
        end
        if #data == 0 then table.insert(data, { wide = true, cols = { H.muted .. "No PUG sessions yet.|r" } }) end
        self.ugHist:SetData(data)
        return
    end

    self.ph2.title:SetText("PUG: " .. ns.Loot:InstanceName(s.instance))
    self.ph2.sub:SetText(string.format("%d SR per player%s  ·  whisper %s: !sr [item]  ·  %s  ·  no guild points",
        s.srCount, s.multiSR and " (same item allowed)" or "", ns.PlayerName(), s.status == "open" and (H.green .. "SR open|r") or (H.yellow .. "SR locked|r")))
    self.ugLock:SetText(s.status == "open" and "Lock SR" or "Unlock SR")
    local whoName = self.ugWhoName or ns.PlayerName()
    self.ugWho:SetText("For: " .. ((self.ugWhoName and self.ugWhoName ~= ns.PlayerName()) and whoName or "me"))
    self.ugTimeBtn:SetText("Roll time: " .. (s.rollTime or 20) .. " s")

    -- hráči: skupina + všetci so SR
    local rows, seen = {}, {}
    local inGroup = {}
    for _, n in ipairs(ns.Pug:GroupNames()) do
        local key = ns.Pug:FindName(n) or n
        inGroup[key] = true
        if not seen[key] then seen[key] = true table.insert(rows, key) end
    end
    for n in pairs(s.sr) do
        if not seen[n] then seen[n] = true table.insert(rows, n) end
    end
    table.sort(rows, function(a, b)
        local sa, sb = s.sr[a] and 1 or 0, s.sr[b] and 1 or 0
        if sa ~= sb then return sa < sb end -- najprv tí bez SR
        return a < b
    end)
    local nGroup, nSR, nNo = 0, 0, 0
    local data = {}
    for _, name in ipairs(rows) do
        local items = s.sr[name]
        if inGroup[name] then nGroup = nGroup + 1 end
        if items then nSR = nSR + 1 elseif inGroup[name] then nNo = nNo + 1 end
        local nm = name
        local who = (inGroup[name] and "" or (H.muted .. " (not in group)|r"))
        table.insert(data, {
            cols = { ns:ClassColorName(name) .. who,
                items and ItemLinks(items) or (H.yellow .. "no SR yet|r"),
                H.muted .. (items and (FROM_TEXT[s.srFrom[name]] or "") or "") .. "|r" },
            btn = items and { text = "Clear", w = 52, fn = function()
                W.Confirm("Clear the SR of " .. nm .. "?", function() ns.Pug:SetSR(nm, {}) end)
            end } or { text = "+ SR", w = 52, fn = function()
                UI.ugWhoName = nm
                UI:Refresh()
                UI.ugItem:SetFocus()
            end },
        })
    end
    if #data == 0 then table.insert(data, { wide = true, cols = { H.muted .. "Nobody yet. Invite players and post the rules with /rw.|r" } }) end
    self.ugList:SetData(data)

    local nHR = 0
    local hrData = {}
    for id, e in pairs(s.hr) do
        nHR = nHR + 1
        local iid = id
        table.insert(hrData, { itemID = id, cols = { ns.ItemColored(id), ns:ClassColorName(e.name or "?") },
            btn = { text = "x", w = 26, style = "danger", fn = function() ns.Pug:RemoveHR(iid) end } })
    end
    if #hrData == 0 then table.insert(hrData, { wide = true, cols = { H.muted .. "None. Items here go to the player without a roll.|r" } }) end
    self.ugHR:SetData(hrData)

    local awData = {}
    for i = #s.awards, 1, -1 do
        local a = s.awards[i]
        table.insert(awData, { itemID = a.item, cols = { ns.ItemColored(a.item),
            ns:ClassColorName(a.winner) .. " " .. H.muted .. (a.status == "done" and "(done)" or "(trade)") .. "|r" } })
    end
    if #awData == 0 then table.insert(awData, { wide = true, cols = { H.muted .. "Nothing awarded yet.|r" } }) end
    self.ugAw:SetData(awData)

    self.ugStats.group.val:SetText(nGroup)
    self.ugStats.sr.val:SetText(nSR)
    self.ugStats.nosr.val:SetText((nNo > 0 and H.yellow or "") .. nNo)
    self.ugStats.hr.val:SetText(nHR)
end

-- Výpis jednej PUG session do chatu (kto čo vyhral)
function UI:PugReport(s)
    ns:Chat(string.format("GuildSR PUG %s %s%s - %d awarded:", ns.Loot:InstanceName(s.instance), date("%d.%m. %H:%M", s.started or 0),
        (s.from or s.leader) and (" (led by " .. (s.from or s.leader) .. ")") or "", #(s.awards or {})))
    for _, a in ipairs(s.awards or {}) do
        ns:Chat(string.format("  %s -> %s (%s)", ns.ItemColored(a.item), a.winner or "?", a.how or ""))
    end
end

-- Import zo softres.it
function UI:ShowPugImport()
    if not self.pugImport then
        local f = W.Window("GuildSRPugImport", 560, 360, "IMPORT FROM SOFTRES.IT")
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        local help = W.Label(f, "On softres.it open your raid, click 'Gargul Export' (or CSV), copy everything and paste it here (Ctrl+V).", "GameFontHighlightSmall", C.text)
        help:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -36)
        help:SetPoint("RIGHT", f, "RIGHT", -16, 0)
        help:SetJustifyH("LEFT")
        local box = W.Panel(f)
        box:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -70)
        box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 60)
        local sf = W.Scroll(box)
        sf:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
        sf:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
        local eb = CreateFrame("EditBox", nil, sf.content)
        eb:SetMultiLine(true)
        eb:SetMaxLetters(0)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(500)
        eb:SetAutoFocus(false)
        eb:SetPoint("TOPLEFT")
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        eb:SetScript("OnTextChanged", function(self) sf:SetContentHeight(self:GetHeight()) end)
        box:EnableMouse(true)
        box:SetScript("OnMouseDown", function() eb:SetFocus() end)
        f.eb = eb
        f.status = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 24)
        f.status:SetPoint("RIGHT", f, "RIGHT", -140, 0)
        f.status:SetJustifyH("LEFT")
        local go = W.Btn(f, "Import", 110, function()
            local players, nhr = ns.Pug:Import(f.eb:GetText(), {
                inst = UI.ugInst, srCount = UI.ugCount, rollTime = UI.ugTime, multi = UI.ugMultiOn,
            })
            if players then
                local s = ns.Pug:Active()
                ns:Print(string.format("softres.it import: %d players, %d hard reserves - %s, %d SR%s.", players, nhr,
                    ns.Loot:InstanceName(s.instance), s.srCount, s.multiSR and ", same item allowed" or ""), "important")
                f.eb:SetText("")
                f:Hide()
                UI:Refresh()
            else
                f.status:SetText(H.red .. tostring(nhr) .. "|r")
            end
        end, "primary", 30)
        go:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 16)
        self.pugImport = f
        f:SetScale(self:Scale())
    end
    self.pugImport.status:SetText("")
    self.pugImport:Show()
    self.pugImport.eb:SetFocus()
end

-- Pre koho pridávam SR / hard reserve
function UI:PugPlayerMenu(anchor)
    local s = ns.Pug:Active()
    if not s then return end
    local me = ns.PlayerName()
    local names, seen = {}, { [me:lower()] = true }
    for _, n in ipairs(ns.Pug:GroupNames()) do
        if not seen[n:lower()] then seen[n:lower()] = true table.insert(names, n) end
    end
    for n in pairs(s.sr) do
        if not seen[n:lower()] then seen[n:lower()] = true table.insert(names, n) end
    end
    table.sort(names)
    local cur = self.ugWhoName or me
    local entries = { { text = "Me (" .. me .. ")", checked = cur == me, fn = function() UI.ugWhoName = nil UI:Refresh() end } }
    for _, n in ipairs(names) do
        local has = s.sr[ns.Pug:FindName(n) or n]
        table.insert(entries, { text = ns:ClassColorName(n) .. (has and ("  " .. H.green .. "(SR)|r") or ""), checked = cur == n,
            fn = function() UI.ugWhoName = n UI:Refresh() end })
    end
    table.insert(entries, { text = H.muted .. "Other player...|r", fn = function()
        W.Ask("Player name:", "", function(txt)
            local n = ns.Pug.Norm(txt)
            if n then UI.ugWhoName = n UI:Refresh() end
        end)
    end })
    self:ShowMenu(anchor, entries)
end

-- Výber itemu: najprv boss, potom jeho itemy
function UI:PugItemMenu(anchor)
    local s = ns.Pug:Active()
    if not s then return end
    local bosses, byBoss = {}, {}
    for _, e in ipairs(ns.Loot:GetItems(s.instance)) do
        if not byBoss[e.boss] then byBoss[e.boss] = {} table.insert(bosses, e.boss) end
        table.insert(byBoss[e.boss], e.id)
    end
    local entries = {}
    for _, boss in ipairs(bosses) do
        table.insert(entries, { text = boss .. "  " .. H.muted .. "(" .. #byBoss[boss] .. ")|r", fn = function()
            local items = {}
            for _, id in ipairs(byBoss[boss]) do
                table.insert(items, { text = ns.ItemColored(id), fn = function()
                    local _, link = ns.ItemInfo(id)
                    UI.ugItem:SetText(link or tostring(id))
                end })
            end
            UI:ShowMenu(anchor, items)
        end })
    end
    if #entries == 0 then table.insert(entries, { text = H.muted .. "No loot table for this instance.|r" }) end
    self:ShowMenu(anchor, entries)
end
