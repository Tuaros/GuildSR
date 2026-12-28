-- GuildSR - Roll okno (v0.3). Vyskočí každému s addonom, keď správca raidu spustí roll.
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX

local FW, FH = 420, 420
local MAX_ROWS = 8

function UI:CreateRollFrame()
    local f = W.Window("GuildSRRollFrame", FW, FH, "LOOT ROLL")
    f:SetPoint("RIGHT", UIParent, "RIGHT", -240, 60)
    f:Hide()
    f.close:SetScript("OnClick", function()
        local c = ns.Roll.current
        if c and c.remote then ns.Roll.current = nil end
        f:Hide()
    end)

    f.icon = W.ItemIcon(f, 48)
    f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -36)
    f.icon:EnableMouse(true)
    f.icon:SetScript("OnEnter", function(self)
        local c = ns.Roll.current
        if c then GameTooltip:SetOwner(self, "ANCHOR_LEFT") GameTooltip:SetItemByID(c.item) GameTooltip:Show() end
    end)
    f.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.name = W.Label(f, "", "GameFontNormalLarge")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 12, -2)
    f.name:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    f.name:SetWordWrap(false)
    f.sub = W.Label(f, "", "GameFontHighlightSmall", C.muted)
    f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -5)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    f.sub:SetWordWrap(false)

    f.timeBar = W.Bar(f, 6)
    f.timeBar:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -100)
    f.timeBar:SetWidth(FW - 32)
    f.timeBar.wantWidth = FW - 32
    f.timer = W.Label(f, "", "GameFontHighlightSmall", C.text)
    f.timer:SetPoint("TOPLEFT", f.timeBar, "BOTTOMLEFT", 0, -6)
    f.mode = W.Label(f, "", "GameFontHighlightSmall", C.muted)
    f.mode:SetPoint("TOPRIGHT", f.timeBar, "BOTTOMRIGHT", 0, -6)

    local cap = W.Caption(f, "RESULTS  (roll + bonus)")
    cap:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -136)
    -- viac hráčov, ako sa zmestí riadkov: aspoň počet zvyšných
    f.more = W.Label(f, "", "GameFontHighlightSmall", C.muted)
    f.more:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -136)
    f.rows = {}
    for i = 1, MAX_ROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetSize(FW - 32, 26)
        r:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -154 - (i - 1) * 28)
        r.cls = W.ClassIcon(r, 16)
        r.cls:SetPoint("LEFT", 0, 0)
        r.name = W.Label(r, "", "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", r.cls, "RIGHT", 6, 0)
        r.name:SetWidth(100)
        r.name:SetWordWrap(false)
        r.bar = W.Bar(r, 10)
        r.bar:SetPoint("LEFT", r, "LEFT", 126, 0)
        r.bar:SetWidth(128)
        r.bar.wantWidth = 128
        r.val = W.Label(r, "", "GameFontHighlightSmall")
        r.val:SetPoint("RIGHT", r, "RIGHT", 0, 0)
        -- vysvetlivka k riadku (druh rollu, +1 MS)
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self)
            local tips = {
                SR = "Soft reserve: roll + bonus. SR rolls win before everyone else.",
                MS = "Main spec (/roll 100). Wins after SR.",
                OS = "Off spec (/roll 99). Wins only if nobody rolled SR or main spec.",
                Gold = "Gold (/roll 98) - only wants to sell the item. Lowest priority.",
            }
            local t = self.pending and "Has an SR on this item but has not rolled yet." or tips[self.kind or ""]
            if not t then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.kind == "MS" and self.plus and "Main spec +1" or (self.kind or "SR"), 1, 1, 1)
            GameTooltip:AddLine(ns.L(t), nil, nil, nil, true)
            if self.plus then
                GameTooltip:AddLine(ns.L(string.format("+1 rule: already won %d item%s with a main spec roll in this raid, so this roll comes after the other main spec rolls (still before off spec and gold).",
                    self.plus, self.plus == 1 and "" or "s")), 1, 0.82, 0, true)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.rows[i] = r
    end
    f.waiting = W.Label(f, "Waiting for rolls...", "GameFontHighlightSmall", C.muted)
    f.waiting:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -158)

    local function DoRoll(max)
        if RandomRoll then RandomRoll(1, max) else SlashCmdList.RANDOM("1 " .. max) end
    end
    -- ikonka vľavo od textu tlačidla (text aj ikonka ostanú spolu v strede)
    local function Icon(b, tex, crop)
        b.icon = b:CreateTexture(nil, "OVERLAY")
        b.icon:SetSize(16, 16)
        b.icon:SetTexture(tex)
        if crop then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        local fs = b:GetFontString()
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", b, "CENTER", 10, 0)
        b.icon:SetPoint("RIGHT", fs, "LEFT", -6, 0)
    end
    local DICE = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
    local W3 = (FW - 44) / 3
    f.roll = W.Btn(f, "Main spec (100)", W3, function() DoRoll(100) end, "primary", 34)
    f.roll:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 52)
    Icon(f.roll, DICE)
    f.rollOS = W.Btn(f, "Off spec (99)", W3, function() DoRoll(99) end, nil, 34)
    f.rollOS:SetPoint("LEFT", f.roll, "RIGHT", 6, 0)
    -- off spec: dve zbrane (druhý spec), aby sa nepletlo s main spec
    Icon(f.rollOS, "Interface\\Icons\\Ability_DualWield", true)
    f.rollGold = W.Btn(f, "Gold (98)", W3, function() DoRoll(98) end, nil, 34)
    f.rollGold:SetPoint("LEFT", f.rollOS, "RIGHT", 6, 0)
    Icon(f.rollGold, "Interface\\MoneyFrame\\UI-GoldIcon")
    f.rollGold:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Gold (to sell)")
        GameTooltip:AddLine(ns.L("Roll for the item to sell it or vendor it. Lowest priority: you get it only if nobody rolled SR, main spec or off spec. Without the addon: /roll 98."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.rollGold:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.roll:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Rolling order")
        GameTooltip:AddLine(ns.L("1. SR players: roll + bonus\n2. Main spec: /roll 100\n3. Off spec: /roll 99\n4. Gold (to sell): /roll 98"), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Only the highest group in which someone rolled can win."), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    f.roll:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- iba pre toho, kto roll spustil
    f.finish = W.Btn(f, "End roll", 72, function() ns.Roll:Finish() end, nil, 28)
    f.finish:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 14)
    f.award = W.Btn(f, "Award", 92, function()
        local c = ns.Roll.current
        if c and c.winner then ns.Roll:Award(c.winner.name) end
    end, "success", 28)
    f.award:SetPoint("LEFT", f.finish, "RIGHT", 6, 0)
    f.award:GetFontString():SetWidth(84)
    f.award:GetFontString():SetWordWrap(false)
    -- šípka vedľa Award: prideliť niekomu inému (obísť výsledok rollu)
    f.awardTo = W.Btn(f, "", 22, function(btn) UI:AwardOtherMenu(btn) end, "success", 28)
    f.awardTo:SetPoint("LEFT", f.award, "RIGHT", 2, 0)
    f.awardTo.arrow = f.awardTo:CreateTexture(nil, "OVERLAY")
    f.awardTo.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
    f.awardTo.arrow:SetTexCoord(0.22, 0.78, 0.25, 0.75)
    f.awardTo.arrow:SetSize(14, 12)
    f.awardTo.arrow:SetPoint("CENTER", 0, 0)
    f.awardTo:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Award to someone else")
        GameTooltip:AddLine(ns.L("Pick any player in the group, ignoring the roll result."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.awardTo:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.reroll = W.Btn(f, "Reroll tie", 78, function() ns.Roll:RerollTie() end, nil, 28)
    f.reroll:SetPoint("LEFT", f.awardTo, "RIGHT", 6, 0)
    f.cancel = W.Btn(f, "Cancel", 64, function() ns.Roll:Cancel() end, "danger", 28)
    f.cancel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)

    -- testovací roll: simulované rolly a pohľad hráča
    f.testBadge = W.Pill(f, 50, 18)
    f.testBadge:SetPoint("LEFT", f.title, "RIGHT", 8, 0)
    f.fake = W.Btn(f, "Add fake rolls", 170, function() ns.Roll:AddFakeRolls() end, nil, 26)
    f.fake:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 92)
    f.view = W.Btn(f, "Player view", 170, function()
        local c = ns.Roll.current
        if c then c.viewAsPlayer = not c.viewAsPlayer UI:RefreshRoll() end
    end, nil, 26)
    f.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 92)

    f:SetScript("OnUpdate", function(self, elapsed)
        self.acc = (self.acc or 0) + elapsed
        if self.acc < 0.1 then return end
        self.acc = 0
        local c = ns.Roll.current
        if c and not c.finished then
            local left = math.max(0, c.endsAt - GetTime())
            local dur = math.max(1, c.duration or 20)
            W.SetBar(self.timeBar, left / dur, left < 5 and C.red or UI:Accent())
            self.timer:SetText(string.format("%s%ds|r left", left < 5 and H.red or H.white, math.ceil(left)))
        end
    end)
    self.rollFrame = f
    f:SetScale(self:Scale())
end

function UI:RefreshRoll()
    local c = ns.Roll.current
    if not c then
        if self.rollFrame then self.rollFrame:Hide() end
        return
    end
    if not self.rollFrame then self:CreateRollFrame() end
    local f = self.rollFrame
    local starter = not c.remote
    local master = starter and not c.viewAsPlayer
    local me = ns.PlayerName()
    local testCtl = c.test and starter
    f.testBadge:SetShown(c.test or c.pug)
    if c.test then W.SetPill(f.testBadge, "TEST", "yellow") elseif c.pug then W.SetPill(f.testBadge, "PUG", "blue") end
    f.fake:SetShown(testCtl)
    f.view:SetShown(testCtl)
    if testCtl then
        f.fake:SetEnabled(not c.finished)
        f.view:SetText(c.viewAsPlayer and "Back to manager view" or "Player view")
        W.SetActive(f.view, c.viewAsPlayer)
    end

    W.SetItemIcon(f.icon, c.item)
    f.name:SetText(ns.ItemColored(c.item))
    local raid = ns:GetRaid(c.raidId)
    local bossTxt = raid and ns.Loot:BossOf(raid.instance, c.item)
    local nSR = 0
    for _ in pairs(c.holders or {}) do nSR = nSR + 1 end
    f.sub:SetText(string.format("%s%s  ·  started by %s", bossTxt and (bossTxt .. "  ·  ") or "", W.ItemSlotText(c.item), c.master or "?"))
    if c.tie then
        f.mode:SetText(H.yellow .. "Tie reroll|r")
    elseif c.hasSR then
        f.mode:SetText(H.green .. nSR .. " SR - SR rolls win first|r")
    else
        f.mode:SetText(H.muted .. "No SR - main spec > off spec|r")
    end

    -- výsledky: rolly + SR hráči, ktorí ešte nerollli
    local list = ns.Roll:Evaluate() or {}
    local rolled = {}
    for _, e in ipairs(list) do rolled[e.name] = true end
    local waiting = {}
    for n, b in pairs(c.holders or {}) do
        if not rolled[n] then table.insert(waiting, { name = n, bonus = b }) end
    end
    table.sort(waiting, function(a, b) return a.bonus > b.bonus end)
    local maxTotal = 100
    for _, e in ipairs(list) do maxTotal = math.max(maxTotal, e.total) end
    for _, e in ipairs(waiting) do maxTotal = math.max(maxTotal, 100 + e.bonus) end

    local winnerName = c.winner and c.winner.name or c.winnerName
    local i = 0
    local function row(name, roll, bonus, eligible, pending, kind, plus)
        i = i + 1
        local r = f.rows[i]
        if not r then return end
        W.SetClassIcon(r.cls, name)
        local cc = W.ClassColor(name)
        local isWin = winnerName == name
        local nRolls = c.multi and c.multi[name] or 1
        r.kind, r.plus, r.pending = kind or "SR", plus, pending
        r.name:SetText((isWin and "> " or "") .. name .. (nRolls > 1 and (" " .. H.muted .. nRolls .. "x|r") or ""))
        if eligible then r.name:SetTextColor(cc[1], cc[2], cc[3]) else r.name:SetTextColor(0.45, 0.45, 0.45) end
        if pending then
            W.SetBar(r.bar, 0, nil, bonus / maxTotal, C.green)
            r.val:SetText(H.muted .. (bonus > 0 and ("+" .. bonus .. " · ") or "") .. "waiting|r")
        else
            local a = eligible and (isWin and { 0.98, 0.8, 0.08 } or UI:Accent()) or { 0.35, 0.35, 0.35 }
            W.SetBar(r.bar, roll / maxTotal, a, bonus > 0 and (bonus / maxTotal) or nil, C.green)
            if bonus > 0 then
                r.val:SetText(string.format("%d %s+ %d|r = %s%d|r", roll, H.green, bonus, isWin and H.yellow or H.white, roll + bonus))
            else
                local rolls = c.all and c.all[name]
                if rolls and #rolls > 1 then
                    local parts = {}
                    for _, v in ipairs(rolls) do table.insert(parts, v == roll and ((isWin and H.yellow or H.white) .. v .. "|r") or (H.muted .. v .. "|r")) end
                    r.val:SetText(H.green .. "SR|r " .. table.concat(parts, H.muted .. " / |r"))
                    r:Show()
                    return
                end
                local tag = kind == "OS" and (H.blue .. "OS|r ") or (kind == "Gold" and (H.yellow .. "Gold|r ") or (kind == "SR" and (H.green .. "SR|r ") or (H.muted .. "MS" .. (plus and (" +" .. plus) or "") .. "|r ")))
                r.val:SetText(tag .. (eligible and (isWin and H.yellow or H.white) or H.muted) .. roll .. "|r")
            end
        end
        r:Show()
    end
    for _, e in ipairs(list) do row(e.name, e.roll, e.bonus, e.eligible, false, e.kind, e.plus) end
    if not c.finished then
        for _, e in ipairs(waiting) do row(e.name, 0, e.bonus, true, true) end
    end
    for j = i + 1, MAX_ROWS do f.rows[j]:Hide() end
    f.more:SetText(i > MAX_ROWS and ("+" .. (i - MAX_ROWS) .. " more (lower)") or "")
    f.waiting:SetShown(i == 0)

    local myRoll = c.rolls and c.rolls[me]
    local myMax = c.multi and c.multi[me] or 1
    local myCount = c.all and c.all[me] and #c.all[me] or (myRoll and 1 or 0)
    local again = myRoll and myCount < myMax
    local canRoll = not c.finished and (not myRoll or again) and (not c.allowed or c.allowed[me])
    local mySR = c.holders and c.holders[me]
    f.roll:SetEnabled(canRoll)
    f.rollOS:SetEnabled(canRoll and not mySR)
    f.rollOS:SetShown(not mySR and not myRoll)
    f.rollGold:SetEnabled(canRoll and not mySR)
    f.rollGold:SetShown(not mySR and not myRoll)
    f.roll:SetWidth((mySR or myRoll) and (FW - 32) or ((FW - 44) / 3))
    -- po rolle / pri SR je tlačidlo cez celú šírku: ikonka podľa toho, čím hráč rollol
    local myKind = c.kinds and c.kinds[me]
    f.roll.icon:SetTexture(myKind == "Gold" and "Interface\\MoneyFrame\\UI-GoldIcon" or "Interface\\Buttons\\UI-GroupLoot-Dice-Up")
    if again and not c.finished then
        f.roll:SetText(string.format("Roll again (%d/%d)  best: %d", myCount + 1, myMax, myRoll))
    elseif myRoll then
        local k = c.kinds and c.kinds[me]
        f.roll:SetText("You rolled " .. myRoll .. (mySR and (" + " .. mySR) or (k == "OS" and " (off spec)" or (k == "Gold" and " (gold)" or " (main spec)"))))
    elseif mySR then
        f.roll:SetText(mySR > 0 and ("Roll SR (100)  +" .. mySR .. " bonus") or "Roll SR (100)")
    else
        f.roll:SetText("Main spec (100)")
    end

    f.finish:SetShown(master)
    f.award:SetShown(master)
    f.awardTo:SetShown(master)
    f.reroll:SetShown(master)
    f.cancel:SetShown(master)
    if master then
        f.finish:SetEnabled(not c.finished)
        f.award:SetEnabled(c.finished and c.winner ~= nil)
        f.awardTo:SetEnabled(c.finished)
        f.award:SetText(c.winner and ("Award " .. (c.winner.name:match("^(%S+)") or c.winner.name)) or "Award")
        f.reroll:SetEnabled(c.finished and c.tied ~= nil)
    end
    local base = master and 52 or 14
    local shown = math.max(1, i)
    f:SetHeight(160 + math.min(shown, MAX_ROWS) * 28 + 12 + 34 + base + (testCtl and 38 or 0))
    f.fake:ClearAllPoints() f.view:ClearAllPoints()
    f.fake:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, base)
    f.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, base)
    f.roll:ClearAllPoints()
    f.roll:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, base + (testCtl and 38 or 0))

    if c.finished then
        W.SetBar(f.timeBar, 0)
        local txt
        if master then
            txt = c.winner and (H.green .. "Winner: " .. c.winner.name .. (c.test and " (test)" or " - press Award") .. "|r") or (c.tied and (H.yellow .. "Tie - reroll.|r") or (H.muted .. "Nobody rolled.|r"))
        else
            txt = winnerName and (H.green .. "Winner: " .. winnerName .. "|r") or (c.tied and (H.yellow .. "Tie - reroll|r") or (H.muted .. "Finished|r"))
        end
        f.timer:SetText(txt)
        if not master and GuildSRDB.ui.autoCloseRoll ~= false and f.closeFor ~= c then
            f.closeFor = c
            C_Timer.After(6, function()
                local cur = ns.Roll.current
                if cur ~= c or c.viewAsPlayer then return end
                if c.remote then ns.Roll.current = nil end
                f:Hide()
            end)
        end
    end
    if f.lastRoll ~= c then
        f.lastRoll = c
        f:Show()
        f:Raise()
        if PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN or 850) end
    end
    f:Show()
