-- GuildSR - záložka Signups: prihlasovanie na raidy s rolou a spekom, poradie prihlásenia
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX
local S = ns.Signups

local LIST_W = 250
local COL_W = 186
local ROW_H = 22
local ROLE_COLOR = { TANK = "|cff60a5fa", HEAL = "|cff4ade80", MDPS = "|cfff87171", RDPS = "|cfffacc15" }

local function RoleIcon(tex, role)
    tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
    if role == "TANK" then tex:SetTexCoord(0, 19 / 64, 22 / 64, 41 / 64)
    elseif role == "HEAL" then tex:SetTexCoord(20 / 64, 39 / 64, 1 / 64, 20 / 64)
    else tex:SetTexCoord(20 / 64, 39 / 64, 22 / 64, 41 / 64) end
end

function UI:BuildSignupsPage(p)
    self.suh = self:PageHeader(p, false)
    self.suh.crumb:SetText("Signups")
    self.suh.title:SetText("Raid signups")
    self.suh.sub:SetText("Sign up with your role and spec - the number shows who signed up first")

    -- vľavo: nadchádzajúce raidy
    self.suList = W.CreateList(p, { { w = LIST_W - 24 } }, 12, 44)
    self.suList.sf:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -96)
    self.suList.sf:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16, 94)
    self.suNames = W.Btn(p, "Discord names", LIST_W, function() UI:ToggleDiscordNames() end, nil, 28)
    self.suNames:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16, 56)
    W.Tip(self.suNames, "Discord names", "Pair Discord names from Raid-Helper with characters in the guild. GuildSR remembers it for every next import.")
    self.suImport = W.Btn(p, "Import from Raid-Helper", LIST_W, function() UI:ShowRaidHelperImport() end, nil, 28)
    self.suImport:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16, 22)
    W.Tip(self.suImport, "Import from Raid-Helper",
        "Imports the signups of a Raid-Helper event (Discord bot). Finds the raid with the same instance and time, or plans it. Players keep their Raid-Helper order; Tentative, Bench, Late and Absence are converted. Data owner only.")
    self.suList.sf:SetWidth(LIST_W)
    local line = W.Line(p, true)
    line:SetPoint("TOPLEFT", p, "TOPLEFT", LIST_W + 26, -96)
    line:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", LIST_W + 26, 22)

    local d = CreateFrame("Frame", nil, p)
    d:SetPoint("TOPLEFT", p, "TOPLEFT", LIST_W + 44, -96)
    d:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -20, 22)
    self.suD = d
    d.empty = W.Label(d, "", "GameFontHighlight", C.muted)
    d.empty:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -4)

    d.title = W.Label(d, "", "GameFontNormalLarge")
    d.title:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
    d.me = W.Pill(d, 120, 22)
    d.me:SetPoint("TOPRIGHT", d, "TOPRIGHT", 0, 0)
    d.title:SetPoint("RIGHT", d.me, "LEFT", -8, 0) -- dlhý názov + čas nesmie zájsť pod "you: ..."
    d.title:SetJustifyH("LEFT")
    d.title:SetWordWrap(false)
    d.sub = W.Label(d, "", "GameFontHighlightSmall", C.muted)
    d.sub:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -6)

    -- moje prihlásenie: spek + tlačidlá
    d.spec = W.Btn(d, "", 190, function(btn) UI:SignupSpecMenu(btn) end, nil, 30)
    d.spec:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -50)
    d.specIcon = d.spec:CreateTexture(nil, "OVERLAY")
    d.specIcon:SetSize(20, 20)
    d.specIcon:SetPoint("LEFT", d.spec, "LEFT", 6, 0)
    local x = 198
    local function act(text, w, fn, style)
        local b = W.Btn(d, text, w, fn, style, 30)
        b:SetPoint("TOPLEFT", d, "TOPLEFT", x, -50)
        x = x + w + 6
        return b
    end
    d.signBtn = act("Sign up", 96, function() UI:SignupSet("signed") end, "primary")
    d.tentBtn = act("Tentative", 84, function() UI:SignupSet("tentative") end)
    d.benchBtn = act("Bench OK", 84, function() UI:SignupSet("bench") end)
    d.noBtn = act("Can't come", 96, function()
        W.Ask("Can't come - reason (optional):", "", function(txt) UI:SignupSet("absent", strtrim(txt or "")) end)
    end, "danger")

    -- počty podľa rol
    d.stats = {}
    local sx = 0
    for _, key in ipairs({ "TANK", "HEAL", "MDPS", "RDPS", "absent" }) do
        local box = W.Panel(d)
        box:SetSize(132, 50)
        box:SetPoint("TOPLEFT", d, "TOPLEFT", sx, -94)
        if key ~= "absent" then
            box.icon = box:CreateTexture(nil, "OVERLAY")
            box.icon:SetSize(18, 18)
            box.icon:SetPoint("TOPRIGHT", box, "TOPRIGHT", -10, -9)
            RoleIcon(box.icon, key)
        end
        box.val = W.Label(box, "0", "GameFontNormalLarge")
        box.val:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -8)
        box.lbl = W.Label(box, key == "absent" and "Can't come" or S.ROLE_NAME[key], "GameFontHighlightSmall", C.muted)
        box.lbl:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 12, 7)
        d.stats[key] = box
        sx = sx + 140
    end

    -- zoznam prihlásených v stĺpcoch podľa rol
    d.scroll = W.Scroll(d)
    d.scroll:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -156)
    d.scroll:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", 0, 74)
    d.colHeads, d.rows = {}, {}
    for i, role in ipairs(S.ROLES) do
        local h = W.Label(d.scroll.content, "", "GameFontNormal")
        h:SetPoint("TOPLEFT", d.scroll.content, "TOPLEFT", (i - 1) * (COL_W + 10), 0)
        d.colHeads[role] = h
    end
    d.absent = W.Label(d.scroll.content, "", "GameFontHighlightSmall", C.text)
    d.absent:SetJustifyH("LEFT")
    d.absent:SetWidth(4 * COL_W + 30)

    -- officer nástroje
    d.tools = CreateFrame("Frame", nil, d)
    d.tools:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 0, 0)
    d.tools:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", 0, 0)
    d.tools:SetHeight(62)
    -- dva riadky: dole hlavné nástroje, nad nimi kalendár
    local tx = { 0, 0 }
    local function tool(text, w, fn, style, row)
        row = row or 1
        local b = W.Btn(d.tools, text, w, fn, style, 28)
        b:SetPoint("BOTTOMLEFT", d.tools, "BOTTOMLEFT", tx[row], (row - 1) * 34)
        tx[row] = tx[row] + w + 6
        return b
    end
    local invBtn = tool("Invite signups", 116, function(btn)
        local r = UI:SignupRaid()
        if not r then return end
        UI:ShowMenu(btn, {
            { text = H.muted .. "Invite players who are online|r" },
            { text = "Signed up", fn = function() S:InviteSignups(r, "signed") end },
            { text = "Signed up + Tentative", fn = function() S:InviteSignups(r, "tentative") end },
            { text = "Signed up + Tentative + Bench OK", fn = function() S:InviteSignups(r, "all") end },
        })
    end, "primary")
    W.Tip(invBtn, "Invite signups",
        "Invites everyone who signed up for this raid and is online in the guild. Players who are offline or already in your group are skipped (you see who in the log). A party becomes a raid by itself when the first player joins.")
    W.Tip(tool("Copy for Discord", 130, function() UI:SignupDiscord() end), "Copy for Discord",
        "Opens the signup list of this raid as text, ready to copy (Ctrl+C) and paste into Discord.")
    local calBtn = tool("Create calendar event", 160, function()
        local r = UI:SignupRaid()
        if r then W.Confirm("Create an in-game calendar event for " .. ns.Loot:InstanceName(r.instance) .. " " .. date("%d.%m. %H:%M", ns.RaidDate(r)) .. " and invite the whole guild?", function() S:CreateCalendarEvent(r) end) end
    end, nil, 2)
    W.Tip(calBtn, "Create calendar event",
        "Creates a guild sign-up event for this raid in the in-game calendar. The whole guild sees it, and players without GuildSR can sign up there. Their replies come into this list with Sync calendar.")
    W.Tip(tool("Sync calendar", 110, function() local r = UI:SignupRaid() if r then S:SyncCalendar(r) end end, nil, 2), "Sync calendar",
        "Reads the replies from the in-game calendar event of this raid and adds players who signed up there (Signed up / Confirmed = Sign up, Tentative, Standby = Bench OK, Declined = Can't come), and writes GuildSR signups into the event where the game allows it. Nothing is deleted.\n\nFor the next raid it also runs by itself for the data owner: after login, every 15 minutes, when the Signups tab is opened and with Sync SRs. Players who signed up in GuildSR are added to the event automatically (each one is invited only once per raid) and their status is kept in sync.")
    local addBtn = tool("Add player", 96, function()
        W.Ask("Player name:", "", function(txt)
            local n = ns.Short(strtrim(txt or ""))
            if n and n ~= "" then UI.suEditName = n UI:SignupPlayerMenu(d.tools, n) end
        end)
    end)
    W.Tip(addBtn, "Add player", "Sign up a player for them (for example someone who told you in Discord). Type the name, then pick the role or status.")
    W.Tip(tool("Apply to attendance", 150, function() S:ApplyToAttendance(UI:SignupRaid()) end), "Apply to attendance",
        "The same as Apply signups in the Raid tab: players with NO status yet get Excused (Can't come) or Bench (Bench OK) in the raid attendance. Sign up and Tentative stay without status. Players who already have a status are not changed.")
