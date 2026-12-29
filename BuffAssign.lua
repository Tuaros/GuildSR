-- GuildSR - Buff assignments: kto dáva ktorý buff (paladin blessing + aura, shaman totemy,
-- warlock curse, sunder, Fortitude / Mark of the Wild / Intellect po skupinách).
-- Samostatné okno (Groups záložka, raid control panel alebo /gsr assign). Announce pošle prehľad do raid chatu.
-- S vybraným raidom sú priradenia uložené v raide (raid.assign, op "assign") a vidí ich celá guilda;
-- meniť ich môže ten, kto mení plán skupín. Bez raidu (napr. PUG) sú uložené lokálne (GuildSRDB.ui.assign).
local ADDON, ns = ...

local BA = {}
ns.BuffAssign = BA

local NONE = "-"
BA.OPT = {
    bless = { "Kings", "Wisdom", "Might", "Salvation", "Light", "Sanctuary" },
    judge = { "Wisdom", "Light", "Crusader", "Justice" },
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
    DRUID = { { "Mark of the Wild", true }, { "Faerie Fire" }, { "Innervate", false, true } },
    WARLOCK = { { "Curse of the Elements" }, { "Curse of Recklessness" }, { "Curse of Shadow" }, { "Curse of Weakness" }, { "Curse of Tongues" }, { "Curse of Doom" } },
    WARRIOR = { { "Sunder Armor" }, { "Demoralizing Shout" }, { "Thunder Clap" } },
}
-- buff = rozdeľuje sa po skupinách; target = dáva sa jednému hráčovi (Innervate)
local BUFF_TASK, TARGET_TASK = {}, {}
for _, list in pairs(BA.TASKS) do for _, t in ipairs(list) do
    if t[2] then BUFF_TASK[t[1]] = true end
    if t[3] then TARGET_TASK[t[1]] = true end
