-- GuildSR - záložka Events (v0.8): zoznam eventov, detail, nový event, sezóna, Event hosts
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local E = ns.Events

-- Moduly podľa druhu eventu (tombola, death roll, ...) sa zaregistrujú sem:
-- E.KindUI[kind] = {
--   desc = "krátky popis na tlačidle šablóny",
--   SetupBuild(parent) -> obj s :Load(data) a :Get() (vráti data alebo nil, chyba)   (voliteľné)
--   DetailBuild(parent) -> obj s :Refresh(e)                                           (voliteľné)
--   Stats(e) -> { {label, value}, x3 }                                                (voliteľné)
--   Finish(e)  -> vlastné ukončenie (výsledky)                                        (voliteľné)
-- }
E.KindUI = E.KindUI or {}

local function Section(parent, title)
    local box = W.Panel(parent)
    if title then
        box.cap = W.Caption(box, title)
        box.cap:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -12)
    end
    return box
end

local function Chat(msg, channel)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if send then pcall(send, msg, channel or "GUILD") end
end
E.Chat = Chat

local function When(t)
    t = tonumber(t) or 0
    local s = date("%a %d.%m. %H:%M", t)
    local srv = ns.ServerTimeText and ns.ServerTimeText(t)
    if srv then s = s .. " (server " .. srv .. ")" end
    return s
end
E.When = When

function E.ColoredName(n)
    local c = W.ClassColor(n)
    return string.format("|cff%02x%02x%02x%s|r", c[1] * 255, c[2] * 255, c[3] * 255, n)
end

local function StatusPill(e)
    if e.status == "live" then return "live", "green" end
    if e.status == "planned" then return "planned", "blue" end
    if e.status == "cancelled" then return "cancelled", "red" end
    return "finished", "muted"
end