end

function UI:SignupRaid()
    local list = S:Upcoming()
    local r = self.suRaid and ns:GetRaid(self.suRaid)
    if r and r.status ~= "closed" then return r end
    r = S:Next(list)
    self.suRaid = r and r.id
    return r
end

function UI:SignupSet(status, note)
    local r = self:SignupRaid()
    if not r then return end
    local spec = S:MySpec()
    S:Set(r, nil, status, nil, status ~= "absent" and spec or nil, note ~= "" and note or nil)
end

function UI:SignupSpecMenu(anchor)
    local cls = S.MyClass()
    local cur = S:MySpec()
    local entries = {}
    for _, s in ipairs(S.SPECS[cls] or {}) do
        local spec = s[1]
        table.insert(entries, { text = "|T" .. "Interface\\Icons\\" .. s[3] .. ":16|t  " .. spec .. "  " .. H.muted .. S.ROLE_NAME[s[2]] .. "|r",
            checked = cur == spec, fn = function()
                S:SetMySpec(spec)
                local r = UI:SignupRaid()
                local me = ns.PlayerName()
                local su = r and r.signups and r.signups[me]
                if su and su.status ~= "absent" then S:Set(r, me, su.status, s[2], spec) end
                UI:Refresh()
            end })
    end
    if #entries == 0 then
        for _, role in ipairs(S.ROLES) do
            table.insert(entries, { text = S.ROLE_NAME[role], fn = function()
                local r = UI:SignupRaid()
                if r then S:Set(r, nil, "signed", role) end
            end })
        end
    end
    self:ShowMenu(anchor, entries)
