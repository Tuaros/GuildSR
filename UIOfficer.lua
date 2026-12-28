-- GuildSR - záložka Officer (v0.3): plánovanie raidov s dátumom, pravidlá bodov, itemy, dáta
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX

-- pravidlá zapnuté / vypnuté (v dátach 1 / 0): v okne prepínač On / Off
local TOGGLE = { rcOfficers = true, plusOneMS = true, autoLock = true }
local CONFIG_FIELDS = {
    { "srPerRaid", "SR per raid", "Default number of items each player can soft-reserve in a new raid (1 to 20). You can change it for one raid under Plan a raid (SR per player)." },
    { "bonusPerRaid", "Bonus per raid", "Points a player gains on each reserved item for every raid they attend (Present) with the same SR. The points are added to their /roll for that item." },
    { "benchBonus", "Bench bonus", "Points for a player on the bench (online and on time) who has an SR. Players who signed up but have no status when the raid is closed also get Bench." },
    { "latePenalty", "Late penalty", "Subtracted from the raid bonus when a player comes late (default +100 - 50 = +50)." },
    { "noShowPenalty", "No-show penalty", "Subtracted from the points of each reserved item when a player had an SR, did not sign up and did not come. It also counts as an absence." },
    { "resetAfterMisses", "Reset after X absences", "After this many absences in a row (No-show) all of the player's points in that instance are reset to 0. Excused does not count." },
    { "rollTime", "Default roll time (s)", "How many seconds players have to /roll. The raid lead can change it for one raid in the Loot tab." },
    { "minQuality", "Min. quality in loot window", "Lowest item quality shown in the loot panel and recorded as a drop: 2 = green, 3 = blue, 4 = epic, 5 = legendary." },
    { "rcOfficers", "Buff check for officers", "On = officers in the raid also see the buffs and consumables overview when a ready check starts. Off = only the one who started the ready check (the raid lead) sees it. Players always see in chat what they are missing." },
    { "plusOneMS", "+1 main spec rule", "On = a player who already won an item with a main spec roll in this raid rolls after everyone else on the next main spec rolls (still before off spec and gold). SR rolls are not affected and SR wins don't count.\n\nExample: Anna won boots with MS 95. On the next item Anna rolls MS 99 and Bob MS 40 - Bob wins, because Anna has +1. If only Anna rolls main spec, she still wins (before off spec).\n\nOff (default): the highest main spec roll always wins.\n\nFor one raid you can turn it on or off under Plan a raid (+1 MS button) or by clicking the raid under Planned raids." },
    { "autoLock", "Auto lock SR", "On = SRs lock by themselves 2 minutes after the raid start time, so nobody changes them during the raid. The data owner's addon does it (also when they log in later, up to 12 hours after the start). A raid planned at the last minute stays open at least 30 minutes for SRs.\n\nA raid that was already locked once (by hand or automatically) is not locked again: Unlock SR in the Raid tab opens it and it stays open.\n\nOff: lock the SRs yourself with Lock SR." },
    { "officerMaxRank", "Officer rank (0=GM) - GM only", "Which guild ranks count as officers in GuildSR, by rank number in the guild (0 = GM, 1 = the rank below, ...). Every rank up to this number is an officer: 0 = only the GM, 1 = GM and rank 1, 2 = GM, rank 1 and rank 2. Officers can plan raids and use the officer tools (with a data owner set, only the data owner changes data). Only the GM can change this." },
}

local function Section(parent, title, x, y, w, h)
    local box = W.Panel(parent)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    box:SetSize(w, h)
    local cap = W.Caption(box, title)
    cap:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -14)
    return box
end