---------------------------------------------------------------------------
-- Stavba stránky
---------------------------------------------------------------------------
function UI:BuildEventsPage(p)
    self.evView = self.evView or "list"
    local h = self:PageHeader(p, false)
    self.evHeader = h
    h.crumb:SetText("Events")

    self.evNewBtn = W.Btn(p, "New event", 110, function() if UI.evView == "create" and not UI.evEditId then UI.evView = "list" else UI.evView = "create" UI.evEditId = nil UI:EvLoadCreate() end UI:Refresh() end, "primary", 28)
    self.evNewBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", -40, -50)
    W.Tip(self.evNewBtn, "New event", "Plan a guild event from a template. Officers and Event hosts (a list of names kept by officers) can do this.")
    self.evSeasonBtn = W.Btn(p, "Season ladder", 120, function() UI.evView = (UI.evView == "season") and "list" or "season" UI:Refresh() end, nil, 28)
    self.evSeasonBtn:SetPoint("RIGHT", self.evNewBtn, "LEFT", -8, 0)
    W.Tip(self.evSeasonBtn, "Season ladder", "Event points of everyone in this season, and the prize gold hosts still owe. Event points never change SR points.")
    self.evHostsBtn = W.Btn(p, "Event hosts", 110, function() UI.evView = (UI.evView == "hosts") and "list" or "hosts" UI:Refresh() end, nil, 28)
    self.evHostsBtn:SetPoint("RIGHT", self.evSeasonBtn, "LEFT", -8, 0)
    W.Tip(self.evHostsBtn, "Event hosts", "Players who may create and run events without being officers. They can't touch SR points, raids or loot.")

    -------------------------------------------------------------------
    -- zoznam eventov (vľavo)
    -------------------------------------------------------------------
    local list = Section(p)
    list:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -100)
    list:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 20, 30)
    list:SetWidth(330)
    self.evListBox = list
    self.evList = W.CreateList(list, { { w = 200 }, { w = 96, align = "RIGHT" } }, 10, 30)
    self.evList.sf:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -6)
    self.evList.sf:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -6, 6)

    -------------------------------------------------------------------
    -- detail (vpravo)
    -------------------------------------------------------------------
    local d = Section(p)
    d:SetPoint("TOPLEFT", list, "TOPRIGHT", 14, 0)
    d:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -20, 30)
    self.evDetail = d
    d.title = W.Label(d, "", "GameFontNormalLarge", { 0.945, 0.957, 0.973 })
    d.title:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -14)
    d.title:SetPoint("RIGHT", d, "RIGHT", -120, 0)
    d.title:SetWordWrap(false)
    d.pill = W.Pill(d, 70, 20)
    d.pill:SetPoint("TOPRIGHT", d, "TOPRIGHT", -14, -12)
    d.info = W.Label(d, "", "GameFontHighlightSmall", C.muted)
    d.info:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -6)
    d.info:SetPoint("RIGHT", d, "RIGHT", -16, 0)
    d.info:SetJustifyH("LEFT")
    d.stats = {}
    for i = 1, 3 do
        local s = CreateFrame("Frame", nil, d)
        W.Skin(s, C.panel2, false)
        s:SetHeight(48)
        s.l = W.Label(s, "", "GameFontNormalSmall", C.muted)
        s.l:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -7)
        s.v = W.Label(s, "", "GameFontHighlightLarge", { 0.945, 0.957, 0.973 })
        s.v:SetPoint("TOPLEFT", s.l, "BOTTOMLEFT", 0, -4)
        s.v:SetPoint("RIGHT", s, "RIGHT", -8, 0)
        s.v:SetWordWrap(false)
        d.stats[i] = s
    end
    d.stats[1]:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -70)
    for i = 2, 3 do d.stats[i]:SetPoint("TOPLEFT", d.stats[i - 1], "TOPRIGHT", 8, 0) end
    d:SetScript("OnSizeChanged", function(self, w)
        local sw = math.floor(((w or 600) - 32 - 16) / 3)
        for i = 1, 3 do self.stats[i]:SetWidth(sw) end
    end)
    -- plocha pre druh eventu
    d.area = CreateFrame("Frame", nil, d)
    d.area:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -130)
    d.area:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -16, 58)
    -- všeobecná plocha: prihlásení
    d.gen = CreateFrame("Frame", nil, d.area)
    d.gen:SetAllPoints()
    d.gen.cap = W.Caption(d.gen, "SIGNED UP")
    d.gen.cap:SetPoint("TOPLEFT", d.gen, "TOPLEFT", 0, 0)
    d.gen.names = W.Label(d.gen, "", "GameFontHighlight", C.text)
    d.gen.names:SetPoint("TOPLEFT", d.gen.cap, "BOTTOMLEFT", 0, -8)
    d.gen.names:SetPoint("RIGHT", d.gen, "RIGHT", 0, 0)
    d.gen.names:SetJustifyH("LEFT")
    d.gen.names:SetSpacing(3)
    d.gen.note = W.Label(d.gen, "", "GameFontHighlightSmall", C.muted)
    d.gen.note:SetPoint("BOTTOMLEFT", d.gen, "BOTTOMLEFT", 0, 0)
    d.gen.note:SetPoint("RIGHT", d.gen, "RIGHT", 0, 0)
    d.gen.note:SetJustifyH("LEFT")
    d.kinds = {}
    -- spodná lišta
    d.bar = CreateFrame("Frame", nil, d)
    W.Skin(d.bar, C.panel2, false)
    d.bar:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 12, 12)
    d.bar:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -12, 12)
    d.bar:SetHeight(40)
    d.join = W.Btn(d.bar, "Sign up", 100, function() UI:EvToggleJoin() end, "primary", 28)
    d.join:SetPoint("RIGHT", d.bar, "RIGHT", -6, 0)
    d.main = W.Btn(d.bar, "", 110, nil, "success", 28)
    d.main:SetPoint("RIGHT", d.join, "LEFT", -6, 0)
    d.ann = W.Btn(d.bar, "Announce", 90, function() UI:EvAnnounce() end, nil, 28)
    d.ann:SetPoint("RIGHT", d.main, "LEFT", -6, 0)
    W.Tip(d.ann, "Announce", "Posts the event to guild chat (one line): what, when, host and prize.")
    d.more = W.Btn(d.bar, "...", 34, function(btn) UI:EvMoreMenu(btn) end, nil, 28)
    d.more:SetPoint("RIGHT", d.ann, "LEFT", -6, 0)
    W.Tip(d.more, "More", "Change the time, prize or event points, cancel or delete the event.")
    d.barText = W.Label(d.bar, "", "GameFontHighlightSmall", C.muted)
    d.barText:SetPoint("LEFT", d.bar, "LEFT", 10, 0)
    d.barText:SetPoint("RIGHT", d.more, "LEFT", -10, 0)
    d.barText:SetJustifyH("LEFT")
    d.barText:SetWordWrap(false)
    d.empty = W.Label(d, "No event selected. Pick one on the left, or create one with New event.", "GameFontHighlight", C.muted)
    d.empty:SetPoint("CENTER", d, "CENTER", 0, 0)

    self:EvBuildCreate(p)
    self:EvBuildSeason(p)
    self:EvBuildHosts(p)
end