end

-- Officer: zmeniť prihlásenie iného hráča
-- klik na hráča v zozname: officer dostane menu hráča, hráč pri sebe menu na zmenu svojho stavu
function UI:SignupRowClick(anchor, name)
    if ns:IsOfficer() then return self:SignupPlayerMenu(anchor, name) end
    if not ns.SameName(name, ns.PlayerName()) then return end
    self:ShowMenu(anchor, {
        { text = H.muted .. "Change my status|r" },
        { text = "Sign up", fn = function() UI:SignupSet("signed", "") end },
        { text = "Tentative", fn = function() UI:SignupSet("tentative", "") end },
        { text = "Bench OK", fn = function() UI:SignupSet("bench", "") end },
        { text = H.red .. "Can't come|r", fn = function()
            W.Ask("Can't come - reason (optional):", "", function(txt) UI:SignupSet("absent", strtrim(txt or "")) end)
        end },
    })
end

function UI:SignupPlayerMenu(anchor, name)
    local r = self:SignupRaid()
    if not r then return end
    local entries = { { text = H.muted .. name .. "|r" } }
    for _, role in ipairs(S.ROLES) do
        table.insert(entries, { text = "Signed up - " .. S.ROLE_NAME[role], fn = function() S:Set(r, name, "signed", role) end })
    end
    table.insert(entries, { text = "Tentative", fn = function() S:Set(r, name, "tentative") end })
    table.insert(entries, { text = "Bench OK", fn = function() S:Set(r, name, "bench") end })
    table.insert(entries, { text = H.red .. "Can't come|r", fn = function() S:Set(r, name, "absent") end })
    table.insert(entries, { text = H.muted .. "Remove signup|r", fn = function() S:Set(r, name, nil) end })
    self:ShowMenu(anchor, entries)
