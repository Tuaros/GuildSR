-- GuildSR - Buff assignments: kto dáva ktorý buff (paladin blessing + aura, shaman totemy,
-- warlock curse, sunder, Fortitude / Mark of the Wild / Intellect po skupinách).
-- Samostatné okno (raid control panel alebo /gsr assign). Announce pošle prehľad do raid chatu.
-- Priradenia sú uložené lokálne (GuildSRDB.ui.assign, podľa mena hráča) a ostávajú aj na ďalší raid.
local ADDON, ns = ...

local BA = {}
ns.BuffAssign = BA

local NONE = "-"
BA.OPT = {
    bless = { "Kings", "Wisdom", "Might", "Salvation", "Light", "Sanctuary" },
    aura = { "Devotion", "Retribution", "Concentration", "Shadow Resistance", "Frost Resistance", "Fire Resistance", "Sanctity" },
    earth = { "Strength of Earth", "Stoneskin", "Tremor" },
    air = { "Windfury", "Grace of Air", "Tranquil Air", "Nature Resistance", "Grounding", "Windwall" },
    water = { "Mana Spring", "Mana Tide", "Healing Stream", "Poison Cleansing", "Disease Cleansing", "Fire Resistance" },
    fire = { "Searing", "Flametongue", "Frost Resistance", "Magma", "Fire Nova" },
}
-- úlohy ostatných povolaní; buff = rozdeľuje sa po skupinách
BA.TASKS = {
    PRIEST = { { "Fortitude", true }, { "Shadow Protection", true }, { "Divine Spirit", true } },
    MAGE = { { "Arcane Intellect", true }, { "Decurse" } },
    DRUID = { { "Mark of the Wild", true }, { "Faerie Fire" }, { "Innervate" } },
    WARLOCK = { { "Curse of the Elements" }, { "Curse of Recklessness" }, { "Curse of Shadow" }, { "Curse of Weakness" }, { "Curse of Tongues" }, { "Curse of Doom" } },
    WARRIOR = { { "Sunder Armor" }, { "Demoralizing Shout" }, { "Thunder Clap" } },
}
local BUFF_TASK = {}
for _, list in pairs(BA.TASKS) do for _, t in ipairs(list) do if t[2] then BUFF_TASK[t[1]] = true end end end

local function DB()
    GuildSRDB.ui.assign = type(GuildSRDB.ui.assign) == "table" and GuildSRDB.ui.assign or {}
    return GuildSRDB.ui.assign
end
function BA:Get(name)
    local db = DB()
    db[name] = type(db[name]) == "table" and db[name] or {}
    return db[name]
end