---------------------------------------------------------------------------
-- Obnova
---------------------------------------------------------------------------
function UI:RefreshEvents()
    local h = self.evHeader
    local canCreate = E:CanCreate()
    local officer = ns:IsOfficer()
    self.evNewBtn:SetShown(canCreate)
    self.evHostsBtn:SetShown(officer)
    W.SetActive(self.evSeasonBtn, self.evView == "season")
    W.SetActive(self.evHostsBtn, self.evView == "hosts")
    local v = self.evView
    if v == "create" and not canCreate then v = "list" self.evView = "list" end
    if v == "hosts" and not officer then v = "list" self.evView = "list" end
    self.evListBox:SetShown(v == "list")
    self.evDetail:SetShown(v == "list")
    self.evCreate:SetShown(v == "create")
    self.evSeason:SetShown(v == "season")
    self.evHosts:SetShown(v == "hosts")
    if v == "create" then
        h.title:SetText(self.evEditId and "Change event" or "Plan a guild event")
        h.sub:SetText("Pick a template, fill in a few fields. Event points are separate from SR points.")
        self:EvRefreshCreate()
    elseif v == "season" then
        h.title:SetText("Season ladder")
        h.sub:SetText("Event points only - SR points are not touched.")
        self:EvRefreshSeason()
    elseif v == "hosts" then
        h.title:SetText("Event hosts")
        h.sub:SetText("Players who can create and run events. Officers can always do it.")
        self:EvRefreshHosts()
    else
        h.title:SetText("Guild events")
        h.sub:SetText("Raffles, duel cups, death roll, quizzes, races and more · event points are separate from SR points")
        self:EvRefreshList()
        self:EvRefreshDetail()
    end
end