end

function UI:SignupDiscord()
    local r = self:SignupRaid()
    if not r then return end
    self:ShowExport()
    local f = self.exportFrame
    f.eb:SetText(S:DiscordText(r))
    f.eb:SetFocus()
    f.eb:HighlightText()
    ns:Print("Signup list ready: press Ctrl+C and paste it in Discord.", "important")
end

local function Row(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(COL_W, ROW_H)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    b.num = W.Label(b, "", "GameFontHighlightSmall", C.muted)
    b.num:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.num:SetWidth(26)
    b.num:SetJustifyH("RIGHT")
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", b, "LEFT", 32, 0)
    b.name = W.Label(b, "", "GameFontHighlightSmall")
    b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.name:SetPoint("RIGHT", b, "RIGHT", -2, 0)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
        if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetText(self.tip, 1, 1, 1, 1, true) GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

function UI:RefreshSignups()
    if not self.suD then return end
    S:AutoCalendar() -- odpovede z herného kalendára (najviac raz za 2 minúty)
    local d = self.suD
    local officer = ns:IsOfficer()
    local upcoming = S:Upcoming()
    local raid = self:SignupRaid()

    -- zoznam raidov
    local data = {}
    for _, r in ipairs(upcoming) do
        local n = 0
        for _, su in pairs(r.signups or {}) do if su.status ~= "absent" then n = n + 1 end end
        local mine = r.signups and r.signups[ns.PlayerName()]
        local id = r.id
        table.insert(data, {
            header = r.id == (raid and raid.id),
            cols = { string.format("%s%s|r\n%s%s  ·  %d signed%s|r", H.white, ns.Loot:InstanceName(r.instance), H.muted,
                date("%a %d.%m. %H:%M", ns.RaidDate(r)), n, mine and (mine.status == "absent" and "  ·  you: no" or "  ·  you: yes") or "") },
            onClick = function() UI.suRaid = id UI:Refresh() end, -- klik na riadok vyberie raid
        })
    end
    if #data == 0 then table.insert(data, { wide = true, cols = { H.muted .. "No raids planned yet.|r" } }) end
    self.suList:SetData(data)
    for _, row in ipairs(self.suList.rows) do
        if row.cols[1] then row.cols[1]:SetWordWrap(true) row.cols[1]:SetSpacing(4) row.cols[1]:SetHeight(40) end
    end

    local has = raid ~= nil
    for _, el in ipairs({ d.title, d.me, d.sub, d.spec, d.signBtn, d.tentBtn, d.benchBtn, d.noBtn, d.scroll }) do el:SetShown(has) end
    for _, b in pairs(d.stats) do b:SetShown(has) end
    d.tools:SetShown(has and officer)
    if self.suImport then self.suImport:SetShown(ns:IsSource()) self.suNames:SetShown(ns:IsSource()) end
    d.empty:SetShown(not has)
    if not has then
        d.empty:SetText(officer and "No raid planned. Plan one in the Officer tab - it shows up here for signups." or "No raid planned yet.")
        return
    end

    -- čas je v čase tohto počítača (každý vidí svoj); pre porovnanie aj čas servera
    local srv = ns.ServerTimeText(ns.RaidDate(raid))
    d.title:SetText(ns.Loot:InstanceName(raid.instance) .. "  ·  " .. date("%A %d.%m. %H:%M", ns.RaidDate(raid))
        .. (srv and (H.muted .. "  (your time · server " .. srv .. ")|r") or ""))
    d.sub:SetText(string.format("%d SR per player  ·  %s  ·  whisper an officer: !signup tank / heal / melee / ranged / no", raid.srCount,
        raid.status == "open" and "SR open" or "SR locked"))

    local me = ns.PlayerName()
    local mySU = raid.signups and raid.signups[me]
    if mySU then
        local kind = ({ signed = "green", tentative = "yellow", bench = "blue", absent = "red" })[mySU.status] or "muted"
        W.SetPill(d.me, "You: " .. S.STATUS_NAME[mySU.status] .. (mySU.status ~= "absent" and mySU.role and (" · " .. S.ROLE_NAME[mySU.role]) or ""), kind)
    else
        W.SetPill(d.me, "You: not signed up", "muted")
    end
    local spec = S:MySpec()
    local info = S:SpecInfo(S.MyClass(), spec)
    d.spec:SetText((info and info.name or "Pick spec") .. "  " .. H.muted .. (info and S.ROLE_NAME[info.role] or "") .. "|r")
    if info then d.specIcon:SetTexture(info.icon) d.specIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93) d.specIcon:Show() else d.specIcon:Hide() end
    W.SetActive(d.signBtn, mySU and mySU.status == "signed")
    W.SetActive(d.tentBtn, mySU and mySU.status == "tentative")
    W.SetActive(d.benchBtn, mySU and mySU.status == "bench")
    W.SetActive(d.noBtn, mySU and mySU.status == "absent")

    -- stĺpce
    local list = S:List(raid)
    local byRole, absent, counts = {}, {}, { TANK = 0, HEAL = 0, MDPS = 0, RDPS = 0 }
    for _, e in ipairs(list) do
        if e.su.status == "absent" then
            table.insert(absent, e)
        else
            local role = e.su.role or "MDPS"
            byRole[role] = byRole[role] or {}
            table.insert(byRole[role], e)
            if e.su.status == "signed" then counts[role] = counts[role] + 1 end
        end
    end
    for role, box in pairs(d.stats) do
        if role == "absent" then
            box.val:SetText(#absent)
        else
            local extra = #(byRole[role] or {}) - counts[role]
            box.val:SetText(counts[role] .. (extra > 0 and (H.muted .. " +" .. extra .. "|r") or ""))
        end
    end

    local n, maxRows = 0, 0
    local content = d.scroll.content
    for ci, role in ipairs(S.ROLES) do
        local l = byRole[role] or {}
        d.colHeads[role]:SetText(ROLE_COLOR[role] .. S.ROLE_NAME[role] .. "|r " .. H.muted .. "(" .. #l .. ")|r")
        for ri, e in ipairs(l) do
            n = n + 1
            local row = d.rows[n]
            if not row then row = Row(content) d.rows[n] = row end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", (ci - 1) * (COL_W + 10), -24 - (ri - 1) * ROW_H)
            row.num:SetText("#" .. e.order)
            local sinfo = S:SpecInfo(e.su.class, e.su.spec)
            if sinfo then
                row.icon:SetTexture(sinfo.icon) row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            else
                RoleIcon(row.icon, role)
            end
            local c = W.ClassColor(e.name)
            local tag = e.su.status == "tentative" and (H.yellow .. " (tentative)|r") or (e.su.status == "bench" and (H.blue .. " (bench)|r") or "")
            row.name:SetText(e.name .. tag)
            if e.su.status == "signed" then row.name:SetTextColor(c[1], c[2], c[3]) else row.name:SetTextColor(0.6, 0.6, 0.6) end
            local nSR = raid.sr[e.name] and #raid.sr[e.name] or 0
            row.tip = string.format("%s\n%s%s\nSigned up %s\nSR: %d", e.name, e.su.spec and (e.su.spec .. " ") or "", S.ROLE_NAME[role],
                date("%d.%m. %H:%M", e.su.t or 0), nSR)
            local nm = e.name
            row:SetScript("OnClick", function(btn) UI:SignupRowClick(btn, nm) end)
            row:Show()
        end
        maxRows = math.max(maxRows, #l)
    end
    local y = 24 + maxRows * ROW_H + 16
    d.absent:ClearAllPoints()
    d.absent:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    if #absent > 0 then
        d.absent:SetText(H.red .. "Can't come (" .. #absent .. ")|r")
        -- hráči, ktorí neprídu: klikateľné ako ostatní (zmena vlastného stavu / officer menu), 4 v riadku
        for ai, e in ipairs(absent) do
            n = n + 1
            local row = d.rows[n]
            if not row then row = Row(content) d.rows[n] = row end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", ((ai - 1) % 4) * (COL_W + 10), -(y + 18) - math.floor((ai - 1) / 4) * ROW_H)
            row.num:SetText("")
            W.SetClassIcon(row.icon, e.name)
            row.name:SetText(e.name .. (e.su.note and (H.muted .. " (" .. e.su.note .. ")|r") or ""))
            local c = W.ClassColor(e.name)
            row.name:SetTextColor(c[1] * 0.7, c[2] * 0.7, c[3] * 0.7)
            row.tip = string.format("%s\nCan't come%s\n%s", e.name, e.su.note and (" - " .. e.su.note) or "",
                date("%d.%m. %H:%M", e.su.t or e.su.u or 0))
            local nm = e.name
            row:SetScript("OnClick", function(btn) UI:SignupRowClick(btn, nm) end)
            row:Show()
        end
        y = y + 18 + math.ceil(#absent / 4) * ROW_H
    else
        d.absent:SetText(n == 0 and (H.muted .. "Nobody signed up yet.|r") or "")
    end
    for i = n + 1, #d.rows do d.rows[i]:Hide() end
    d.scroll:SetContentHeight(y + 60)
end

---------------------------------------------------------------------------
-- Import z Raid-Helper: okno na vloženie JSON
---------------------------------------------------------------------------
function UI:ShowRaidHelperImport()
    if not self.rhImport then
        local f = W.Window("GuildSRRaidHelperImport", 580, 380, "IMPORT FROM RAID-HELPER")
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        local help = W.Label(f, "1. Open the event on raid-helper.xyz and click the purple " .. H.white .. "JSON|r button (top right).\n2. On the page that opens press Ctrl+A, then Ctrl+C.\n3. Click in the box below and press Ctrl+V, then Import.", "GameFontHighlightSmall", C.text)
        help:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -36)
        help:SetPoint("RIGHT", f, "RIGHT", -16, 0)
        help:SetJustifyH("LEFT")
        help:SetSpacing(3)
        local box = W.Panel(f)
        box:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -96)
        box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 60)
        local sf = W.Scroll(box)
        sf:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
        sf:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
        local eb = CreateFrame("EditBox", nil, sf.content)
        eb:SetMultiLine(true)
        eb:SetMaxLetters(0)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(520)
        eb:SetAutoFocus(false)
        eb:SetPoint("TOPLEFT")
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        eb:SetScript("OnTextChanged", function(self) sf:SetContentHeight(self:GetHeight()) end)
        box:EnableMouse(true)
        box:SetScript("OnMouseDown", function() eb:SetFocus() end)
        f.eb = eb
        f.status = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 18)
        f.status:SetPoint("RIGHT", f, "RIGHT", -140, 0)
        f.status:SetJustifyH("LEFT")
        f.status:SetHeight(36)
        f.status:SetJustifyV("MIDDLE")
        local run
        local function pickInstance(d)
            f.status:SetText(H.yellow .. "Which instance is \"" .. tostring(d.displayTitle or d.title or "?") .. "\"? Pick it from the menu.|r")
            UI:InstanceMenu(f.go, nil, function(key) run(d, key, true) end)
        end
        function run(d, inst, confirmed)
            if not ns:IsSource() then f.status:SetText(H.red .. "Only the data owner can import signups.|r") return end
            inst = inst or S:RaidHelperInstance(d)
            if not inst then return pickInstance(d) end
            -- nový raid: najprv potvrdiť inštanciu a čas (názov eventu nemusí sedieť)
            if not confirmed and not S:RaidHelperRaid(d, inst) then
                local when = tonumber(d.unixtime) or 0
                local n = 0
                for _, e in ipairs(d.signups or {}) do if type(e) == "table" then n = n + 1 end end
                f.status:SetText(H.yellow .. "No raid at that time yet - confirm the instance in the menu.|r")
                UI:ShowMenu(f.go, {
                    { text = H.muted .. "Plan a new raid from \"" .. tostring(d.displayTitle or d.title or "?") .. "\" (" .. n .. " signups)|r" },
                    { text = "Plan " .. ns.Loot:InstanceName(inst) .. "  " .. date("%a %d.%m. %H:%M", when), fn = function() run(d, inst, true) end },
                    { text = "Another instance...", fn = function() pickInstance(d) end },
                })
                return
            end
            local res, err = S:ImportRaidHelper(d, inst)
            if not res then f.status:SetText(H.red .. tostring(err) .. "|r") return end
            local r = res.raid
            local msg = string.format("Raid-Helper: %s %s%s - %d added, %d updated, %d unchanged",
                ns.Loot:InstanceName(r.instance), date("%a %d.%m. %H:%M", ns.RaidDate(r)), res.created and " (raid planned)" or "",
                res.added, res.changed, res.same)
            if res.skipped > 0 then msg = msg .. string.format(", %d skipped (removed in GuildSR)", res.skipped) end
            if res.kept > 0 then msg = msg .. string.format(", %d kept (the player changed it in GuildSR later)", res.kept) end
            if #res.notGuild > 0 then msg = msg .. ". Not found in the guild: " .. table.concat(res.notGuild, ", ") .. " - pair them in Discord names" end
            ns:Print(msg .. ".", "important")
            if #res.notGuild > 0 then C_Timer.After(0, function() UI:ToggleDiscordNames(true) end) end
            f.eb:SetText("")
            f:Hide()
            UI.suRaid = r.id
            UI.page = "signups"
            UI:Refresh()
        end
        f.go = W.Btn(f, "Import", 110, function()
            local d, err = S:ParseRaidHelper(f.eb:GetText())
            if not d then f.status:SetText(H.red .. err .. "|r") return end
            run(d)
        end, "primary", 30)
        f.go:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 16)
        self.rhImport = f
        f:SetScale(self:Scale())
    end
    self.rhImport.status:SetText("")
    self.rhImport:Show()
    self.rhImport.eb:SetFocus()