end end
-- komu dať Innervate: najprv healeri, potom ostatní s manou
local MANA_CLASS = { PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true, MAGE = true, WARLOCK = true, HUNTER = true }
local function TargetOptions(players, self)
    local heal, other = {}, {}
    for _, q in ipairs(players or {}) do
        if MANA_CLASS[q.class] then
            if q.role == "HEAL" then heal[#heal + 1] = q.name else other[#other + 1] = q.name end
        end
    end
    table.sort(heal) table.sort(other)
    for _, n in ipairs(other) do heal[#heal + 1] = n end
    return heal
end

local function val(x) return x and x ~= NONE and x ~= "" end

local function DB()
    GuildSRDB.ui.assign = type(GuildSRDB.ui.assign) == "table" and GuildSRDB.ui.assign or {}
    return GuildSRDB.ui.assign
end

-- raid z Groups záložky (vybraný, nezatvorený)
-- Raid, ku ktorému sa priradenia ukladajú. nil = aktuálna skupina z hry (raid alebo party),
-- priradenia sa vtedy ukladajú len lokálne. Aktuálnu skupinu okno berie aj samo, keď je vybraný
-- raid zatvorený a hráč je v skupine.
function BA:SelectedRaid()
    local UI = ns.UI
    if not UI then return nil end
    if not UI.selectedRaid and UI.EnsureSelectedRaid then pcall(UI.EnsureSelectedRaid, UI) end
    local r = UI.GBRaid and UI:GBRaid() or nil
    if type(r) ~= "table" or r.pug then return nil end -- PUG nie je guild raid
    return r
end
function BA:Raid()
    if self.useGroup then return nil end
    local r = self:SelectedRaid()
    if r and r.status == "closed" and IsInGroup and IsInGroup() then return nil end
    return r
end
function BA:CanEdit()
    local r = self:Raid()
    if not r then return true end
    return r.status ~= "closed" and ns:CanManage(r) and true or false
end
-- priradenia, ktoré okno ukazuje: rozpracovaná kópia raid.assign, bez raidu lokálne
-- každý raid má vlastnú rozpracovanú kópiu: zmena vybraného raidu ju nezahodí
function BA:Store()
    local r = self:Raid()
    if not r then return DB(), nil end
    self.drafts = self.drafts or {}
    local d = self.drafts[r.id]
    if not d or (not d.dirty and d.t ~= r.assignT) then
        d = { raidId = r.id, map = ns.DeepCopy(type(r.assign) == "table" and r.assign or {}), t = r.assignT, dirty = false }
        self.drafts[r.id] = d
    end
    return d.map, d
end
local EMPTY = setmetatable({}, { __newindex = function() end })
-- na čítanie: nevytvára prázdne záznamy
function BA:Peek(name)
    local m = self:Store()
    return type(m[name]) == "table" and m[name] or EMPTY
end
function BA:Get(name)
    local m = self:Store()
    m[name] = type(m[name]) == "table" and m[name] or {}
    return m[name]
end
function BA:Touch(d)
    if not d then d = select(2, self:Store()) end
    if d then d.dirty = true end
end
function BA:Save()
    local r = self:Raid()
    local m, d = self:Store()
    if not r or not d then return end
    if self.shownId ~= r.id then self:Refresh() return end -- okno ešte ukazovalo iný raid
    local out = {}
    for n, e in pairs(m) do
        local t = {}
        for k, v in pairs(e) do if val(v) then t[k] = v end end
        if next(t) then out[n] = t end
    end
    if ns:DoOp({ op = "assign", id = r.id, map = out }) then
        d.dirty, d.t = false, r.assignT
        ns:Print("Buff assignments saved and shared with the guild.")
    end
    self:Refresh()
end
function BA:Revert()
    local r = self:Raid()
    if r and self.drafts then self.drafts[r.id] = nil end
    self:Refresh()
end

-- "Blessing of Kings, Devotion Aura, Judgement of Wisdom" (pre správu hráčovi)
function BA:Summary(e)
    if type(e) ~= "table" then return "" end
    local t = {}
    if val(e.bless) then t[#t + 1] = "Blessing of " .. e.bless end
    if val(e.aura) then t[#t + 1] = e.aura .. " Aura" end
    if val(e.judge) then t[#t + 1] = "Judgement of " .. (e.judge == "Crusader" and "the Crusader" or e.judge) end
    for _, k in ipairs({ "earth", "air", "water", "fire" }) do
        if val(e[k]) then t[#t + 1] = e[k] .. " Totem" end
    end
    if val(e.task) then
        local gr = (BUFF_TASK[e.task] and val(e.groups) and e.groups ~= "All") and (" (groups " .. e.groups .. ")") or ""
        if TARGET_TASK[e.task] and val(e.target) then gr = " on " .. e.target end
        t[#t + 1] = e.task .. gr
    end
    return table.concat(t, ", ")
end

---------------------------------------------------------------------------
-- Hráči: herný raid (skupiny z hry), inak plán skupín vybraného raidu
---------------------------------------------------------------------------
function BA:Players()
    local G = ns.Groups
    local raid = self:Raid()
    local inRaid = IsInRaid and IsInRaid()
    -- mimo raidu: skupiny z plánu tohto raidu (rozpracovaný plán v Groups záložke má prednosť)
    local plan
    if not inRaid and raid then
        local d = ns.UI and ns.UI.gbDraft
        plan = (d and d.raidId == raid.id and type(d.map) == "table" and next(d.map)) and d.map
            or (type(raid.groups) == "table" and raid.groups) or nil
    elseif not inRaid then
        plan = G and G.CurrentPlan and G:CurrentPlan() or nil
    end
    local out = {}
    -- party (nie raid) bez naplánovaného raidu: hráči z partie, všetci v skupine 1
    if not raid and not inRaid then
        if not (IsInGroup and IsInGroup()) then return out, false end
        local S = ns.Signups
        for i = 0, 4 do
            local unit = i == 0 and "player" or ("party" .. i)
            if UnitExists(unit) then
                local name = ns.Short(UnitName(unit))
                local _, cls = UnitClass(unit)
                if name and cls and not ns.IsSecret(name) and not ns.IsSecret(cls) then
                    local poll = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
                    local role = (poll == "TANK" and "TANK") or (poll == "HEALER" and "HEAL") or (S and S:DefaultRole(cls)) or "MDPS"
                    out[#out + 1] = { name = name, class = cls, role = role, group = 1 }
                end
            end
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out, false
    end
    for _, p in ipairs(G and G:Players(raid) or {}) do
        local grp = p.sub
        if not inRaid and type(plan) == "table" then
            for n, g in pairs(plan) do if ns.SameName(n, p.name) then grp = tonumber(g) end end
        end
        local role = p.role
        if p.raidIndex and GetRaidRosterInfo and select(10, GetRaidRosterInfo(p.raidIndex)) == "MAINTANK" then role = "TANK" end
        local bench = not inRaid and p.status == "bench"
        if (not inRaid or p.inRaid) and p.class and not bench then
            out[#out + 1] = { name = p.name, class = p.class, role = role, spec = p.spec, group = grp }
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
        elseif BA.TASKS[p.class] and p.class ~= "WARRIOR" then other[#other + 1] = p end
    end
    -- warriori: tanky (rola alebo main tank v raide); keď nikto nie je označený, všetci
    local war, tanks = {}, {}
    for _, p in ipairs(players) do
        if p.class == "WARRIOR" then
            war[#war + 1] = p
            if p.role == "TANK" then tanks[#tanks + 1] = p end
        end
    end
    for _, p in ipairs(#tanks > 0 and tanks or war) do other[#other + 1] = p end
    return pal, sham, other
end

---------------------------------------------------------------------------
-- Automatické rozdelenie
---------------------------------------------------------------------------
function BA:Auto()
    local players = self:Players()
    if #players == 0 then ns:Print("No players to assign - sign-ups or a game raid are needed.", "important") return end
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
    -- paladini: blessing v poradí dôležitosti, aura podľa skupiny,
    -- judgement (Wisdom, Light, Crusader) najprv paladini, ktorí neliečia
    local judgers = {}
    for _, p in ipairs(pal) do if p.role ~= "HEAL" then judgers[#judgers + 1] = p end end
    for _, p in ipairs(pal) do if p.role == "HEAL" then judgers[#judgers + 1] = p end end
    for i, p in ipairs(judgers) do self:Get(p.name).judge = BA.OPT.judge[i] and i <= 3 and BA.OPT.judge[i] or NONE end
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
            -- viac bufferov ako skupín: zvyšní nedostanú nič (inak by to vyzeralo ako "all")
            if val(parts[i]) then a.task, a.groups = task, parts[i] else a.task, a.groups = NONE, nil end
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
    for _, p in ipairs(other) do
        local a = self:Get(p.name)
        if not TARGET_TASK[a.task or ""] then a.target = nil end
    end
    self:Touch()
end

---------------------------------------------------------------------------
-- Announce do raid chatu (hráči bez addonu to vidia tiež)
---------------------------------------------------------------------------
function BA:Lines()
    local players = self:Players()
    local pal, sham, other = self:Rows(players)
    local lines = {}
    local function g(p) return p.group and (" (G" .. p.group .. ")") or "" end
    local t = {}
    for _, p in ipairs(pal) do local a = self:Peek(p.name) if val(a.bless) then t[#t + 1] = a.bless .. " - " .. p.name end end
    if #t > 0 then lines[#lines + 1] = { "Blessings: ", t } end
    t = {}
    for _, p in ipairs(pal) do local a = self:Peek(p.name) if val(a.aura) then t[#t + 1] = p.name .. g(p) .. " " .. a.aura end end
    if #t > 0 then lines[#lines + 1] = { "Auras: ", t } end
    t = {}
    for _, p in ipairs(pal) do local a = self:Peek(p.name) if val(a.judge) then t[#t + 1] = a.judge .. " - " .. p.name end end
    if #t > 0 then lines[#lines + 1] = { "Judgements: ", t } end
    t = {}
    for _, p in ipairs(sham) do
        local a, tot = self:Peek(p.name), {}
        for _, k in ipairs({ "earth", "air", "water", "fire" }) do if val(a[k]) then tot[#tot + 1] = a[k] end end
        if #tot > 0 then t[#t + 1] = p.name .. g(p) .. ": " .. table.concat(tot, " / ") end
    end
    if #t > 0 then lines[#lines + 1] = { "Totems: ", t, "; " } end
    local cur, deb, buffs = {}, {}, {}
    for _, p in ipairs(other) do
        local a = self:Peek(p.name)
        if val(a.task) then
            if a.task:match("^Curse of") then cur[#cur + 1] = a.task:gsub("^Curse of ", ""):gsub("^the ", "") .. " - " .. p.name
            elseif BUFF_TASK[a.task] then
                local gr = a.groups or "All"
                if gr ~= NONE then
                    buffs[#buffs + 1] = a.task .. " " .. (gr == "All" and "all" or ("G" .. gr)) .. " - " .. p.name
                end
            elseif TARGET_TASK[a.task] then
                deb[#deb + 1] = a.task .. (val(a.target) and (" on " .. a.target) or "") .. " - " .. p.name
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

local function Send(msg, ch)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if send then pcall(send, msg, ch) end
end
function BA:Announce()
    if self.lastAnnounce and GetTime() - self.lastAnnounce < 8 then
        ns:Print("Just announced - wait a few seconds.", "important")
        return
    end
    local lines = self:Lines()
    if #lines == 0 then ns:Print("Nothing assigned yet - press Auto or pick the buffs first.", "important") return end
    local ch = (IsInRaid and IsInRaid()) and "RAID" or ((IsInGroup and IsInGroup()) and "PARTY") or nil
    if not ch then
        ns:Print("You are not in a group - the assignments are shown only to you:", "important")
        for _, l in ipairs(lines) do ns:Chat(l) end
        return
    end
    self.lastAnnounce = GetTime()
    for i, l in ipairs(lines) do
        C_Timer.After((i - 1) * 0.3, function() Send("[GSR] " .. l, ch) end)
    end
end

---------------------------------------------------------------------------
-- Okno
---------------------------------------------------------------------------
local ROW_H = 26
local COLS = {
    pal = { { "bless", "Blessing", 130 }, { "aura", "Aura", 130 }, { "judge", "Judgement", 110 } },
    sham = { { "earth", "Earth", 106 }, { "air", "Air", 106 }, { "water", "Water", 106 }, { "fire", "Fire", 106 } },
    other = { { "task", "Task", 170 }, { "groups", "Groups / target", 150 } },
}
local TIPS = {
    pal = "Blessing: the Greater Blessing this paladin keeps on everyone. Aura: the aura in their own group. Judgement: the judgement this paladin keeps on the boss (Wisdom, Light, Crusader).",
    sham = "Totems reach the shaman's group. Windfury, Grace of Air and Strength of Earth reach the whole raid on WoW Forever, so one shaman per totem is enough.",
    other = "Groups: which groups this player buffs (Fortitude, Mark of the Wild, Arcane Intellect...). For Innervate: who gets it (healers first).",
}

function BA:Create()
    if self.frame then return end
    local UI = ns.UI
    local W, C = UI.W, UI.W.C
    local f = W.Window("GuildSRBuffAssignFrame", 640, 560, "BUFF ASSIGNMENTS")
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
        local m = BA:Store()
        for _, p in ipairs(BA:Players()) do m[p.name] = nil end
        BA:Touch()
        BA:Refresh()
    end, "danger")
    f.clear:SetPoint("LEFT", f.ann, "RIGHT", 6, 0)
    W.Tip(f.clear, "Clear", "Removes the assignments of the players listed here.")
    f.save = W.Btn(f, "Save & share", 120, function() BA:Save() end, "primary")
    f.save:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -50)
    W.Tip(f.save, "Save & share", "Saves the assignments with this raid and sends them to the guild. Everyone sees them here (Buffs button in the Groups tab), and each paladin, shaman and buffer gets a message with their own buffs.")
    f.revert = W.Btn(f, "Revert", 70, function() BA:Revert() end)
    f.revert:SetPoint("RIGHT", f.save, "LEFT", -6, 0)
    W.Tip(f.revert, "Revert", "Throws away your unsaved changes.")
    -- prepínač: naplánovaný raid / aktuálna skupina z hry
    f.src = W.Btn(f, "", 200, function(btn)
        local r = BA:SelectedRaid()
        local entries = {}
        if r and r.status ~= "closed" then
            entries[#entries + 1] = { text = "Raid: " .. ns.Loot:InstanceName(r.instance) .. " " .. date("%d.%m.", r.date or 0),
                checked = not BA.useGroup, fn = function() BA.useGroup = nil BA:Refresh() end }
        end
        entries[#entries + 1] = { text = "Current group (raid or party now)", checked = BA:Raid() == nil,
            fn = function() BA.useGroup = true BA:Refresh() end }
        ns.UI:ShowMenu(btn, entries)
    end, nil, 20)
    f.src:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -26)
    W.Tip(f.src, "Raid or current group", "Raid: the assignments are saved with the planned raid and everyone sees them (Save & share).\n\nCurrent group: for the raid or party you are in right now, with no planned raid. The assignments stay only on this computer - use Announce so the group knows.")
    f.sub:SetPoint("RIGHT", f.src, "LEFT", -8, 0)
    f.sub:SetJustifyH("LEFT")
    f.status = W.Label(f, "", "GameFontHighlightSmall")
    f.status:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -82)
    f.status:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    f.status:SetJustifyH("LEFT")

    local sc = W.Scroll(f)
    sc:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -104)
    sc:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
    self.scroll = sc
    self.rows, self.heads = {}, {}
    f:SetScript("OnShow", function() BA:Refresh() end)
    -- iný raid vybraný v hlavnom okne -> prekresliť (rozpracované zmeny ostanú pri svojom raide)
    local acc = 0
    f:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.5 then return end
        acc = 0
        local r = BA:Raid()
        if (r and r.id or nil) ~= BA.shownId then BA:Refresh() end
    end)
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
        r.name:SetWidth(108)
        r.grp = W.Label(r, "", "GameFontHighlightSmall", W.C.muted)
        r.grp:SetPoint("LEFT", r, "LEFT", 138, 0)
        r.btns = {}
        for j = 1, 4 do
            local b = W.Btn(r, "", 110, nil, nil, 22)
            r.btns[j] = b
        end
        self.rows[i] = r
    end
    return r
end

local function OptionsFor(col, p, a, players)
    if col == "groups" and TARGET_TASK[a.task or ""] then return TargetOptions(players, p.name) end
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
    local raid = self:Raid()
    local edit = self:CanEdit()
    local _, d = self:Store()
    local H = W.HEX
    if type(f.title) == "table" then f.title:SetText("BUFF ASSIGNMENTS" .. (raid and ("  ·  " .. ns.Loot:InstanceName(raid.instance) .. " " .. date("%d.%m.", raid.date or 0)) or "")) end
    f.sub:SetText(inRaid and "Players and groups from your game raid." or (raid and "Not in a raid: players from the signups of this raid, groups from its plan." or "Players from your party."))
    for _, b in ipairs({ f.auto, f.ann, f.clear }) do b:SetShown(edit) end
    f.save:SetShown(edit and raid ~= nil)
    f.revert:SetShown(edit and raid ~= nil)
    f.save:SetEnabled(d and d.dirty or false)
    f.revert:SetEnabled(d and d.dirty or false)
    local st
    f.src:SetText(raid and ("Raid: " .. ns.Loot:InstanceName(raid.instance) .. " " .. date("%d.%m.", raid.date or 0)) or "Current group")
    if not raid then st = H.muted .. "Current group: the assignments are kept only on this computer - use Announce so everyone knows.|r"
    elseif d and d.dirty then st = H.yellow .. "Unsaved changes - press Save & share so everyone sees them.|r"
    elseif raid.assignT then st = H.green .. "Saved and shared.|r"
    else st = H.muted .. "Nothing assigned for this raid yet." .. (edit and " Press Auto, or click a cell." or "") .. "|r" end
    if raid and raid.status == "closed" then st = H.muted .. "This raid is closed - the assignments can only be looked at.|r"
    elseif raid and not edit then st = st .. H.muted .. "  Only the data owner (or the officer running this raid) can change them.|r" end
    local mine = self:Summary(raid and type(raid.assign) == "table" and raid.assign[ns.PlayerName()] or nil)
    if mine ~= "" then st = st .. "\n" .. H.yellow .. "Your buffs: " .. mine .. "|r" end
    f.status:SetText(st)
    -- čo okno práve ukazuje: kliknutie aj Save sa týkajú tohto (nie raidu vybraného medzitým)
    local shownMap, shownDraft = self:Store()
    self.shownId = raid and raid.id or nil
    local shownId = self.shownId
    local function Entry(name)
        if shownId and (not self.drafts or self.drafts[shownId] ~= shownDraft) then return nil end
        shownMap[name] = type(shownMap[name]) == "table" and shownMap[name] or {}
        return shownMap[name]
    end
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
        local x = 166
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
            local a = self:Peek(p.name)
            local bx = 166
            for j = 1, 4 do
                local c, b = COLS[key][j], r.btns[j]
                b:ClearAllPoints()
                if c then
                    local opts = OptionsFor(c[1], p, a, players)
                    -- druhý stĺpec "ostatných": pri Innervate cieľ (target), inak skupiny
                    local key = (c[1] == "groups" and TARGET_TASK[a.task or ""]) and "target" or c[1]
                    b:SetWidth(c[3])
                    b:SetPoint("LEFT", r, "LEFT", bx, 0)
                    bx = bx + c[3] + 4
                    local v = a[key]
                    b:SetText(val(v) and v or (opts and "-" or ""))
                    b:SetEnabled(edit and opts ~= nil)
                    b:SetScript("OnClick", function(btn)
                        local function set(o)
                            local e = Entry(p.name)
                            if not e then BA:Refresh() return end -- dáta sa medzitým zmenili
                            e[key] = o
                            if c[1] == "task" and not TARGET_TASK[o] then e.target = nil end
                            if c[1] == "task" and not BUFF_TASK[o] then e.groups = nil end
                            if c[1] == "task" and BUFF_TASK[o] and not val(e.groups) then e.groups = "All" end
                            BA:Touch(shownDraft)
                            BA:Refresh()
                        end
                        local entries = { { text = "-", checked = not val(a[key]), fn = function() set(NONE) end } }
                        for _, o in ipairs(opts or {}) do
                            entries[#entries + 1] = { text = o, checked = a[key] == o, fn = function() set(o) end }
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

local function RefreshSoon()
    if BA.frame and BA.frame:IsShown() then
        if BA.pending then return end
        BA.pending = true
        C_Timer.After(0.5, function() BA.pending = nil pcall(BA.Refresh, BA) end)
    end
end
ns:On("GROUP_ROSTER_UPDATE", RefreshSoon)
ns:On("GSR_STATE_CHANGED", RefreshSoon)