function UI:EvRefreshList()
    local live, up, past = E:List()
    local data = {}
    local function head(t) data[#data + 1] = { header = true, noIcon = true, cols = { W.HEX.muted .. t .. "|r", "" } } end
    local function add(e)
        local sel = self.evSel == e.id
        local n = #E:Joined(e)
        local right = e.status == "live" and (W.HEX.green .. "live|r") or (e.status == "cancelled" and (W.HEX.red .. "cancelled|r"))
            or (n > 0 and (n .. " signed") or "")
        data[#data + 1] = {
            noIcon = true,
            cols = { (sel and W.HEX.yellow or "") .. e.title .. (sel and "|r" or ""),
                (right ~= "" and right or (W.HEX.muted .. date("%d.%m. %H:%M", tonumber(e.date) or 0) .. "|r")) },
            tip = e.title .. "\n" .. E.KindLabel(e.kind) .. " · " .. When(e.date) .. " · host " .. (e.host or "?"),
            onClick = function() UI.evSel = e.id UI:Refresh() end,
        }
    end
    if #live > 0 then head("LIVE NOW") for _, e in ipairs(live) do add(e) end end
    if #up > 0 then head("UPCOMING") for _, e in ipairs(up) do add(e) end end
    if #past > 0 then head("FINISHED") for i, e in ipairs(past) do if i <= 20 then add(e) end end end
    if #data == 0 then data[1] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No events yet." .. (E:CanCreate() and " Create one with New event." or "") .. "|r" } } end
    self.evList:SetData(data)
    -- vybraný event: prvý živý / najbližší, ak žiadny
    if not self.evSel or not E:Get(self.evSel) then
        local first = live[1] or up[1] or past[1]
        self.evSel = first and first.id or nil
        if first then self:EvRefreshList() end
    end
end

function UI:EvSelected() return E:Get(self.evSel) end

function UI:EvRefreshDetail()
    local d = self.evDetail
    local e = self:EvSelected()
    local has = e ~= nil
    for _, x in ipairs({ d.title, d.pill, d.info, d.area, d.bar, d.stats[1], d.stats[2], d.stats[3] }) do x:SetShown(has) end
    d.empty:SetShown(not has)
    if not e then return end
    local edit = E:CanEdit(e)
    d.title:SetText(e.title)
    local st, kind = StatusPill(e)
    W.SetPill(d.pill, st, kind)
    local info = E.KindLabel(e.kind) .. " · host " .. E.ColoredName(e.host or "?") .. W.HEX.muted .. " · " .. When(e.date)
    local pts = e.pts or {}
    info = info .. " · event points: +" .. (pts.join or 0) .. " for joining, +" .. (pts.win or 0) .. " for the winner"
    if e.note and e.note ~= "" then info = info .. "\n" .. e.note end
    d.info:SetText(info)
    -- štatistiky
    local ku = E.KindUI[e.kind]
    local stats = ku and ku.Stats and ku.Stats(e) or nil
    if not stats then
        stats = { { "SIGNED UP", tostring(#E:Joined(e)) }, { "WHEN", date("%a %d.%m. %H:%M", tonumber(e.date) or 0) }, { "PRIZE", (e.prize and e.prize ~= "") and e.prize or "-" } }
    end
    for i = 1, 3 do
        d.stats[i].l:SetText(stats[i] and stats[i][1] or "")
        d.stats[i].v:SetText(stats[i] and stats[i][2] or "")
    end
    -- plocha podľa druhu
    for k, obj in pairs(d.kinds) do obj.frame:SetShown(k == e.kind) end
    if ku and ku.DetailBuild then
        if not d.kinds[e.kind] then
            local f = CreateFrame("Frame", nil, d.area)
            f:SetAllPoints()
            d.kinds[e.kind] = { frame = f, obj = ku.DetailBuild(f) }
        end
        d.gen:Hide()
        d.kinds[e.kind].frame:Show()
        local ok, err = pcall(d.kinds[e.kind].obj.Refresh, d.kinds[e.kind].obj, e)
        if not ok then ns:Print("Event view error: " .. tostring(err), "important") end
    else
        d.gen:Show()
        local names = {}
        for _, n in ipairs(E:Joined(e)) do names[#names + 1] = E.ColoredName(n) end
        d.gen.names:SetText(#names > 0 and table.concat(names, ", ") or (W.HEX.muted .. "Nobody yet.|r"))
        local res = {}
        for n, r in pairs(e.results or {}) do res[#res + 1] = { n = n, r = r } end
        table.sort(res, function(a, b) return (a.r.place or 99) < (b.r.place or 99) end)
        local txt = ""
        for _, x in ipairs(res) do
            if x.r.place then txt = txt .. (txt == "" and "Results: " or ", ") .. x.r.place .. ". " .. E.ColoredName(x.n) end
        end
        d.gen.note:SetText(txt)
    end
    -- spodná lišta
    local over = e.status == "done" or e.status == "cancelled"
    local joined = E:IsJoined(e)
    d.join:SetShown(not over)
    d.join:SetText(joined and "Leave" or "Sign up")
    W.SetStyle(d.join, joined and "ghost" or "primary")
    d.ann:SetShown(edit and not over)
    d.more:SetShown(edit or E:CanDelete(e))
    d.main:SetShown(edit and not over)
    if e.status == "planned" then
        d.main:SetText((ku and ku.startLabel) or "Start event")
        d.main:SetScript("OnClick", function()
            if ku and ku.Start then ku.Start(e) else ns:DoOp({ op = "evset", id = e.id, status = "live" }) end
        end)
    else
        d.main:SetText("Finish")
        d.main:SetScript("OnClick", function() UI:EvFinish(e) end)
    end
    local txt
    if over then
        txt = e.status == "cancelled" and "This event was cancelled." or "This event is over."
    elseif joined then txt = W.HEX.green .. "You are signed up.|r"
    else txt = "Sign up so the host knows you're coming." end
    d.barText:SetText(txt)
end

---------------------------------------------------------------------------
-- Akcie
---------------------------------------------------------------------------
function UI:EvToggleJoin()
    local e = self:EvSelected()
    if not e then return end
    ns:DoOp({ op = "evjoin", id = e.id, out = E:IsJoined(e) or nil })
end

function UI:EvAnnounce()
    local e = self:EvSelected()
    if not e then return end
    local srv = ns.ServerTimeText and ns.ServerTimeText(e.date)
    local t = date("%a %d.%m. %H:%M", tonumber(e.date) or 0) .. (srv and (" (server " .. srv .. ")") or "")
    local msg = string.format("[GSR] %s: %s - %s - host %s%s. Sign up in GuildSR > Events.", E.KindLabel(e.kind), e.title, t, e.host or "?",
        (e.prize and e.prize ~= "") and (" - prize " .. e.prize) or "")
    if #msg > 250 then msg = msg:sub(1, 247) .. "..." end
    Chat(msg, "GUILD")
end

function UI:EvMoreMenu(btn)
    local e = self:EvSelected()
    if not e then return end
    local items = {}
    if E:CanEdit(e) and e.status ~= "done" and e.status ~= "cancelled" then
        items[#items + 1] = { text = "Change event...", fn = function() UI.evView = "create" UI.evEditId = e.id UI:EvLoadCreate(e) UI:Refresh() end }
        items[#items + 1] = { text = "Sign up a player...", fn = function()
            W.Ask("Player to sign up:", "", function(txt)
                local n = ns.Short(strtrim(txt or ""))
                if n and n ~= "" then ns:DoOp({ op = "evjoin", id = e.id, name = n }) end
            end)
        end }
    end
    local open = e.status ~= "done" and e.status ~= "cancelled"
    if open and (E:CanEdit(e) or E:CanDelete(e)) then
        items[#items + 1] = { text = "Give to another host...", fn = function()
            W.Ask("New host (an officer or an Event host):", "", function(txt)
                local n = ns.Short(strtrim(txt or ""))
                if n and n ~= "" then ns:DoOp({ op = "evset", id = e.id, newHost = n }) end
            end)
        end }
        items[#items + 1] = { text = "Cancel event", fn = function()
            W.Confirm("Cancel " .. e.title .. "? Players will see it as cancelled.", function() ns:DoOp({ op = "evset", id = e.id, status = "cancelled" }) end)
        end }
    end
    items[#items + 1] = { text = W.HEX.red .. "Delete event|r", fn = function()
        W.Confirm("Delete " .. e.title .. " for the whole guild? Its results and event points go too.", function() ns:DoOp({ op = "evdel", id = e.id }) end)
    end }
    self:ShowMenu(btn, items)
end

-- Výsledky: každý prihlásený +body za účasť, víťaz +body za výhru, druhý +body za 2. miesto
function E:BuildResults(e, first, second, gold1, gold2)
    local pts = e.pts or {}
    local res, owed = {}, {}
    for _, n in ipairs(self:Joined(e)) do res[n] = { pts = tonumber(pts.join) or 0 } end
    if first then
        res[first] = res[first] or { pts = tonumber(pts.join) or 0 }
        res[first].pts = res[first].pts + (tonumber(pts.win) or 0)
        res[first].place = 1
        if tonumber(gold1) and tonumber(gold1) > 0 then owed[first] = { g = math.floor(tonumber(gold1)) } end
    end
    if second and second ~= first then
        res[second] = res[second] or { pts = tonumber(pts.join) or 0 }
        res[second].pts = res[second].pts + (tonumber(pts.second) or 0)
        res[second].place = 2
        if tonumber(gold2) and tonumber(gold2) > 0 then owed[second] = { g = math.floor(tonumber(gold2)) } end
    end
    -- host za usporiadanie eventu (body za hosta zo sezóny)
    return res, owed
end

-- Všeobecné ukončenie: víťaz, 2. miesto, zlato
function UI:EvFinish(e)
    local ku = E.KindUI[e.kind]
    if ku and ku.Finish then return ku.Finish(e) end
    local joined = E:Joined(e)
    if #joined == 0 then
        W.Confirm("Nobody signed up. Finish " .. e.title .. " without results?", function()
            ns:DoOp({ op = "evresult", id = e.id, results = {}, owed = {}, finish = true })
        end)
        return
    end
    local function pick(title, exclude, fn, allowNone)
        local items = { { text = W.HEX.muted .. title .. "|r", fn = function() end } }
        if allowNone then items[#items + 1] = { text = "Nobody", fn = function() fn(nil) end } end
        for _, n in ipairs(joined) do
            if n ~= exclude then items[#items + 1] = { text = E.ColoredName(n), fn = function() fn(n) end } end
        end
        UI:ShowMenu(UI.evDetail.main, items)
    end
    pick("Who won?", nil, function(first)
        C_Timer.After(0.05, function()
            pick("2nd place?", first, function(second)
                W.Ask("Gold for " .. first .. (second and (" and " .. second .. " (e.g. 100 50)") or "") .. " - 0 = no gold:", "0", function(txt)
                    local g1, g2 = (txt or ""):match("(%d+)%D*(%d*)")
                    local res, owed = E:BuildResults(e, first, second, g1, g2)
                    ns:DoOp({ op = "evresult", id = e.id, results = res, owed = owed, finish = true })
                end)
            end, true)
        end)
    end)
end

---------------------------------------------------------------------------
-- Nový / zmena eventu
---------------------------------------------------------------------------
local DESC = {
    raffle = "Tickets from raids, events, buffs or gold. Draw with /roll.",
    duel = "Bracket. Results from the game's duel message.",
    hideseek = "Hot / cold by distance, works across layers.",
    deathroll = "Tables of 4-5 players, roll down to 1.",
    quiz = "Questions in guild chat, answers in the addon.",
    race = "Levels from the guild roster.",
    fishing = "Fish counted from each fisher's loot.",
    checkpoint = "Checkpoints the host sets, times from the addon.",
    treasure = "Clues unlocked by place, trade or /wave.",
    custom = "Sign-ups and results you set by hand.",
}

function UI:EvBuildCreate(p)
    local c = CreateFrame("Frame", nil, p)
    c:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -100)
    c:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -20, 30)
    c:Hide()
    self.evCreate = c
    local cap1 = W.Caption(c, "1 · TEMPLATE")
    cap1:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
    c.kindBtns = {}
    for i, k in ipairs(E.KINDS) do
        local b = W.Btn(c, k.label, 196, function() UI.evNewKind = k.key UI:Refresh() end, nil, 30)
        local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
        b:SetPoint("TOPLEFT", cap1, "BOTTOMLEFT", col * 204, -8 - row * 36)
        W.Tip(b, k.label, (E.KindUI[k.key] and E.KindUI[k.key].desc) or DESC[k.key] or "")
        c.kindBtns[k.key] = b
    end
    local cap2 = W.Caption(c, "2 · DETAILS")
    cap2:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -96)
    local function field(label, w, x, y, ph)
        local l = W.Label(c, label, "GameFontHighlightSmall", C.muted)
        l:SetPoint("TOPLEFT", c, "TOPLEFT", x, y)
        local e = W.EditBox(c, w, ph)
        e:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -4)
        e:SetHeight(26)
        return e
    end
    c.title = field("Title", 330, 0, -118, "e.g. New Year raffle")
    c.title:SetMaxLetters(60)
    c.day = field("Date (dd.mm.)", 100, 344, -118, "today")
    c.time = field("Time (your time)", 100, 456, -118, "hh:mm")
    c.prize = field("Prize", 240, 568, -118, "e.g. 200 g, a mount")
    c.prize:SetMaxLetters(120)
    c.pj = field("Points: joining", 70, 0, -172, "10")
    c.pw = field("Winner", 70, 84, -172, "50")
    c.ps = field("2nd place", 70, 168, -172, "25")
    c.note = field("Note (optional)", 560, 252, -172, "where to meet, rules...")
    c.note:SetMaxLetters(300)
    W.Tip(c.pj, "Event points", "Season points for everyone who joined, extra for the winner and 2nd place. They never change SR points.")
    c.cap3 = W.Caption(c, "3 · SETUP")
    c.cap3:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -230)
    c.setupArea = CreateFrame("Frame", nil, c)
    c.setupArea:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -250)
    c.setupArea:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 50)
    c.setupNone = W.Label(c.setupArea, "", "GameFontHighlightSmall", C.muted)
    c.setupNone:SetPoint("TOPLEFT", c.setupArea, "TOPLEFT", 0, 0)
    c.setupNone:SetPoint("RIGHT", c.setupArea, "RIGHT", 0, 0)
    c.setupNone:SetJustifyH("LEFT")
    c.setups = {}
    c.preview = W.Label(c, "", "GameFontHighlightSmall", C.muted)
    c.preview:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 12)
    c.create = W.Btn(c, "Create event", 130, function() UI:EvSubmitCreate() end, "primary", 30)
    c.create:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 4)
    c.cancel = W.Btn(c, "Cancel", 90, function() UI.evView = "list" UI:Refresh() end, nil, 30)
    c.cancel:SetPoint("RIGHT", c.create, "LEFT", -8, 0)
end

-- naplní formulár (nový event alebo zmena existujúceho)
function UI:EvLoadCreate(e)
    local c = self.evCreate
    if not c then return end
    self.evNewKind = e and e.kind or self.evNewKind or "raffle"
    c.title:SetText(e and e.title or "")
    c.day:SetText(e and date("%d.%m.", e.date) or "")
    c.time:SetText(e and date("%H:%M", e.date) or "")
    c.prize:SetText(e and e.prize or "")
    local pts = e and e.pts or {}
    c.pj:SetText(tostring(pts.join or 10))
    c.pw:SetText(tostring(pts.win or 50))
    c.ps:SetText(tostring(pts.second or 25))
    c.note:SetText(e and e.note or "")
    self.evLoadData = e and e.data or nil
    self.evLoadedKind = nil
end

function UI:EvRefreshCreate()
    local c = self.evCreate
    local kind = self.evNewKind or "raffle"
    local editing = self.evEditId and E:Get(self.evEditId)
    for k, b in pairs(c.kindBtns) do
        W.SetActive(b, k == kind)
        b:SetEnabled(not editing or k == kind)
    end
    c.create:SetText(editing and "Save changes" or "Create event")
    c.cap3:SetText("3 · " .. E.KindLabel(kind):upper() .. " SETUP")
    local ku = E.KindUI[kind]
    for k, s in pairs(c.setups) do s.frame:SetShown(k == kind) end
    if ku and ku.SetupBuild then
        c.setupNone:Hide()
        if not c.setups[kind] then
            local f = CreateFrame("Frame", nil, c.setupArea)
            f:SetAllPoints()
            c.setups[kind] = { frame = f, obj = ku.SetupBuild(f) }
        end
        c.setups[kind].frame:Show()
        if self.evLoadedKind ~= kind then
            self.evLoadedKind = kind
            if c.setups[kind].obj.Load then c.setups[kind].obj:Load(self.evLoadData or {}) end
        end
    else
        c.setupNone:Show()
        c.setupNone:SetText((DESC[kind] or "") .. "\n\nNothing else to set for this template: players sign up in the Events tab, and when it's over the host picks the winner (and 2nd place) with Finish.")
    end
    local when = self:RaidDateFromInput(strtrim(c.day:GetText() or ""), strtrim(c.time:GetText() or ""))
    local srv = when and ns.ServerTimeText and ns.ServerTimeText(when)
    c.preview:SetText("Preview: " .. E.KindLabel(kind) .. " · " .. (when and (date("%a %d.%m. %H:%M", when) .. (srv and (" (server " .. srv .. ")") or "")) or "?") .. " · host " .. (editing and editing.host or ns.PlayerName()))
end

function UI:EvSubmitCreate()
    local c = self.evCreate
    local kind = self.evNewKind or "raffle"
    local title = strtrim(c.title:GetText() or "")
    if title == "" then ns:Print("The event needs a title.", "important") return end
    local when = self:RaidDateFromInput(strtrim(c.day:GetText() or ""), strtrim(c.time:GetText() or ""))
    if not when then ns:Print("Date must be dd.mm. and time hh:mm, e.g. 31.12. and 21:30.", "important") return end
    local editing = self.evEditId and E:Get(self.evEditId)
    if not editing and when < math.floor(ns.Now() / 60) * 60 - 60 then
        ns:Print("The event can't start in the past - pick a later date or time.", "important") return
    end
    local function n(box, def) local v = tonumber(strtrim(box:GetText() or "")) return v and math.max(0, math.min(1000, math.floor(v))) or def end
    local pts = { join = n(c.pj, 10), win = n(c.pw, 50), second = n(c.ps, 25) }
    local data
    local s = c.setups[kind]
    if s and s.obj.Get then
        local d, err = s.obj:Get()
        if not d then ns:Print(err or "Check the setup fields.", "important") return end
        data = d
    end
    local prize, note = strtrim(c.prize:GetText() or ""), strtrim(c.note:GetText() or "")
    local ok
    if editing then
        -- dáta podľa druhu: zachovať priebežný stav (napr. lístky, stoly) a zmeniť iba nastavenia
        local merged = ns.DeepCopy(editing.data or {})
        for k, v in pairs(data or {}) do merged[k] = v end
        ok = ns:DoOp({ op = "evset", id = editing.id, title = title, date = when, prize = prize, note = note, pts = pts, data = merged })
    else
        local id = E:NewId()
        ok = ns:DoOp({ op = "evcreate", id = id, kind = kind, title = title, date = when, prize = prize, note = note, pts = pts, data = data or {} })
        if ok then self.evSel = id end
    end
    if ok then
        self.evView = "list"
        self.evEditId = nil
        self:Refresh()
    end
end

---------------------------------------------------------------------------
-- Sezóna
---------------------------------------------------------------------------
function UI:EvBuildSeason(p)
    local s = CreateFrame("Frame", nil, p)
    s:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -100)
    s:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -20, 30)
    s:Hide()
    self.evSeason = s
    local left = Section(s, "LADDER")
    left:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -380, 0)
    s.name = W.Label(left, "", "GameFontHighlight", C.text)
    s.name:SetPoint("TOPRIGHT", left, "TOPRIGHT", -14, -12)
    s.list = W.CreateList(left, { { w = 30 }, { w = 220 }, { w = 80, align = "RIGHT" }, { w = 70, align = "RIGHT" }, { w = 80, align = "RIGHT" } }, 10, 26)
    s.list.sf:SetPoint("TOPLEFT", left, "TOPLEFT", 4, -36)
    s.list.sf:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -6, 46)
    s.setBtn = W.Btn(left, "Set season", 110, function() UI:EvAskSeason() end, nil, 26)
    s.setBtn:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -12, 12)
    W.Tip(s.setBtn, "Set season", "Name and dates of the season (officers). The ladder counts finished events between these dates.")
    s.copyBtn = W.Btn(left, "Top 10 to chat", 120, function() UI:EvSeasonToChat() end, nil, 26)
    s.copyBtn:SetPoint("RIGHT", s.setBtn, "LEFT", -8, 0)
    W.Tip(s.copyBtn, "Top 10 to chat", "Posts the top 10 of the season to guild chat (two lines).")
    local right = Section(s, "PRIZE GOLD OWED (HOST TICKS OFF)")
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0)
    right:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 0, 0)
    s.owed = W.CreateList(right, { { w = 230 }, { w = 80, align = "RIGHT" } }, 10, 30)
    s.owed.sf:SetPoint("TOPLEFT", right, "TOPLEFT", 4, -36)
    s.owed.sf:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -6, 8)