end

---------------------------------------------------------------------------
-- Panel Discord names: Discord meno -> postava v guilde (vpravo vedľa hlavného okna)
---------------------------------------------------------------------------
local DN_ROW = 30
function UI:ToggleDiscordNames(show)
    if not self.dnFrame then
        local f = W.Window("GuildSRDiscordNames", 380, 520, "DISCORD NAMES")
        f:Hide()
        local help = W.Label(f, "Raid-Helper uses Discord names. Pair each one with a character in the guild - GuildSR remembers it for the next imports, moves their signup and shares the pairing with the other officers.", "GameFontHighlightSmall", C.muted)
        help:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -34)
        help:SetPoint("RIGHT", f, "RIGHT", -16, 0)
        help:SetJustifyH("LEFT")
        help:SetSpacing(2)
        local sf = W.Scroll(f)
        sf:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -84)
        sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 14)
        f.sf, f.rows = sf, {}
        f.empty = W.Label(sf.content, "No Discord names yet - import a Raid-Helper event first.", "GameFontHighlightSmall", C.muted)
        f.empty:SetPoint("TOPLEFT", 4, -6)
        self.dnFrame = f
        f:SetScale(self:Scale())
    end
    local f = self.dnFrame
    if show == nil then show = not f:IsShown() end
    if not show then f:Hide() return end
    self:DockBeside(f, "TOP")
    f:Show()
    self:RefreshDiscordNames()