end

-- Menu "prideliť inému": najprv rollujúci (podľa výsledku), potom SR hráči a zvyšok skupiny
function UI:AwardOtherMenu(anchor)
    local c = ns.Roll.current
    if not c or not c.finished then return end
    local entries, seen = {}, {}
    local function add(name, extra)
        if not name or seen[name:lower()] then return end
        seen[name:lower()] = true
        table.insert(entries, { text = ns:ClassColorName(name) .. (extra and ("  " .. extra) or ""),
            checked = c.winner and c.winner.name == name,
            fn = function()
                W.Confirm(string.format("Award %s to %s?\n(ignores the roll result)", c.link or "item", name), function()
                    ns.Roll:Award(name)
                end)
            end })
    end
    for _, e in ipairs(ns.Roll:Evaluate() or {}) do
        local txt = e.sr and string.format("%sSR %d+%d|r", H.green, e.roll, e.bonus) or string.format("%s%s %d|r", H.muted, e.kind, e.roll)
        add(e.name, txt)
    end
    for n, b in pairs(c.holders or {}) do add(n, H.green .. "SR +" .. b .. "|r") end
    local others = {}
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do table.insert(others, m.name) end
    table.sort(others)
    for _, n in ipairs(others) do add(n) end
    if #entries == 0 then table.insert(entries, { text = H.muted .. "Nobody in the group|r" }) end
    self:ShowMenu(anchor, entries)
end