---------------------------------------------------------------------------
-- Hráči: herný raid (skupiny z hry), inak plán skupín vybraného raidu
---------------------------------------------------------------------------
function BA:Players()
    local G = ns.Groups
    local raid = ns.UI and ns.UI.selectedRaid and ns:GetRaid(ns.UI.selectedRaid)
    if raid and raid.status == "closed" then raid = nil end
    local inRaid = IsInRaid and IsInRaid()
    local plan = (not inRaid) and G and G.CurrentPlan and G:CurrentPlan() or nil
    local out = {}
    for _, p in ipairs(G and G:Players(raid) or {}) do
        local grp = p.sub
        if not inRaid and type(plan) == "table" then
            for n, g in pairs(plan) do if ns.SameName(n, p.name) then grp = tonumber(g) end end
        end
        if (not inRaid or p.inRaid) and p.class then
            out[#out + 1] = { name = p.name, class = p.class, role = p.role, spec = p.spec, group = grp }
        end
    end
    table.sort(out, function(a, b)
        if (a.group or 9) ~= (b.group or 9) then return (a.group or 9) < (b.group or 9) end
        return a.name < b.name
    end)
    return out, inRaid
end

local function GroupsPresent(players)
    local seen, list = {}, {}
    for _, p in ipairs(players) do
        if p.group and not seen[p.group] then seen[p.group] = true list[#list + 1] = p.group end
    end
    if #list == 0 then for g = 1, math.max(1, math.ceil(#players / 5)) do list[#list + 1] = g end end
    table.sort(list)
    return list
end

-- skupiny rozdelené medzi k hráčov po súvislých kusoch: { "1-2", "3-4", "5" }
local function SplitGroups(groups, k)
    local out = {}
    if k <= 0 then return out end
    if k == 1 then return { "All" } end
    local n = #groups
    local i = 1
    for j = 1, k do
        local size = math.floor(n / k) + ((j <= n % k) and 1 or 0)
        if size <= 0 then out[j] = NONE else
            local a, b = groups[i], groups[i + size - 1]
            out[j] = (a == b) and tostring(a) or (a .. "-" .. b)
            i = i + size
        end
    end
    return out
end

function BA:Rows(players)
    local pal, sham, other = {}, {}, {}
    for _, p in ipairs(players) do
        if p.class == "PALADIN" then pal[#pal + 1] = p
        elseif p.class == "SHAMAN" then sham[#sham + 1] = p
        elseif BA.TASKS[p.class] and (p.class ~= "WARRIOR" or p.role == "TANK") then other[#other + 1] = p end
    end
    return pal, sham, other
end

---------------------------------------------------------------------------
-- Automatické rozdelenie
---------------------------------------------------------------------------
function BA:Auto()
    local players = self:Players()
    local pal, sham, other = self:Rows(players)
    local byGroup = {}
    for _, p in ipairs(players) do
        local g = p.group or 0
        byGroup[g] = byGroup[g] or { tank = 0, melee = 0, caster = 0 }
        local b = byGroup[g]
        if p.role == "TANK" then b.tank = b.tank + 1
        elseif p.role == "MDPS" then b.melee = b.melee + 1
        else b.caster = b.caster + 1 end
    end
    -- paladini: blessing v poradí dôležitosti, aura podľa skupiny
    local usedAura = {}
    for i, p in ipairs(pal) do
        local a = self:Get(p.name)
        a.bless = BA.OPT.bless[i] or NONE
        local b = byGroup[p.group or 0] or { tank = 0, melee = 0, caster = 0 }
        local want = (b.tank > 0 and { "Devotion", "Retribution", "Concentration" })
            or (b.melee >= 2 and { "Retribution", "Devotion", "Concentration" })
            or { "Concentration", "Devotion", "Retribution" }
        local g = p.group or 0
        usedAura[g] = usedAura[g] or {}
        a.aura = NONE
        for _, x in ipairs(want) do
            if not usedAura[g][x] then a.aura = x usedAura[g][x] = true break end
        end
        if a.aura == NONE then a.aura = "Shadow Resistance" end
    end
    -- shamani: Air totemy pôsobia vo Forever na celý raid -> striedať Windfury / Grace of Air
    -- (aj Strength of Earth); Mana Spring je iba pre skupinu -> druhý shaman v skupine dá Healing Stream
    local airCycle = { "Windfury", "Grace of Air", "Tranquil Air", "Grounding" }
    local earthCycle = { "Strength of Earth", "Stoneskin", "Tremor" }
    local inGroup = {}
    for i, p in ipairs(sham) do
        local a = self:Get(p.name)
        local g = p.group or 0
        inGroup[g] = (inGroup[g] or 0) + 1
        local second = inGroup[g] > 1
        a.earth = earthCycle[i] or "Stoneskin"
        a.air = airCycle[i] or "Windwall"
        a.water = second and "Healing Stream" or "Mana Spring"
        a.fire = (p.role == "HEAL") and NONE or "Searing"
    end
    -- ostatní
    local groups = GroupsPresent(players)
    local function list(cls, cond)
        local t = {}
        for _, p in ipairs(other) do if p.class == cls and (not cond or cond(p)) then t[#t + 1] = p end end
        return t
    end
    local function split(ps, task)
        local parts = SplitGroups(groups, #ps)
        for i, p in ipairs(ps) do
            local a = self:Get(p.name)
            a.task, a.groups = task, parts[i]
        end
    end
    split(list("PRIEST"), "Fortitude")
    split(list("MAGE"), "Arcane Intellect")
    local druids = list("DRUID")
    if #druids >= 2 then
        local ff
        for _, p in ipairs(druids) do if p.role ~= "HEAL" then ff = p break end end
        if ff then
            local a = self:Get(ff.name)
            a.task, a.groups = "Faerie Fire", nil
            local rest = {}
            for _, p in ipairs(druids) do if p ~= ff then rest[#rest + 1] = p end end
            druids = rest
        end
    end
    split(druids, "Mark of the Wild")
    local curses = BA.TASKS.WARLOCK
    for i, p in ipairs(list("WARLOCK")) do
        local a = self:Get(p.name)
        a.task, a.groups = curses[i] and curses[i][1] or NONE, nil
    end
    local wt = BA.TASKS.WARRIOR
    for i, p in ipairs(list("WARRIOR")) do
        local a = self:Get(p.name)
        a.task, a.groups = wt[i] and wt[i][1] or NONE, nil
    end
end

---------------------------------------------------------------------------
-- Announce do raid chatu (hráči bez addonu to vidia tiež)
---------------------------------------------------------------------------
local function val(x) return x and x ~= NONE and x ~= "" end

function BA:Lines()
    local players = self:Players()
    local pal, sham, other = self:Rows(players)
    local lines = {}
    local function g(p) return p.group and (" (G" .. p.group .. ")") or "" end
    local t = {}
    for _, p in ipairs(pal) do local a = self:Get(p.name) if val(a.bless) then t[#t + 1] = a.bless .. " - " .. p.name end end
    if #t > 0 then lines[#lines + 1] = { "Blessings: ", t } end
    t = {}
    for _, p in ipairs(pal) do local a = self:Get(p.name) if val(a.aura) then t[#t + 1] = p.name .. g(p) .. " " .. a.aura end end
    if #t > 0 then lines[#lines + 1] = { "Auras: ", t } end
    t = {}
    for _, p in ipairs(sham) do
        local a, tot = self:Get(p.name), {}
        for _, k in ipairs({ "earth", "air", "water", "fire" }) do if val(a[k]) then tot[#tot + 1] = a[k] end end
        if #tot > 0 then t[#t + 1] = p.name .. g(p) .. ": " .. table.concat(tot, " / ") end
    end
    if #t > 0 then lines[#lines + 1] = { "Totems: ", t, "; " } end
    local cur, deb, buffs = {}, {}, {}
    for _, p in ipairs(other) do
        local a = self:Get(p.name)
        if val(a.task) then
            if a.task:match("^Curse of") then cur[#cur + 1] = a.task:gsub("^Curse of ", ""):gsub("^the ", "") .. " - " .. p.name
            elseif BUFF_TASK[a.task] then
                local gr = val(a.groups) and a.groups or "All"
                buffs[#buffs + 1] = a.task .. " " .. (gr == "All" and "all" or ("G" .. gr)) .. " - " .. p.name
            else deb[#deb + 1] = a.task .. " - " .. p.name end
        end
    end
    if #cur > 0 then lines[#lines + 1] = { "Curses: ", cur } end
    if #deb > 0 then lines[#lines + 1] = { "Debuffs / other: ", deb } end
    table.sort(buffs)
    if #buffs > 0 then lines[#lines + 1] = { "Buffs: ", buffs } end
    -- poskladať riadky do najviac 250 znakov
    local out = {}
    for _, l in ipairs(lines) do
        local head, items, sep = l[1], l[2], l[3] or ", "
        local cur = head
        for i, it in ipairs(items) do
            local add = (cur == head and "" or sep) .. it
            if #cur + #add > 240 and cur ~= head then
                out[#out + 1] = cur
                cur = head .. it
            else
                cur = cur .. add
            end
            if i == #items then out[#out + 1] = cur end
        end
    end
    return out
end

function BA:Announce()
    local lines = self:Lines()
    if #lines == 0 then ns:Print("Nothing assigned yet - press Auto or pick the buffs first.", "important") return end
    local ch = (IsInRaid and IsInRaid()) and "RAID" or ((IsInGroup and IsInGroup()) and "PARTY") or nil
    if not ch then
        ns:Print("You are not in a group - the assignments are shown only to you:", "important")
        for _, l in ipairs(lines) do ns:Chat(l) end
        return
    end
    for i, l in ipairs(lines) do
        C_Timer.After((i - 1) * 0.3, function() SendChatMessage("[GSR] " .. l, ch) end)
    end
end

---------------------------------------------------------------------------
-- Okno
---------------------------------------------------------------------------
local ROW_H = 26
local COLS = {
    pal = { { "bless", "Blessing", 140 }, { "aura", "Aura", 140 } },
    sham = { { "earth", "Earth", 118 }, { "air", "Air", 118 }, { "water", "Water", 118 }, { "fire", "Fire", 118 } },
    other = { { "task", "Task", 170 }, { "groups", "Groups", 80 } },
}
local TIPS = {
    pal = "Blessing: the Greater Blessing this paladin keeps on everyone. Aura: the aura in their own group.",
    sham = "Totems reach the shaman's group. Windfury, Grace of Air and Strength of Earth reach the whole raid on WoW Forever, so one shaman per totem is enough.",
    other = "Groups: which groups this player buffs (Fortitude, Mark of the Wild, Arcane Intellect...).",
}

function BA:Create()
    if self.frame then return end
    local UI = ns.UI
    local W, C = UI.W, UI.W.C
    local f = W.Window("GuildSRBuffAssignFrame", 640, 520, "BUFF ASSIGNMENTS")
    f:SetPoint("CENTER")
    f:Hide()
    self.frame = f
    f.sub = W.Label(f, "", "GameFontHighlightSmall", C.muted)
    f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -30)
    f.auto = W.Btn(f, "Auto", 90, function() BA:Auto() BA:Refresh() end, "primary")
    f.auto:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -50)
    W.Tip(f.auto, "Auto", "Fills in everything from the groups: one Blessing per paladin (Kings, Wisdom, Might, Salvation...), auras by group, Windfury / Grace of Air taken in turns, curses, sunder for the main tank and Fortitude / Mark of the Wild / Intellect split by groups. Change anything by hand afterwards.")
    f.ann = W.Btn(f, "Announce", 100, function() BA:Announce() end)
    f.ann:SetPoint("LEFT", f.auto, "RIGHT", 6, 0)
    W.Tip(f.ann, "Announce", "Posts the assignments to raid chat (party chat in a party), so players without GuildSR see them too.")
    f.clear = W.Btn(f, "Clear", 70, function()
        local db = DB()
        for _, p in ipairs(BA:Players()) do db[p.name] = nil end
        BA:Refresh()
    end, "danger")
    f.clear:SetPoint("LEFT", f.ann, "RIGHT", 6, 0)
    W.Tip(f.clear, "Clear", "Removes the assignments of the players listed here.")

    local sc = W.Scroll(f)
    sc:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -84)
    sc:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
    self.scroll = sc
    self.rows, self.heads = {}, {}
    f:SetScript("OnShow", function() BA:Refresh() end)
end

local function Head(self, i)
    local h = self.heads[i]
    if not h then
        local W = ns.UI.W
        local c = self.scroll.content
        h = CreateFrame("Frame", nil, c)
        h:SetSize(600, 24)
        h.lbl = W.Caption(h, "")
        h.lbl:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 4, 4)
        h.cols = {}
        for j = 1, 4 do
            h.cols[j] = W.Caption(h, "")
        end
        h.tip = CreateFrame("Frame", nil, h)
        h.tip:SetAllPoints(h.lbl)
        h.tip:EnableMouse(true)
        h.tip:SetScript("OnEnter", function(s)
            if not h.tipText then return end
            GameTooltip:SetOwner(s, "ANCHOR_TOPLEFT")
            GameTooltip:SetText(h.lbl:GetText() or "")
            GameTooltip:AddLine(ns.L(h.tipText), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        h.tip:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.heads[i] = h
    end
    return h
end

local function Row(self, i)
    local r = self.rows[i]
    if not r then
        local W = ns.UI.W
        local c = self.scroll.content
        r = CreateFrame("Frame", nil, c)
        r:SetSize(600, ROW_H)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.icon = W.ClassIcon(r, 16)
        r.icon:SetPoint("LEFT", r, "LEFT", 4, 0)
        r.name = W.Label(r, "", "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetWidth(120)
        r.grp = W.Label(r, "", "GameFontHighlightSmall", W.C.muted)
        r.grp:SetPoint("LEFT", r, "LEFT", 150, 0)
        r.btns = {}
        for j = 1, 4 do
            local b = W.Btn(r, "", 110, nil, nil, 22)
            r.btns[j] = b
        end
        self.rows[i] = r
    end
    return r
end

local function OptionsFor(col, p, a)
    if col == "task" then
        local t = {}
        for _, x in ipairs(BA.TASKS[p.class] or {}) do t[#t + 1] = x[1] end
        return t
    elseif col == "groups" then
        if not BUFF_TASK[a.task or ""] then return nil end
        local t = { "All", "1-2", "3-4", "5-6", "7-8", "1-4", "5-8" }
        for g = 1, 8 do t[#t + 1] = tostring(g) end
        return t
    end
    return BA.OPT[col]
end

function BA:Refresh()
    local f = self.frame
    if not f or not f:IsShown() then return end
    local W = ns.UI.W
    local players, inRaid = self:Players()
    local pal, sham, other = self:Rows(players)
    f.sub:SetText(inRaid and "Players and groups from your raid." or "Not in a raid: players from the signups and the group plan of the selected raid.")
    local y, hi, ri = 0, 0, 0
    for _, h in ipairs(self.heads) do h:Hide() end
    for _, r in ipairs(self.rows) do r:Hide() end
    local function section(key, title, list)
        if #list == 0 then return end
        hi = hi + 1
        local h = Head(self, hi)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", self.scroll.content, "TOPLEFT", 0, -y)
        h.lbl:SetText(title)
        h.tipText = TIPS[key]
        local x = 180
        for j = 1, 4 do
            local c = COLS[key][j]
            h.cols[j]:ClearAllPoints()
            if c then
                h.cols[j]:SetText(c[2]:upper())
                h.cols[j]:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", x, 4)
                h.cols[j]:Show()
                x = x + c[3] + 4
            else h.cols[j]:Hide() end
        end
        h:Show()
        y = y + 26
        for n, p in ipairs(list) do
            ri = ri + 1
            local r = Row(self, ri)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", self.scroll.content, "TOPLEFT", 0, -y)
            r.bg:SetColorTexture(1, 1, 1, (n % 2 == 0) and 0.03 or 0)
            W.SetClassIcon(r.icon, p.name)
            local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
            r.name:SetText(p.name)
            if cc then r.name:SetTextColor(cc.r, cc.g, cc.b) end
            r.grp:SetText(p.group and ("G" .. p.group) or "")
            local a = self:Get(p.name)
            local bx = 180
            for j = 1, 4 do
                local c, b = COLS[key][j], r.btns[j]
                b:ClearAllPoints()
                if c then
                    local opts = OptionsFor(c[1], p, a)
                    b:SetWidth(c[3])
                    b:SetPoint("LEFT", r, "LEFT", bx, 0)
                    bx = bx + c[3] + 4
                    local v = a[c[1]]
                    b:SetText(val(v) and v or (opts and "-" or ""))
                    b:SetEnabled(opts ~= nil)
                    b:SetScript("OnClick", function(btn)
                        local entries = { { text = "-", checked = not val(a[c[1]]), fn = function() a[c[1]] = NONE BA:Refresh() end } }
                        for _, o in ipairs(opts or {}) do
                            entries[#entries + 1] = { text = o, checked = a[c[1]] == o, fn = function()
                                a[c[1]] = o
                                if c[1] == "task" and not BUFF_TASK[o] then a.groups = nil end
                                if c[1] == "task" and BUFF_TASK[o] and not val(a.groups) then a.groups = "All" end
                                BA:Refresh()
                            end }
                        end
                        ns.UI:ShowMenu(btn, entries)
                    end)
                    b:Show()
                else b:Hide() end
            end
            r:Show()
            y = y + ROW_H
        end
        y = y + 8
    end
    section("pal", "PALADINS", pal)
    section("sham", "SHAMANS", sham)
    section("other", "OTHERS", other)
    if not self.emptyLbl then
        self.emptyLbl = W.Label(self.scroll.content, "No paladins, shamans or other buffers yet. Join a raid, or plan the groups of a raid in the Groups tab.", "GameFontHighlightSmall", W.C.muted)
        self.emptyLbl:SetPoint("TOPLEFT", self.scroll.content, "TOPLEFT", 4, -8)
        self.emptyLbl:SetWidth(580)
    end
    self.emptyLbl:SetShown(y == 0)
    self.scroll.content:SetSize(600, math.max(y, 20))
    if self.scroll.UpdateThumb then self.scroll:UpdateThumb() end
end

function BA:Toggle()
    self:Create()
    if self.frame:IsShown() then self.frame:Hide() else
        self.frame:SetScale(ns.UI:Scale())
        self.frame:Show()
    end
end

ns:On("GROUP_ROSTER_UPDATE", function()
    if BA.frame and BA.frame:IsShown() then
        if BA.pending then return end
        BA.pending = true
        C_Timer.After(0.5, function() BA.pending = nil BA:Refresh() end)
    end
end)