end

function UI:RefreshDiscordNames()
    local f = self.dnFrame
    if not f or not f:IsShown() then return end
    if not self.dnReconciled then self.dnReconciled = true S:ReconcileDiscord() end
    local map = S:DiscordNames()
    local list = {}
    for uid, rec in pairs(map) do list[#list + 1] = { uid = uid, rec = rec } end
    table.sort(list, function(a, b)
        if (a.rec.n ~= nil) ~= (b.rec.n ~= nil) then return a.rec.n == nil end -- nespárovaní hore
        return (a.rec.d or ""):lower() < (b.rec.d or ""):lower()
    end)
    for i, e in ipairs(list) do
        local r = f.rows[i]
        if not r then
            r = CreateFrame("Frame", nil, f.sf.content)
            r:SetSize(340, DN_ROW - 4)
            r:SetPoint("TOPLEFT", f.sf.content, "TOPLEFT", 0, -(i - 1) * DN_ROW)
            W.Skin(r, C.panel2, C.border2)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(16, 16)
            r.icon:SetPoint("LEFT", 6, 0)
            r.dname = W.Label(r, "", "GameFontHighlightSmall")
            r.dname:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
            r.dname:SetWidth(130)
            r.dname:SetWordWrap(false)
            r.pick = W.Btn(r, "", 160, nil, nil, 22)
            r.pick:SetPoint("RIGHT", -4, 0)
            f.rows[i] = r
        end
        local rec, uid = e.rec, e.uid
        local cls = rec.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[rec.class]
        if rec.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[rec.class] then
            r.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            r.icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[rec.class]))
            r.icon:Show()
        else
            r.icon:Hide()
        end
        r.dname:SetText(rec.d or uid)
        if cls then r.dname:SetTextColor(cls.r, cls.g, cls.b) else r.dname:SetTextColor(1, 1, 1) end
        if rec.n then
            r.pick:SetText(ns:ClassColorName(rec.n) .. (rec.manual and "" or (H.muted .. "  (auto)|r")))
        else
            r.pick:SetText(H.yellow .. "Pick character|r")
        end
        r.pick:SetScript("OnClick", function(btn) UI:DiscordPickMenu(btn, uid) end)
        r:Show()
    end
    for i = #list + 1, #f.rows do f.rows[i]:Hide() end
    f.empty:SetShown(#list == 0)
    f.sf:SetContentHeight(math.max(10, #list * DN_ROW))
end

function UI:DiscordPickMenu(anchor, uid)
    local rec = S:DiscordNames()[uid]
    if not rec then return end
    local function pair(n)
        S:PairDiscord(uid, n)
        UI:RefreshDiscordNames()
        UI:Refresh()
    end
    local entries = { { text = H.muted .. "Pair " .. (rec.d or "?") .. " with:|r" } }
    entries[#entries + 1] = { text = "Type a name...", fn = function()
        W.Ask("Character name (first name is enough):", "", function(txt)
            txt = strtrim(txt or "")
            if txt == "" then return end
            for full in pairs(ns.roster or {}) do
                if ns.SameName(full, txt) then pair(full) return end
            end
            ns:Print(txt .. " is not in the guild (or the name is ambiguous).", "important")
        end)
    end }
    -- hráči v guilde rovnakého povolania (ak ho poznáme), inak všetci
    local names = {}
    for full, info in pairs(ns.roster or {}) do
        if not rec.class or info.class == rec.class then names[#names + 1] = full end
    end
    table.sort(names)
    for i = 1, math.min(#names, 60) do
        local n = names[i]
        entries[#entries + 1] = { text = ns:ClassColorName(n), fn = function() pair(n) end }
    end
    if rec.n then entries[#entries + 1] = { text = H.red .. "Remove pairing|r", fn = function() pair(nil) end } end
    entries[#entries + 1] = { text = H.muted .. "Forget this Discord name|r", fn = function()
        if S:SyncedName(uid) then S:PairDiscord(uid, nil) end
        S:DiscordNames()[uid] = nil
        UI:RefreshDiscordNames()
    end }
    self:ShowMenu(anchor, entries)
end