function UI:BuildOfficerPage(p)
    self.oh = self:PageHeader(p, false)
    self.oh.crumb:SetText("Officer")
    self.oh.title:SetText("Officer tools")
    self.oNotice = W.Label(p, "", "GameFontHighlight", C.muted)
    self.oNotice:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -100)

    local b = CreateFrame("Frame", nil, p)
    b:SetAllPoints()
    self.oBox = b

    -- Naplánovať raid
    local s1 = Section(b, "PLAN A RAID", 20, -96, 520, 250)
    self.newInst = self.newInst or ns.Loot:CurrentInstance() or ns.Loot:Instances()[1]
    local l1 = W.Label(s1, "Instance", "GameFontHighlightSmall", C.muted)
    l1:SetPoint("TOPLEFT", s1, "TOPLEFT", 16, -40)
    self.oInst = W.Btn(s1, "", 240, function(btn)
        UI:InstanceMenu(btn, UI.newInst, function(key) UI.newInst = key UI:Refresh() end)
    end, nil, 28)
    self.oInst:SetPoint("TOPLEFT", l1, "BOTTOMLEFT", 0, -4)
    -- +1 MS pre tento raid: pravidlo guildy / zapnuté / vypnuté
    self.oPlus = W.Btn(s1, "", 220, function(btn)
        UI:PlusOneMenu(btn, UI.newPlusOne, function(v) UI.newPlusOne = v UI:RefreshOfficer() end)
    end, nil, 28)
    self.oPlus:SetPoint("LEFT", self.oInst, "RIGHT", 12, 0)
    W.Tip(self.oPlus, "+1 main spec rule for this raid", "A player who already won an item with a main spec roll in this raid rolls after everyone else on the next main spec rolls (still before off spec and gold).\n\nGuild rule = the rule from Point rules. On / Off = only for this raid. You can change it later by clicking the raid under Planned raids.")

    local l2 = W.Label(s1, "Date (dd.mm.)", "GameFontHighlightSmall", C.muted)
    l2:SetPoint("TOPLEFT", s1, "TOPLEFT", 16, -100)
    self.oDay = W.EditBox(s1, 90, "24.12.")
    self.oDay:SetPoint("TOPLEFT", l2, "BOTTOMLEFT", 0, -4)
    local l3 = W.Label(s1, "Time (hh:mm)", "GameFontHighlightSmall", C.muted)
    l3:SetPoint("TOPLEFT", s1, "TOPLEFT", 120, -100)
    self.oTime = W.EditBox(s1, 80, "now")
    self.oTime:SetPoint("TOPLEFT", l3, "BOTTOMLEFT", 0, -4)
    local l4 = W.Label(s1, "SR per player", "GameFontHighlightSmall", C.muted)
    l4:SetPoint("TOPLEFT", s1, "TOPLEFT", 214, -100)
    self.oSR = W.EditBox(s1, 50)
    self.oSR:SetPoint("TOPLEFT", l4, "BOTTOMLEFT", 0, -4)
    -- rýchle tlačidlá dní
    self.oQuick = {}
    for i = 0, 6 do
        local qb = W.Btn(s1, "", 62, function()
            local t = ns.Now() + i * 86400
            UI.oDay:SetText(date("%d.%m.", t))
            if strtrim(UI.oTime:GetText() or "") == "" then UI.oTime:SetText("20:00") end
            UI:RefreshOfficer()
        end, nil, 22)
        qb:SetPoint("TOPLEFT", s1, "TOPLEFT", 16 + i * 68, -158)
        self.oQuick[i] = qb
    end
    self.oPreview = W.Label(s1, "", "GameFontHighlightSmall")
    self.oPreview:SetPoint("BOTTOMLEFT", s1, "BOTTOMLEFT", 16, 22)
    self.oPreview:SetWidth(400) -- nesmie zasahovať pod tlačidlo Create raid
    self.oPreview:SetJustifyH("LEFT")
    self.oPreview:SetWordWrap(false)
    self.oCreate = W.Btn(s1, "Create raid", 130, function()
        local day, tm = strtrim(UI.oDay:GetText() or ""), strtrim(UI.oTime:GetText() or "")
        local when = UI:RaidDateFromInput(day, tm)
        if not when then ns:Print("Date must be dd.mm. and time hh:mm, e.g. 24.12. and 20:00.", "important") return end
        if when < math.floor(ns.Now() / 60) * 60 then
            ns:Print("The raid can't be in the past - pick a later date or time.", "important") return
        end
        local srTxt = strtrim(UI.oSR:GetText() or "")
        local sr = tonumber(srTxt)
        if srTxt ~= "" and (not sr or sr < 1 or sr > 20 or sr % 1 ~= 0) then
            ns:Print("SR per player must be a number from 1 to 20 (maximum 20).", "important")
            return
        end
        UI:CreateRaid(UI.newInst, sr, when, UI.newPlusOne)
        UI.oDay:SetText("") UI.oTime:SetText("") UI.newPlusOne = nil
    end, "primary", 32)
    self.oCreate:SetPoint("BOTTOMRIGHT", s1, "BOTTOMRIGHT", -16, 14)
    self.oRH = W.Btn(s1, "Import from Raid-Helper", 170, function() UI:ShowRaidHelperImport() end, nil, 24)
    self.oRH:SetPoint("TOPRIGHT", s1, "TOPRIGHT", -16, -10)
    W.Tip(self.oRH, "Import from Raid-Helper", "Plans the raid from a Raid-Helper event (Discord bot): instance, date and time, and everyone who signed up with role, class and spec. Data owner only.")
    for _, e in ipairs({ self.oDay, self.oTime }) do
        e:HookScript("OnTextChanged", function() UI:UpdateRaidPreview() end)
    end
    W.Tip(self.oInst, "Instance", "The instance of the raid you plan. It also picks the loot table for Add / Remove item.")
    W.Tip(self.oDay, "Date", "Day of the raid as dd.mm., e.g. 24.12. Empty = today. A raid can't be planned in the past.")
    W.Tip(self.oTime, "Time", "Start time as hh:mm in YOUR computer's time, e.g. 20:00. Empty = the current time. A raid can't be planned in the past.\n\nEveryone sees the raid in their own time: planned for 20:00 in the UK, players in Slovakia see 21:00. The server time is shown below for comparison.")
    W.Tip(self.oSR, "SR per player", "How many items each player can soft-reserve in this raid, 1 to 20. Empty = the value of 'SR per raid' in the point rules (default 2).")
    for _, qb in pairs(self.oQuick) do W.Tip(qb, "Quick date", "Puts this day into Date (and 20:00 into Time if it is empty).") end
    W.Tip(self.oCreate, "Create raid", "Creates the raid for the whole guild. Players can then sign up (Signups tab) and set their SRs (My SR tab).")

    -- Naplánované raidy
    local s2 = Section(b, "PLANNED RAIDS", 556, -96, 0, 250)
    s2:SetPoint("RIGHT", p, "RIGHT", -20, 0)
    self.oRaids = W.CreateList(s2, { { w = 230 }, { w = 80 } }, 12, 30)
    self.oRaids.sf:SetPoint("TOPLEFT", s2, "TOPLEFT", 6, -36)
    self.oRaids.sf:SetPoint("BOTTOMRIGHT", s2, "BOTTOMRIGHT", -6, 8)

    -- Pravidlá bodov
    local s3 = Section(b, "POINT RULES", 20, -360, 520, 270)
    self.oFields = {}
    for i, f in ipairs(CONFIG_FIELDS) do
        local col = (i - 1) % 2
        local rowN = math.floor((i - 1) / 2)
        local lab = W.Label(s3, f[2], "GameFontHighlightSmall", C.text)
        lab:SetPoint("TOPLEFT", s3, "TOPLEFT", 16 + col * 250, -44 - rowN * 30)
        lab:SetWidth(170)
        local e
        if TOGGLE[f[1]] then
            -- prepínač s rovnakými funkciami ako políčko (GetText / SetText / HasFocus)
            e = W.Btn(s3, "", 56, nil, nil, 22)
            e.value = 0
            local setLabel = e.SetText
            function e:SetText(v)
                self.value = tonumber(v) == 1 and 1 or 0
                setLabel(self, self.value == 1 and (H.green .. "On|r") or (H.red .. "Off|r"))
            end
            function e:GetText() return tostring(self.value) end
            function e:HasFocus() return self.dirty end
            e:SetScript("OnClick", function(self) self.dirty = true self:SetText(1 - self.value) end)
            e:SetText(0)
        else
            e = W.EditBox(s3, 56)
        end
        e:SetPoint("LEFT", lab, "RIGHT", 6, 0)
        self.oFields[f[1]] = e
        W.Tip(e, f[2], f[3])
        W.Tip(lab, f[2], f[3])
    end
    self.oSave = W.Btn(s3, "Save rules", 120, function() UI:SaveConfig() end, "primary", 28)
    self.oSave:SetPoint("BOTTOMRIGHT", s3, "BOTTOMRIGHT", -16, 12)
    W.Tip(self.oSave, "Save rules", "Saves the point rules for the whole guild. They apply to raids closed from now on.")

    -- Pridať item + dáta
    local s4 = Section(b, "LOOT TABLE - ADD / REMOVE ITEM", 556, -360, 0, 120)
    s4:SetPoint("RIGHT", p, "RIGHT", -20, 0)
    self.oItem = W.EditBox(s4, 170, "ItemID or shift-click item")
    self.oItem:SetPoint("TOPLEFT", s4, "TOPLEFT", 16, -40)
    UI.itemEdit = self.oItem
    self.oBoss = W.EditBox(s4, 120, "Boss (optional)")
    self.oBoss:SetPoint("LEFT", self.oItem, "RIGHT", 8, 0)
    self.oAddItem = W.Btn(s4, "Add", 70, function()
        local id = UI:ItemFromText(UI.oItem:GetText(), UI.newInst)
        if not id then ns:Print("Enter an ItemID or paste an item link.", "important") return end
        if ns:DoOp({ op = "additem", inst = UI.newInst, item = id, boss = strtrim(UI.oBoss:GetText() or "") }) then
            ns:Print("Added: " .. ns.ItemColored(id) .. " -> " .. ns.Loot:InstanceName(UI.newInst))
            UI.oItem:SetText("")
        end
    end, nil, 26)
    self.oAddItem:SetWidth(56)
    self.oAddItem:SetPoint("LEFT", self.oBoss, "RIGHT", 8, 0)
    self.oDelItem = W.Btn(s4, "Remove", 70, function()
        local inst = UI.newInst
        local id = UI:ItemFromText(UI.oItem:GetText(), inst)
        if not id then ns:Print("Enter an ItemID or paste an item link.", "important") return end
        if not ns.Loot:IsInInstance(inst, id) then
            ns:Print(ns.ItemColored(id) .. " is not in the " .. ns.Loot:InstanceName(inst) .. " loot table.", "important")
            return
        end
        W.Confirm(string.format("Remove %s from the %s loot table for the whole guild?\n\nUse it when the item no longer drops. Points stay. If it drops again, it comes back automatically.",
            ns.ItemColored(id), ns.Loot:InstanceName(inst)), function()
            if ns:DoOp({ op = "delitem", inst = inst, item = id }) then
                ns:Print("Removed: " .. ns.ItemColored(id) .. " <- " .. ns.Loot:InstanceName(inst))
                UI.oItem:SetText("")
            end
        end)
    end, "danger", 26)
    self.oDelItem:SetPoint("LEFT", self.oAddItem, "RIGHT", 6, 0)
    W.Tip(self.oItem, "Item", "An ItemID, a part of the item name, or shift-click an item to paste its link.")
    W.Tip(self.oBoss, "Boss (optional)", "Which boss drops the item - only used to group the items in the lists.")
    W.Tip(self.oAddItem, "Add item", "Adds the item to the loot table of the instance picked under Plan a raid, for the whole guild. Items from boss loot windows are added automatically.")
    W.Tip(self.oDelItem, "Remove item", "Removes the item from that loot table for the whole guild (e.g. Forever changed the loot). Points stay. If it drops again, it is added back automatically.")
    self.oItemHint = W.Label(s4, "", "GameFontHighlightSmall", C.muted)
    self.oItemHint:SetPoint("TOPLEFT", self.oItem, "BOTTOMLEFT", 0, -10)
    self.oItemHint:SetPoint("RIGHT", s4, "RIGHT", -16, 0)
    self.oItemHint:SetJustifyH("LEFT")

    local s5 = Section(b, "DATA", 556, -494, 0, 76)
    s5:SetPoint("RIGHT", p, "RIGHT", -20, 0)
    -- tlačidlá sa prispôsobia šírke rámčeka (inak by pri menšom okne pretekali)
    local dataBtns = {}
    local function add(text, w, fn)
        local bt = W.Btn(s5, text, w, fn, nil, 26)
        table.insert(dataBtns, { b = bt, w = w })
        return bt
    end
    local function layoutData()
        local total, gap = 0, 6
        for _, e in ipairs(dataBtns) do total = total + e.w end
        local avail = (s5:GetWidth() or 0) - 32 - gap * (#dataBtns - 1)
        local k = (avail > 0 and total > avail) and (avail / total) or 1
        local x = 16
        for _, e in ipairs(dataBtns) do
            local w = math.floor(e.w * k)
            e.b:SetWidth(w)
            local fs = e.b:GetFontString()
            if fs then fs:SetWidth(w - 6) fs:SetWordWrap(false) end
            e.b:ClearAllPoints()
            e.b:SetPoint("TOPLEFT", s5, "TOPLEFT", x, -34)
            x = x + w + gap
        end
    end
    s5:SetScript("OnSizeChanged", layoutData)
    self.oLayoutData = layoutData
    -- data owner: Send data; ostatní officeri: Request data (čerstvé dáta od data ownera)
    local function isSender() return ns:CanForceSync() or not ns:Leader() end
    self.oSend = add("Send data", 82, function()
        if isSender() then ns.Comm:BroadcastFull(true) else ns.Comm:RequestFresh() end
    end)
    self.oSendRole = isSender
    W.Tip(self.oSend, "Send data / Request data",
        "REQUEST DATA (officers): asks the data owner for fresh data. The data owner collects SRs and signups from everyone online (like Sync SRs), waits a moment and sends you the result. Only when both of you are online, at most every 3 minutes for the whole guild, and not during combat or a roll.\n\nSEND DATA (data owner): Sends YOUR data to everyone online and REPLACES theirs completely: raids (also closed), SRs, signups, attendance, awards, everyone's points, loot table changes and point rules (officer rank only from the GM). Your data also counts as the newest, so an officer with older data cannot overwrite it later.\n\nNot changed: personal settings, PUG sessions and PUG history, backups, the log (only added to). Unconfirmed SRs of players are re-sent, so they are not lost.\n\nNot needed normally - sync runs by itself. Use it after restoring a backup (/gsr restore) or to fix wrong data for everyone at once. Only the data owner can do it (the GM when no data owner is set).")
    self.oLeader = add("Data owner: none", 150, function(btn) UI:LeaderMenu(btn) end)
    self.oLeader:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_TOP")
        GameTooltip:SetText("Data owner: " .. (ns:Leader() or "none"))
        GameTooltip:AddLine(ns.L("Set by the GM. The data owner is the one officer who owns the guild's data: plans raids, closes them (points) and sends the data to everyone. Players send their SRs and signups to the data owner (Sync SRs in the Raid tab before the raid). Each raid can still be run by another officer (Raid lead in the Raid tab), but the data owner closes it. Without a data owner, all officers can change data.\n\nTo change the data owner, the current and the new one must both be online: the data is handed over first, and only when the new one has all of it does the role change."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.oLeader:SetScript("OnLeave", function() GameTooltip:Hide() end)
    W.Tip(add("Versions", 66, function() ns.Comm:PrintVersions() end), "Versions",
        "Shows in the Log which GuildSR version the online guild members use.")
    W.Tip(add("Export", 56, function() UI:ShowExport() end), "Export",
        "All data as JSON text to copy (for a spreadsheet or a future Discord bot).")
    W.Tip(add("Backups", 66, function(btn) UI:BackupMenu(btn) end), "Backups",
        "Only the data owner makes and restores backups: one every day by itself, before a guild reset, before a restore, or by hand (the last 5 are kept, plus the one before the last reset). Restore one, then use Send data to share it.\n\nOfficers and the GM can request a copy of the data owner's data when both are online. The copy is the data at that moment; it can be restored only by whoever is the data owner.")
    W.Tip(add("Reset", 56, function(btn) UI:ResetMenu(btn) end), "Reset guild data",
        "Deletes the data of the whole guild: all raids, SRs, signups, attendance, loot history, everyone's points and the log. Settings (rules, loot tables, officer rank) and the data owner stay.\n\nOnly the data owner can do it, with the reset password the GM sets here, by typing DELETE and confirming. The data owner's addon saves a backup first, which the data owner can restore in Backups and send with Send data. Players who are offline now are reset when they log in.")
    self.oRev = W.Label(b, "", "GameFontHighlightSmall", C.muted)
    self.oRev:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 20, 12)

    UI:RegisterLinkTarget(self.oItem)
end

function UI:UpdateRaidPreview()
    if not self.oPreview then return end
    local day, tm = strtrim(self.oDay:GetText() or ""), strtrim(self.oTime:GetText() or "")
    local when, ok
    when = self:RaidDateFromInput(day, tm)
    ok = when ~= nil
    if ok and when < math.floor(ns.Now() / 60) * 60 then
        self.oPreview:SetText(H.red .. "This date and time is in the past|r")
    elseif ok then
        -- čas sa zadáva aj ukazuje v čase tohto počítača; každý hráč ho vidí vo svojom čase
        local srv = ns.ServerTimeText(when)
        self.oPreview:SetText(string.format("%s%s|r  ·  %s%s", H.white, ns.Loot:InstanceName(self.newInst), date("%a %d.%m. %H:%M", when),
            srv and (H.muted .. "  ·  server " .. srv .. "|r") or ""))
    else
        self.oPreview:SetText(H.red .. "Invalid date or time (use 24.12. and 20:00)|r")
    end
    self.oCreate:SetEnabled(ok)
end

function UI:RefreshOfficer()
    if not self.oBox then return end
    local officer = ns:IsOfficer()
    local st = ns:S()
    self.oBox:SetShown(officer)
    self.oNotice:SetShown(not officer)
    if not officer then
        self.oh.sub:SetText("")
        self.oNotice:SetText("Officers only (guild rank <= " .. st.config.officerMaxRank .. ").")
        return
    end
    self.oh.sub:SetText("Plan raids, set point rules and manage data")
    if self.oRH then self.oRH:SetShown(ns:IsSource()) end
    self.oInst:SetText(ns.Loot:InstanceName(self.newInst))
    self.oPlus:SetText(UI:PlusOneText(self.newPlusOne))
    if not self.oSR:HasFocus() and strtrim(self.oSR:GetText() or "") == "" then self.oSR:SetText(tostring(st.config.srPerRaid)) end
    for i, qb in pairs(self.oQuick) do
        local t = ns.Now() + i * 86400
        qb:SetText(i == 0 and "Today" or date("%a %d.", t))
        W.SetActive(qb, strtrim(self.oDay:GetText() or "") == date("%d.%m.", t))
    end
    self:UpdateRaidPreview()

    -- zoznam naplánovaných raidov
    local data = {}
    for _, r in ipairs(self:RaidsByDate()) do
        if r.status ~= "closed" then
            local id = r.id
            local nSR = 0
            for _, items in pairs(r.sr) do if #items > 0 then nSR = nSR + 1 end end
            table.insert(data, {
                cols = { string.format("%s%s|r  %s", id == self.selectedRaid and H.white or H.text, ns.Loot:InstanceName(r.instance),
                    H.muted .. date("%a %d.%m. %H:%M", ns.RaidDate(r)) .. "|r"),
                    (r.status == "open" and H.green .. "open" or H.yellow .. "locked") .. "|r " .. H.muted .. r.srCount .. " SR|r"
                    .. ((r.plusOne or tonumber(ns:S().config.plusOneMS) or 0) == 1 and (" " .. H.yellow .. "+1|r") or "") },
                onClick = function(row) UI:PlannedRaidMenu(row, r) end,
                tip = string.format("%d SR per player - %d player%s reserved so far.\nClick or Edit to change it.", r.srCount, nSR, nSR == 1 and "" or "s"),
                btn = { text = "Delete", w = 60, style = "danger", enabled = ns:CanManage(r),
                    tip = "Deletes this raid for the whole guild, with its SRs and signups.", fn = function()
                    W.Confirm("Really delete raid " .. ns:RaidLabel(r) .. "?\nSRs and attendance will be lost (points stay).", function()
                        ns:DoOp({ op = "delete", id = id })
                        if UI.selectedRaid == id then UI.selectedRaid = nil GuildSRDB.ui.selectedRaid = nil end
                    end)
                end },
                btn2 = { text = "Edit", w = 54, tip = "Change SR per player or the +1 main spec rule for this raid, or open it in My SR.",
                    fn = function(btn) UI:PlannedRaidMenu(btn, r) end },
            })
        end
    end
    if #data == 0 then table.insert(data, { wide = true, cols = { H.muted .. "No upcoming raids. Plan one on the left.|r" } }) end
    self.oRaids:SetData(data)

    for key, e in pairs(self.oFields) do
        if not e:HasFocus() then e:SetText(tostring(st.config[key] or 0)) end
    end
    local rankBox = self.oFields.officerMaxRank
    if ns:IsGM() then rankBox:Enable() rankBox:SetAlpha(1) else rankBox:Disable() rankBox:SetAlpha(0.5) end
    self.oItemHint:SetText("Instance: " .. ns.Loot:InstanceName(self.newInst) .. " (pick it under Plan a raid). Items from boss loot are added automatically.")
    if self.oSend then self.oSend:SetText(self.oSendRole() and "Send data" or "Request data") end
    if self.oLayoutData then self.oLayoutData() end
    if self.oLeader then
        -- iba krstné meno, aby sa text zmestil do tlačidla (celé meno v tooltipe)
        local l = ns:Leader()
        self.oLeader:SetText("Data owner: " .. (l and l:match("^(%S+)") or "none"))
        self.oLeader:SetEnabled(ns:IsGM())
    end
    self.oRev:SetText(string.format("Data rev %d  ·  last change by %s  ·  GuildSR %s", st.orev or 0, st.updatedBy or "-", ns.VERSION))
end

function UI:SaveConfig()
    local st = ns:S()
    local changed = 0
    for key, e in pairs(self.oFields) do
        local v = tonumber(e:GetText())
        e.dirty = nil
        if v and v ~= (st.config[key] or 0) then
            if ns:DoOp({ op = "config", key = key, value = v }) then changed = changed + 1 end
        end
    end
    ns:Print(changed > 0 and ("Saved changes: " .. changed) or "No changes.", "important")
end

-- Zálohy: robí a obnovuje ich iba data owner. Officer / GM si môže vyžiadať kópiu dát od data ownera.
function UI:BackupMenu(anchor)
    local list = ns:Backups()
    local owner = ns:Leader()
    local canKeep = ns:CanKeepBackups()
    local entries = {}
    if canKeep then
        table.insert(entries, { text = "Make a backup now", fn = function()
            ns:Backup("made by hand")
            ns:Print("Backup saved (Officer -> Backups).", "important")
        end })
    elseif owner then
        table.insert(entries, { text = "Request a copy of the data from " .. owner, fn = function() ns.Comm:RequestBackup() end })
    end
    for i, b in ipairs(list) do
        table.insert(entries, { text = string.format("%s  rev %d  %s%s|r", date("%d.%m. %H:%M", b.t), b.rev or 0, H.muted, b.reason or ""),
            fn = function()
                if not ns:CanKeepBackups() then
                    ns:Print("Only the data owner (" .. tostring(ns:Leader()) .. ") can restore backups. This copy stays here in case you become the data owner.", "important")
                    return
                end
                W.Confirm(string.format("Restore the backup from %s?\nYour current data is backed up first. Then use Send data to share it with the guild.", date("%d.%m. %H:%M", b.t)), function()
                    local ok, err = ns:RestoreBackup(i)
                    ns:Print(ok and "Backup restored on your side. Use Officer -> Send data to share it with the guild." or err, "important")
                end)
            end })
    end
    if #list == 0 then
        table.insert(entries, { text = H.muted .. (canKeep and "No backups yet - one is made every day and before a reset or a restore.|r"
            or "No copies yet - request one from the data owner (both of you must be online).|r") })
    end
    self:ShowMenu(anchor, entries)
end

-- Reset guildy: heslo nastavuje GM, reset robí data owner (heslo + DELETE + potvrdenie)
function UI:ResetMenu(anchor)
    local st = ns:S()
    local pw = type(st.resetPw) == "table" and st.resetPw.h and st.resetPw or nil
    local entries = { { text = H.muted .. "Reset password: " .. (pw and "set" or "not set") .. "|r" } }
    if ns:IsGM() then
        table.insert(entries, { text = pw and "Change reset password..." or "Set reset password...", fn = function()
            W.Ask("New reset password (the data owner needs it to reset the guild data):", "", function(p1)
                p1 = strtrim(p1 or "")
                if p1 == "" then ns:Print("No password entered.", "important") return end
                W.Ask("Enter the same password again:", "", function(p2)
                    if strtrim(p2 or "") ~= p1 then ns:Print("The passwords do not match - nothing changed.", "important") return end
                    local salt = tostring(math.random(100000, 999999))
                    if ns:DoOp({ op = "resetpw", h = ns.PwHash(salt, p1), s = salt }) then
                        ns:Print("Reset password set. Tell it to the data owner.", "important")
                    end
                end, true)
            end, true)
        end })
        if pw then
            table.insert(entries, { text = "Remove reset password", fn = function()
                W.Confirm("Remove the reset password? Then nobody can reset the guild data until a new one is set.", function()
                    ns:DoOp({ op = "resetpw" })
                end)
            end })
        end
    end
    local leader = ns:Leader()
    if leader and ns.SameName(leader, ns.PlayerName()) then
        table.insert(entries, { text = pw and (H.red .. "Reset guild data...|r") or (H.muted .. "Reset guild data (the GM has to set a password first)|r"),
            fn = pw and function() UI:ResetGuild() end or nil })
    elseif not ns:IsGM() then
        table.insert(entries, { text = H.muted .. "Only the data owner can reset the guild data.|r" })
    end
    self:ShowMenu(anchor, entries)
end

function UI:ResetGuild()
    W.Ask("Reset guild data - enter the reset password:", "", function(p)
        local st = ns:S()
        local pw = type(st.resetPw) == "table" and st.resetPw or nil
        if not pw or not pw.h or ns.PwHash(pw.s, strtrim(p or "")) ~= pw.h then
            ns:Print("Wrong reset password - nothing was deleted.", "important") return
        end
        W.Ask("Type DELETE to delete all raids, points, SRs, signups and loot history:", "", function(txt)
            if strtrim(txt or "") ~= "DELETE" then ns:Print("Not confirmed - nothing was deleted.", "important") return end
            W.Confirm("Reset the guild data for EVERYONE now?\nA backup is saved first (Officer -> Backups). Settings, loot tables and the data owner stay.", function()
                ns:DoOp({ op = "reset" })
            end)
        end)
    end, true)
end

-- Výber raid leadera (iba GM): officeri z guildy
function UI:LeaderMenu(anchor)
    if not ns:IsGM() then ns:Print("Only the GM can set the data owner.", "important") return end
    local names = {}
    for n in pairs(ns.roster) do if ns:IsOfficer(n) then table.insert(names, n) end end
    table.sort(names)
    local entries = {}
    local cur = ns:Leader()
    for _, n in ipairs(names) do
        local online = ns.roster[n] and ns.roster[n].online
        table.insert(entries, { text = ns:ClassColorName(n) .. (online and "" or (W.HEX.muted .. "  (offline)|r")), checked = cur and ns.SameName(cur, n),
            fn = function() ns.Comm:StartHandover(n) end })
    end
    table.insert(entries, { text = W.HEX.muted .. "No data owner (all officers can change data)|r", checked = cur == nil,
        fn = function()
            if not cur then return end
            W.Confirm("Remove the data owner?\nUse this only when " .. cur .. " can't come back (e.g. left the guild): data they have and others don't is lost. To give the role to another officer, pick them instead - the data is handed over while both are online.", function()
                ns:DoOp({ op = "leader", name = "" })
            end)
        end })
    self:ShowMenu(anchor, entries)
end

-- +1 MS: text tlačidla a menu (v = nil pravidlo guildy, 1 zapnuté, 0 vypnuté)
function UI:PlusOneText(v)
    local guild = (tonumber(ns:S().config.plusOneMS) or 0) == 1
    if v == 1 then return "+1 MS: " .. H.green .. "on|r" end
    if v == 0 then return "+1 MS: " .. H.red .. "off|r" end
    return "+1 MS: guild rule " .. H.muted .. "(" .. (guild and "on" or "off") .. ")|r"
end

-- klik na naplánovaný raid: počet SR, +1 MS
function UI:PlannedRaidMenu(anchor, r)
    local id = r.id
    if not ns:CanManage(r) then
        self:ShowMenu(anchor, {
            { text = H.muted .. "Only the data owner (or the officer who took over this raid) can change it.|r" },
            { text = "Open in My SR", fn = function() UI:SelectRaid(id) UI.page = "sr" UI:Refresh() end },
        })
        return
    end
    local guild = (tonumber(ns:S().config.plusOneMS) or 0) == 1
    local function plus(v) ns:DoOp({ op = "plusone", id = id, value = v }) end
    self:ShowMenu(anchor, {
        { text = H.muted .. ns.Loot:InstanceName(r.instance) .. " " .. date("%a %d.%m. %H:%M", ns.RaidDate(r)) .. "|r" },
        { text = "SR per player: " .. H.white .. r.srCount .. "|r  (change...)", fn = function()
            W.Ask("SR per player for this raid (1-20):", tostring(r.srCount), function(txt)
                local n = tonumber(strtrim(txt or ""))
                if not n or n < 1 or n > 20 or n % 1 ~= 0 then ns:Print("SR per player must be a number from 1 to 20.", "important") return end
                if n == r.srCount then return end
                if ns:DoOp({ op = "srcount", id = id, count = n }) then
                    local over = {}
                    for name, items in pairs(r.sr or {}) do if #items > n then over[#over + 1] = name .. " (" .. #items .. ")" end end
                    table.sort(over)
                    ns:Print(string.format("%s: %d SR per player.%s", ns:RaidLabel(r), n,
                        #over > 0 and (" These players have more and keep them until they change their SR (you can edit it for them): " .. table.concat(over, ", ")) or ""), "important")
                end
            end)
        end },
        { text = H.muted .. "+1 main spec rule|r" },
        { text = "Guild rule (" .. (guild and "on" or "off") .. ")", checked = r.plusOne == nil, fn = function() plus(nil) end },
        { text = "On for this raid", checked = r.plusOne == 1, fn = function() plus(1) end },
        { text = "Off for this raid", checked = r.plusOne == 0, fn = function() plus(0) end },
        { text = "Move to another day...", fn = function() C_Timer.After(0, function() UI:RescheduleMenu(anchor, r) end) end },
        { text = "Open in My SR", fn = function() UI:SelectRaid(id) UI.page = "sr" UI:Refresh() end },
    })
end

-- Presun raidu na iný deň (prihlášky a SR zostanú)
function UI:RescheduleRaid(r, when, confirmed)
    if not r or not when then return end
    if when < ns.Now() - 60 then ns:Print("The raid can't be moved into the past.", "important") return end
    if not confirmed then
        -- iný otvorený raid tej istej inštancie do 12 h: body by ich brali ako paralelné skupiny
        for _, o in pairs(ns:S().raids) do
            if o ~= r and o.status ~= "closed" and o.instance == r.instance and math.abs(ns.RaidDate(o) - when) < 12 * 3600 then
                W.Confirm(string.format("There is already a %s raid on %s. Two raids of the same instance within 12 hours count as parallel groups (a player in one is excused in the other). Move anyway?",
                    ns.Loot:InstanceName(o.instance), date("%a %d.%m. %H:%M", ns.RaidDate(o))), function() UI:RescheduleRaid(r, when, true) end)
                return
            end
        end
        if next(r.attendance or {}) then
            W.Confirm("This raid already has attendance (players marked Present, Late...). It stays and counts when the raid is closed, and SRs stay locked. Move anyway?",
                function() UI:RescheduleRaid(r, when, true) end)
            return
        end
    end
    if ns:DoOp({ op = "reschedule", id = r.id, date = when }) then
        -- staršie verzie (do 0.7.2) presun nepoznajú: pošle sa im celý raid, ktorý už poznajú
        if ns:IsSource() and ns:S().raids[r.id] then
            ns:DoOp({ op = "raidsync", id = r.id, raid = ns.DeepCopy(ns:S().raids[r.id]) })
        end
        ns:Print("If you made an in-game calendar event for this raid, move it in the calendar too.")
        local txt = string.format("[GuildSR] %s moved to %s. Signups and SRs stay - change yours if you can't come.",
            ns.Loot:InstanceName(r.instance), date("%A %d.%m. %H:%M", when))
        W.Confirm("Raid moved. Announce the new date in guild chat?\n\n" .. txt, function()
            if IsInGuild() then pcall(SendChatMessage, txt, "GUILD") end
        end)
        self:Refresh()
    end
end

function UI:RescheduleMenu(anchor, r)
    if not r then return end
    if not ns:CanManage(r) then ns:Print("Only the data owner (or the officer who took over this raid) can move it.", "important") return end
    local base = ns.RaidDate(r)
    local function plusDays(n)
        -- rovnaký čas o n dní (aj cez zmenu letného času); už prebehnutý raid: o n dní od dneška
        local t = date("*t", base)
        local at = time({ year = t.year, month = t.month, day = t.day + n, hour = t.hour, min = t.min, sec = 0 })
        if at < ns.Now() then
            local nt = date("*t", ns.Now())
            at = time({ year = nt.year, month = nt.month, day = nt.day + n, hour = t.hour, min = t.min, sec = 0 })
        end
        return at
    end
    local function item(label, n)
        local at = plusDays(n)
        return { text = label .. H.muted .. "  (" .. date("%a %d.%m. %H:%M", at) .. ")|r", fn = function() UI:RescheduleRaid(r, at) end }
    end
    self:ShowMenu(anchor, {
        { text = H.muted .. "Move " .. ns.Loot:InstanceName(r.instance) .. " " .. date("%a %d.%m. %H:%M", base) .. " to|r" },
        item("Next day, same time", 1),
        item("In 2 days, same time", 2),
        item("In a week, same time", 7),
        { text = "Other date and time...", fn = function()
            W.Ask("New date and time (dd.mm. hh:mm), e.g. " .. date("%d.%m. %H:%M", plusDays(1)) .. ":", date("%d.%m. %H:%M", plusDays(1)), function(txt)
                local d, t = strtrim(txt or ""):match("^(%d%d?%.%d%d?%.?)%s+(%d%d?:%d%d)$")
                local when = d and UI:ParseRaidDate(d, t)
                if not when then ns:Print("Write the date and time as dd.mm. hh:mm, e.g. 28.12. 20:00.", "important") return end
                UI:RescheduleRaid(r, when)
            end)
        end },
        { text = H.muted .. "Signups and SRs stay. Locked SRs open again (if the raid hasn't started) and lock at the new time.|r" },
    })
end

function UI:PlusOneMenu(anchor, cur, fn, title)
    local guild = (tonumber(ns:S().config.plusOneMS) or 0) == 1
    self:ShowMenu(anchor, {
        { text = H.muted .. "+1 main spec rule" .. (title and (" - " .. title) or "") .. "|r" },
        { text = "Guild rule (" .. (guild and "on" or "off") .. ")", checked = cur == nil, fn = function() fn(nil) end },
        { text = "On for this raid", checked = cur == 1, fn = function() fn(1) end },
        { text = "Off for this raid", checked = cur == 0, fn = function() fn(0) end },
    })
end