end

function UI:EvRefreshSeason()
    local s = self.evSeason
    local season = E:Season()
    s.name:SetText(season and (season.name .. W.HEX.muted .. "  " .. date("%d.%m.", season.from) .. " - " .. date("%d.%m.", season.to - 1) .. "|r") or (W.HEX.muted .. "No season set: all finished events count|r"))
    s.setBtn:SetShown(ns:IsOfficer())
    local data = { { header = true, noIcon = true, cols = { "#", "PLAYER", "EVENTS", "WINS", "POINTS" } } }
    for i, r in ipairs(E:SeasonLadder()) do
        data[#data + 1] = { noIcon = true, cols = { tostring(i), E.ColoredName(r.name), tostring(r.events), tostring(r.wins), W.HEX.yellow .. r.pts .. "|r" } }
    end
    if #data == 1 then data[2] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No finished events with points yet.|r" } } end
    s.list:SetData(data)
    local od = {}
    for _, o in ipairs(E:Owed()) do
        local can = E:CanEdit(o.event)
        od[#od + 1] = { noIcon = true,
            cols = { E.ColoredName(o.name) .. W.HEX.muted .. " · " .. o.event.title .. "|r", o.paid and (W.HEX.green .. "paid|r") or (W.HEX.yellow .. o.g .. " g|r") },
            btn = can and { text = o.paid and "Undo" or "Paid", w = 60, fn = function() ns:DoOp({ op = "evpaid", id = o.event.id, name = o.name, paid = not o.paid or nil }) end } or nil }
    end
    if #od == 0 then od[1] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No prize gold owed.|r" } } end
    s.owed:SetData(od)
end

function UI:EvAskSeason()
    local cur = E:Season()
    local def = cur and string.format("%s %s-%s", cur.name, date("%d.%m.%Y", cur.from), date("%d.%m.%Y", cur.to - 1))
        or ("Season " .. date("%d.%m.%Y") .. "-" .. date("%d.%m.%Y", ns.Now() + 60 * 86400))
    W.Ask("Season name and dates (Name dd.mm.yyyy-dd.mm.yyyy):", def, function(txt)
        local name, d1, m1, y1, d2, m2, y2 = (txt or ""):match("^%s*(.-)%s+(%d%d?)%.(%d%d?)%.(%d%d%d%d)%s*%-%s*(%d%d?)%.(%d%d?)%.(%d%d%d%d)%s*$")
        if not name or name == "" then ns:Print("Write it as: Winter 01.12.2026-28.02.2027", "important") return end
        local from = time({ year = tonumber(y1), month = tonumber(m1), day = tonumber(d1), hour = 0 })
        local to = time({ year = tonumber(y2), month = tonumber(m2), day = tonumber(d2), hour = 0 }) + 86400
        ns:DoOp({ op = "evseason", name = name, from = from, to = to })
    end)
end

function UI:EvSeasonToChat()
    local lad = E:SeasonLadder()
    if #lad == 0 then ns:Print("Nobody has event points yet.", "important") return end
    local s = E:Season()
    local parts = {}
    for i = 1, math.min(10, #lad) do parts[#parts + 1] = i .. ". " .. lad[i].name .. " " .. lad[i].pts end
    local lines, cur = {}, {}
    local head = "[GSR] " .. (s and s.name or "Event points") .. " top: "
    for _, part in ipairs(parts) do
        local test = (#lines == 0 and head or "[GSR] ") .. table.concat(cur, ", ") .. ", " .. part
        if #cur > 0 and #test > 240 then
            lines[#lines + 1] = (#lines == 0 and head or "[GSR] ") .. table.concat(cur, ", ")
            cur = {}
        end
        cur[#cur + 1] = part
    end
    if #cur > 0 then lines[#lines + 1] = (#lines == 0 and head or "[GSR] ") .. table.concat(cur, ", ") end
    for i, l in ipairs(lines) do if i <= 2 then C_Timer.After((i - 1) * 0.3, function() Chat(l, "GUILD") end) end end
end

---------------------------------------------------------------------------
-- Event hosts (officeri)
---------------------------------------------------------------------------
function UI:EvBuildHosts(p)
    local hf = CreateFrame("Frame", nil, p)
    hf:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -100)
    hf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -20, 30)
    hf:Hide()
    self.evHosts = hf
    local box = Section(hf, "EVENT HOSTS")
    box:SetPoint("TOPLEFT", hf, "TOPLEFT", 0, 0)
    box:SetPoint("BOTTOMLEFT", hf, "BOTTOMLEFT", 0, 0)
    box:SetWidth(460)
    hf.list = W.CreateList(box, { { w = 260 } }, 10, 30)
    hf.list.sf:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -36)
    hf.list.sf:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -6, 52)
    hf.name = W.EditBox(box, 240, "character name")
    hf.name:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 14, 14)
    hf.name:SetHeight(26)
    hf.add = W.Btn(box, "Add host", 100, function()
        local n = ns.Short(strtrim(hf.name:GetText() or ""))
        if not n or n == "" then return end
        if ns:DoOp({ op = "evhost", name = n }) then hf.name:SetText("") end
    end, "primary", 26)
    hf.add:SetPoint("LEFT", hf.name, "RIGHT", 8, 0)
    local info = W.Label(hf, "Event hosts can create events and run their own: sign-ups, raffle draws, death roll tables, results and prize gold. They can't change SR points, raids, loot or settings.\n\nOfficers can always create and run events. The list is shared with the whole guild.", "GameFontHighlightSmall", C.muted)
    info:SetPoint("TOPLEFT", box, "TOPRIGHT", 20, -6)
    info:SetPoint("RIGHT", hf, "RIGHT", 0, 0)
    info:SetJustifyH("LEFT")
end

function UI:EvRefreshHosts()
    local hf = self.evHosts
    local data = {}
    for _, n in ipairs(E:Hosts()) do
        data[#data + 1] = { noIcon = true, cols = { E.ColoredName(n) },
            btn = { text = "Remove", w = 70, style = "danger", fn = function() ns:DoOp({ op = "evhost", name = n, del = true }) end } }
    end
    if #data == 0 then data[1] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No event hosts yet - only officers can create events.|r" } } end
    hf.list:SetData(data)
end

-- odpočty (ťah v death rolle, čas na odpoveď v kvíze...): obnoviť detail raz za sekundu
local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    if acc < 1 then return end
    acc = 0
    if not (UI.frame and UI.frame:IsShown() and UI.page == "events" and UI.evView == "list") then return end
    local e = UI:EvSelected()
    local ku = e and E.KindUI[e.kind]
    if e and e.status == "live" and ku and ku.tick then pcall(UI.EvRefreshDetail, UI) end
end)
