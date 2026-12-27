-- GuildSR - prihlasovanie na raidy (signups)
-- Hráč sa prihlási na naplánovaný raid s rolou a spekom (alebo Tentative / Bench / Can't come).
-- Poradie prihlásenia sa pamätá (čas zo servera), aby bolo vidieť, kto sa prihlásil prvý.
-- Signupy sa synchronizujú v guilde ako ostatné operácie; prepoja sa s dochádzkou a herným kalendárom.
local ADDON, ns = ...

local S = {}
ns.Signups = S

S.ROLES = { "TANK", "HEAL", "MDPS", "RDPS" }
S.ROLE_NAME = { TANK = "Tank", HEAL = "Healer", MDPS = "Melee DPS", RDPS = "Ranged DPS" }
S.STATUS_NAME = { signed = "Signed up", tentative = "Tentative", bench = "Bench OK", absent = "Can't come" }
local VALID_STATUS = { signed = true, tentative = true, bench = true, absent = true }
local VALID_ROLE = { TANK = true, HEAL = true, MDPS = true, RDPS = true }

-- Speky podľa povolania (ikonka + predvolená rola)
local I = "Interface\\Icons\\"
S.SPECS = {
    WARRIOR = { { "Arms", "MDPS", "Ability_Warrior_SavageBlow" }, { "Fury", "MDPS", "Ability_Warrior_InnerRage" }, { "Protection", "TANK", "Ability_Warrior_DefensiveStance" } },
    PALADIN = { { "Holy", "HEAL", "Spell_Holy_HolyBolt" }, { "Protection", "TANK", "Spell_Holy_DevotionAura" }, { "Retribution", "MDPS", "Spell_Holy_AuraOfLight" } },
    HUNTER  = { { "Beast Mastery", "RDPS", "Ability_Hunter_BeastTaming" }, { "Marksmanship", "RDPS", "Ability_Marksmanship" }, { "Survival", "RDPS", "Ability_Hunter_SwiftStrike" } },
    ROGUE   = { { "Assassination", "MDPS", "Ability_Rogue_Eviscerate" }, { "Combat", "MDPS", "Ability_BackStab" }, { "Subtlety", "MDPS", "Ability_Stealth" } },
    PRIEST  = { { "Discipline", "HEAL", "Spell_Holy_WordFortitude" }, { "Holy", "HEAL", "Spell_Holy_GreaterHeal" }, { "Shadow", "RDPS", "Spell_Shadow_ShadowWordPain" } },
    SHAMAN  = { { "Elemental", "RDPS", "Spell_Nature_Lightning" }, { "Enhancement", "MDPS", "Spell_Nature_LightningShield" }, { "Restoration", "HEAL", "Spell_Nature_MagicImmunity" } },
    MAGE    = { { "Arcane", "RDPS", "Spell_Holy_MagicalSentry" }, { "Fire", "RDPS", "Spell_Fire_FireBolt02" }, { "Frost", "RDPS", "Spell_Frost_FrostBolt02" } },
    WARLOCK = { { "Affliction", "RDPS", "Spell_Shadow_DeathCoil" }, { "Demonology", "RDPS", "Spell_Shadow_Metamorphosis" }, { "Destruction", "RDPS", "Spell_Shadow_RainOfFire" } },
    DRUID   = { { "Balance", "RDPS", "Spell_Nature_StarFall" }, { "Feral (cat)", "MDPS", "Ability_Druid_CatForm" }, { "Feral (bear)", "TANK", "Ability_Racial_BearForm" }, { "Restoration", "HEAL", "Spell_Nature_HealingTouch" } },
}
local CLASS_ROLE = { WARRIOR = "MDPS", PALADIN = "HEAL", HUNTER = "RDPS", ROGUE = "MDPS", PRIEST = "HEAL", SHAMAN = "HEAL", MAGE = "RDPS", WARLOCK = "RDPS", DRUID = "HEAL" }

function S:SpecInfo(class, spec)
    for _, s in ipairs(self.SPECS[class or ""] or {}) do
        if s[1] == spec then return { name = s[1], role = s[2], icon = I .. s[3] } end
    end
    return nil
end

function S:DefaultRole(class)
    return CLASS_ROLE[class or ""] or "MDPS"
end

local function MyClass()
    local _, cls = UnitClass("player")
    return cls
end
S.MyClass = MyClass

-- Posledný použitý spek (pre jedno-klikové prihlásenie)
function S:MySpec()
    local cdb = ns:CharDB()
    if cdb.signupSpec then return cdb.signupSpec end
    -- skúsiť zistiť zo hry (ak klient pozná speky)
    local cls = MyClass()
    local ok, idx = pcall(function() return GetSpecialization and GetSpecialization() end)
    if ok and idx and self.SPECS[cls] and self.SPECS[cls][idx] then return self.SPECS[cls][idx][1] end
    return self.SPECS[cls] and self.SPECS[cls][1][1] or nil
end

function S:SetMySpec(spec)
    ns:CharDB().signupSpec = spec
end

-- Raidy, na ktoré sa dá prihlásiť (nie uzavreté), od najbližšieho
-- Najbližší raid, na ktorý sa dá prihlásiť (nie starý nezatvorený raid z minulosti)
function S:Next(list)
    list = list or self:Upcoming()
    local now = ns.Now()
    for _, r in ipairs(list) do
        if (ns.RaidDate(r) or 0) >= now - 12 * 3600 then return r end
    end
    return list[1]
end

function S:Upcoming()
    local out = {}
    for _, r in ipairs(ns:AllRaids()) do
        if r.status ~= "closed" then table.insert(out, r) end
    end
    table.sort(out, function(a, b) return ns.RaidDate(a) < ns.RaidDate(b) end)
    return out
end

-- Zoznam prihlásených s poradím (#1 = prvý prihlásený)
function S:List(raid)
    local list = {}
    for name, su in pairs(raid and raid.signups or {}) do
        table.insert(list, { name = name, su = su })
    end
    table.sort(list, function(a, b)
        local ta, tb = a.su.t or 0, b.su.t or 0
        if ta ~= tb then return ta < tb end
        return a.name < b.name
    end)
    local n = 0
    for _, e in ipairs(list) do
        if e.su.status ~= "absent" then n = n + 1 e.order = n end
    end
    return list
end

-- Prihlásiť sa (seba alebo, pre officera, iného hráča)
function S:Set(raid, name, status, role, spec, note, class)
    if not raid then return end
    local me = ns.PlayerName()
    name = name or me
    if name == me then
        class = class or MyClass()
        if spec then self:SetMySpec(spec) end
    else
        local r = ns.roster[name]
        class = class or (r and r.class)
    end
    if status and status ~= "absent" and not role then
        local info = self:SpecInfo(class, spec)
        role = info and info.role or (raid.signups and raid.signups[name] and raid.signups[name].role) or self:DefaultRole(class)
    end
    local t = ns.Now()
    local op = { op = "signup", id = raid.id, name = name, status = status, role = role, spec = spec,
        class = class, note = note, t = t, u = t }
    local ok = ns:DoOp(op)
    -- vlastný signup si zapamätám, aby sa dal poslať znova (officer bol offline / nikto ho nezachytil)
    if ok and name == me then
        local mine = ns:CharDB()
        mine.mySignups = mine.mySignups or {}
        local su = raid.signups and raid.signups[me]
        mine.mySignups[raid.id] = su and { status = su.status, role = su.role, spec = su.spec, class = su.class, note = su.note, t = su.t, at = t, uid = op.uid } or nil
    end
    return ok
end

-- Pošle znova moje signupy, ktoré officeri ešte nemusia mať (po prihlásení officera, po synchronizácii)
-- view: raidy z dát officera (po synchronizácii) - posielať iba to, čo v nich chýba
function S:ResendMine(view)
    local mine = ns:CharDB().mySignups
    if not mine then return end
    local me = ns.PlayerName()
    local onlyMissing = view ~= nil
    for raidId, su in pairs(mine) do
        local r = ns:GetRaid(raidId)
        if view and r then
            local vr = type(view[raidId]) == "table" and view[raidId] or {}
            r = { status = r.status, signups = type(vr.signups) == "table" and vr.signups or {},
                suDel = type(vr.suDel) == "table" and vr.suDel or {} }
        end
        if not r or r.status == "closed" then
            mine[raidId] = nil
        elseif r.signups and r.signups[me] and r.signups[me].by and not ns.SameName(r.signups[me].by, me)
            and (tonumber(r.signups[me].u) or 0) > (tonumber(su.at) or 0) then
            mine[raidId] = nil -- officer ma neskôr prihlásil inak, jeho verzia platí
        elseif r.suDel and r.suDel[me] and r.suDel[me] >= (su.at or su.t or 0) then
            mine[raidId] = nil -- signup bol odstránený neskôr
        elseif su.acked and not onlyMissing then
            -- officer ho potvrdil, netreba posielať
        elseif onlyMissing and r.signups and r.signups[me] and r.signups[me].status == su.status
            and r.signups[me].role == su.role and r.signups[me].spec == su.spec then
            su.acked = true -- dáta od officera ho už majú
        else
            local op = { op = "signup", id = raidId, name = me, status = su.status, role = su.role, spec = su.spec,
                class = su.class, note = su.note, t = su.t, u = su.at }
            if ns:DoOp(op) then su.uid = op.uid end
        end
    end
end

---------------------------------------------------------------------------
-- Operácia (overí ju každý addon v guilde)
---------------------------------------------------------------------------
function ns.Ops.signup(st, op, sender)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is closed" end
    local name = ns.Short(op.name) or sender
    if not ns:IsSource(sender) then
        if name ~= sender and not ns.SameName(name, sender) then
            return false, "you can only change your own signup"
        end
        name = sender
    end
    r.signups = r.signups or {}
    r.suDel = r.suDel or {}
    if op.status == nil then
        r.signups[name] = nil
        r.suDel[name] = math.min(ns.Now() + 300, tonumber(op.u) or ns.Now()) -- záznam o odstránení, aby ho synchronizácia nevrátila
        if ns.SameName(name, ns.PlayerName()) and not ns.SameName(sender, name) then
            local mine = ns:CharDB().mySignups
            if mine then mine[op.id] = nil end
        end
        return true
    end
    if not VALID_STATUS[op.status] then return false, "bad signup status" end
    if op.role ~= nil and not VALID_ROLE[op.role] then return false, "bad role" end
    local cur = r.signups[name]
    -- staršia verzia od hráča (poslaná znova) nesmie prepísať novšiu zmenu od officera
    if not ns:IsSource(sender) and cur and cur.by and not ns.SameName(cur.by, name)
        and (tonumber(cur.u) or 0) > (tonumber(op.u) or math.huge) then
        return false, "stale"
    end
    if not ns:IsSource(sender) and r.suDel[name] and r.suDel[name] > (tonumber(op.u) or math.huge) then
        return false, "stale"
    end
    -- čas prihlásenia (poradie): nie skôr ako vznikol raid, nie v budúcnosti
    local now = ns.Now()
    -- u = čas zmeny u odosielateľa (rovnaký pre všetkých príjemcov)
    local u = math.min(now + 300, tonumber(op.u) or tonumber(op.t) or ns.OpNow())
    local t = tonumber(op.t) or u
    t = math.min(u, math.max(t, tonumber(r.created) or 0))
    -- hráč si nesmie dať skoršie poradie: najviac 3 h pred svojou zmenou
    if not ns:IsSource(sender) then
        -- u nesmie byť ľubovoľne staré: najviac 24 h pred odoslaním (čas z id zmeny, rovnaký u všetkých)
        local ot = ns.opTime
        if ot then u = math.max(math.min(u, ot), ot - 86400) end
        t = math.max(math.min(t, u), u - 3 * 3600)
    end
    -- poradie sa nemení pri zmene roly / speku; nové poradie iba keď sa hráč znova prihlási po "Can't come"
    if cur and cur.t and cur.status ~= "absent" and op.status ~= "absent" then t = cur.t end
    r.signups[name] = {
        status = op.status,
        role = op.role or (cur and cur.role),
        spec = type(op.spec) == "string" and op.spec:sub(1, 30) or (cur and cur.spec),
        class = type(op.class) == "string" and op.class:sub(1, 20) or (cur and cur.class),
        note = type(op.note) == "string" and op.note:sub(1, 80) or nil,
        t = t, by = sender, u = u,
    }
    r.suDel[name] = nil
    -- officer mi zmenil signup -> moju starú verziu už neposielať znova
    if ns.SameName(name, ns.PlayerName()) and not ns.SameName(sender, name) then
        local mine = ns:CharDB().mySignups
        if mine then mine[op.id] = nil end
    end
    return true
end

-- Krátky odtlačok signupov (počet + posledná zmena) pre každý otvorený raid
function S:Digest()
    local out = {}
    for _, r in ipairs(self:Upcoming()) do
        local n, last = 0, 0
        for _, su in pairs(r.signups or {}) do
            n = n + 1
            last = math.max(last, tonumber(su.u) or 0)
        end
        for _, u in pairs(r.suDel or {}) do last = math.max(last, tonumber(u) or 0) end
        if n > 0 or last > 0 then out[r.id] = n .. ":" .. last end
    end
    return out
end

-- Zlúčenie signupov od officera (SUSYNC). Novší záznam (u) vyhráva, chýbajúce sa doplnia,
-- odstránené (d) sa odstránia, ak je odstránenie novšie ako signup.
-- Zlúčenie signupov jedného raidu (list = signupy, dels = záznamy o odstránení)
function S.MergeRaid(r, list, dels)
    local changed = false
    r.signups = type(r.signups) == "table" and r.signups or {}
    r.suDel = type(r.suDel) == "table" and r.suDel or {}
    for rawName, du in pairs(dels or {}) do
        local name, du2 = type(rawName) == "string" and ns.Short(rawName), tonumber(du)
        if name and du2 then
            local cur = r.signups[name]
            if cur and (tonumber(cur.u) or 0) < du2 then r.signups[name] = nil changed = true end
            if not r.signups[name] and (r.suDel[name] or 0) < du2 then r.suDel[name] = du2 end
        end
    end
    for rawName, su in pairs(list or {}) do
        local name = type(rawName) == "string" and ns.Short(rawName)
        if name and type(su) == "table" and VALID_STATUS[su.status]
            and (su.role == nil or VALID_ROLE[su.role]) then
            local cur, u = r.signups[name], tonumber(su.u) or 0
            local deleted = r.suDel[name] and r.suDel[name] >= u
            if not deleted and (not cur or u > (tonumber(cur.u) or 0)) then
                r.signups[name] = {
                    status = su.status, role = su.role,
                    spec = type(su.spec) == "string" and su.spec:sub(1, 30) or nil,
                    class = type(su.class) == "string" and su.class:sub(1, 20) or nil,
                    note = type(su.note) == "string" and su.note:sub(1, 80) or nil,
                    t = tonumber(su.t) or ns.Now(), by = type(su.by) == "string" and su.by or nil,
                    u = tonumber(su.u),
                }
                r.suDel[name] = nil
                changed = true
            end
        end
    end
    return changed
end

-- Zlúčenie signupov od officera (SUSYNC). Novší záznam (u) vyhráva, chýbajúce sa doplnia,
-- odstránené (d) sa odstránia, ak je odstránenie novšie ako signup.
function S:Merge(raids)
    local st, changed = ns:S(), false
    for id, data in pairs(raids) do
        local r = type(id) == "string" and st.raids[id]
        if r and r.status ~= "closed" and type(data) == "table" then
            local list, dels = data, nil
            if type(data.s) == "table" then list, dels = data.s, type(data.d) == "table" and data.d or nil end
            if S.MergeRaid(r, list, dels) then
                changed = true
                ns.MergeRaidNames(r)
                ns:InvalidateHash()
            end
        end
    end
    return changed
end

---------------------------------------------------------------------------
-- Signupy -> dochádzka (Can't come = Excused, Bench OK = Bench)
---------------------------------------------------------------------------
function S:ApplyToAttendance(raid)
    if not raid then return end
    local map, n = {}, 0
    for name, su in pairs(raid.signups or {}) do
        if not raid.attendance[name] then
            if su.status == "absent" then map[name] = "excused" n = n + 1
            elseif su.status == "bench" then map[name] = "bench" n = n + 1 end
        end
    end
    if n == 0 then ns:Print("Nothing to apply: everyone who said Can't come / Bench OK already has a status.", "important") return end
    if ns:DoOp({ op = "attendBulk", id = raid.id, map = map }) then
        ns:Print(string.format("Signups applied: %d players set to Excused / Bench. Players who signed up and have no status when the raid is closed get Bench - mark real no-shows as No-show.", n), "important")
    end
end

---------------------------------------------------------------------------
-- Text pre Discord
---------------------------------------------------------------------------
local ROLE_EMOJI = { TANK = ":shield:", HEAL = ":green_heart:", MDPS = ":crossed_swords:", RDPS = ":bow_and_arrow:" }

function S:DiscordText(raid)
    local lines = {}
    table.insert(lines, string.format("**%s** - %s", ns.Loot:InstanceName(raid.instance), date("%A %d.%m. %H:%M", ns.RaidDate(raid))))
    local list = self:List(raid)
    local byRole, absent, counts = {}, {}, { signed = 0, tentative = 0, bench = 0 }
    for _, e in ipairs(list) do
        if e.su.status == "absent" then
            table.insert(absent, e.name .. (e.su.note and (" (" .. e.su.note .. ")") or ""))
        else
            counts[e.su.status] = (counts[e.su.status] or 0) + 1
            local role = e.su.role or "MDPS"
            byRole[role] = byRole[role] or {}
            local extra = e.su.status == "tentative" and " *(tentative)*" or (e.su.status == "bench" and " *(bench)*" or "")
            table.insert(byRole[role], string.format("%d. %s%s%s", e.order, e.name, e.su.spec and (" - " .. e.su.spec) or "", extra))
        end
    end
    for _, role in ipairs(self.ROLES) do
        local l = byRole[role] or {}
        table.insert(lines, string.format("%s **%s (%d)**: %s", ROLE_EMOJI[role], self.ROLE_NAME[role], #l, #l > 0 and table.concat(l, ", ") or "-"))
    end
    if #absent > 0 then table.insert(lines, string.format(":x: **Can't come (%d)**: %s", #absent, table.concat(absent, ", "))) end
    table.insert(lines, string.format("Signed up: %d - Tentative: %d - Bench: %d", counts.signed, counts.tentative, counts.bench))
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Šepot: !signup tank | heal | melee | ranged | tentative | bench | no [dôvod]
---------------------------------------------------------------------------
local WORD_ROLE = { tank = "TANK", heal = "HEAL", healer = "HEAL", melee = "MDPS", mdps = "MDPS", ranged = "RDPS", range = "RDPS", rdps = "RDPS" }
local WORD_STATUS = { tentative = "tentative", maybe = "tentative", bench = "bench", no = "absent", absent = "absent", cant = "absent", ["can't"] = "absent", out = "absent" }

local rawFor = {}
local function Reply(target, msg) ns.SendWhisper("[GuildSR] " .. msg, rawFor[target] or target) end

function S:HandleWhisper(msg, sender)
    local rest = msg:match("^%s*![sS][iI][gG][nN][uU][pP]%s*(.-)%s*$") or msg:match("^%s*![sS][uU]%s+(.-)%s*$")
    if not rest then return end
    if not ns:IsSource() or ns.Pug:Active() then return end
    local raids = self:Upcoming()
    if #raids == 0 then Reply(sender, "there is no planned raid right now.") return end
    local word, after = rest:match("^(%S+)%s*(.-)$")
    word = (word or ""):lower()
    -- voliteľná inštancia: "!signup hyjal tank"
    local raid = self:Next(raids)
    for _, r in ipairs(raids) do
        local nm = ns.Loot:InstanceName(r.instance):lower()
        if word ~= "" and (nm:find(word, 1, true) or r.instance:lower() == word) then
            raid = r
            word, after = (after or ""):match("^(%S*)%s*(.-)$")
            word = (word or ""):lower()
            break
        end
    end
    local when = ns.Loot:InstanceName(raid.instance) .. " " .. date("%a %d.%m. %H:%M", ns.RaidDate(raid))
    if word == "" or word == "help" then
        Reply(sender, "Sign up: !signup tank / heal / melee / ranged, or !signup tentative / bench / no <reason>. Next raid: " .. when)
        return
    end
    local role, status = WORD_ROLE[word], WORD_STATUS[word]
    if not role and not status then Reply(sender, "unknown option \"" .. word .. "\". Use tank, heal, melee, ranged, tentative, bench or no.") return end
    local name = sender
    local r0 = ns.roster[name]
    if not r0 then Reply(sender, "only guild members can sign up.") return end
    local ok, err = ns:DoOp({ op = "signup", id = raid.id, name = name, status = status or "signed",
        role = role or (raid.signups and raid.signups[name] and raid.signups[name].role) or self:DefaultRole(r0 and r0.class),
        class = r0 and r0.class, note = status == "absent" and after ~= "" and after or nil, t = ns.Now(), u = ns.Now() })
    if not ok then Reply(sender, tostring(err)) return end
    local order
    for _, e in ipairs(self:List(raid)) do if e.name == name then order = e.order end end
    Reply(sender, string.format("%s: %s%s%s.", when, self.STATUS_NAME[status or "signed"],
        (status == nil or status == "tentative" or status == "bench") and (" as " .. self.ROLE_NAME[raid.signups[name].role]) or "",
        order and (" (#" .. order .. ")") or ""))
    ns:Print(name .. " signed up by whisper: " .. when .. " - " .. self.STATUS_NAME[status or "signed"])
end

ns:On("CHAT_MSG_WHISPER", function(msg, sender)
    if type(msg) ~= "string" or ns.IsSecret(msg) or ns.IsSecret(sender) then return end
    if not msg:find("^%s*![sS][iI][gG][nN][uU][pP]") and not msg:find("^%s*![sS][uU]%s") then return end
    local name = ns.Short(sender)
    if not name or name == ns.PlayerName() then return end
    if ns.IsForeign(sender) then return end -- iný realm: nie je to náš člen guildy
    rawFor[name] = sender
    S:HandleWhisper(msg, name)
end)

---------------------------------------------------------------------------
-- Herný kalendár (experimentálne - závisí od toho, čo Forever addonom dovolí)
---------------------------------------------------------------------------
local CAL_STATUS = { INVITED = 0, AVAILABLE = 1, DECLINED = 2, CONFIRMED = 3, OUT = 4, STANDBY = 5, SIGNEDUP = 6, NOT_SIGNEDUP = 7, TENTATIVE = 8 }
local FROM_CAL = { [1] = "signed", [3] = "signed", [6] = "signed", [8] = "tentative", [5] = "bench", [2] = "absent", [4] = "absent" }
local TO_CAL = { signed = CAL_STATUS.CONFIRMED, tentative = CAL_STATUS.TENTATIVE, bench = CAL_STATUS.STANDBY, absent = CAL_STATUS.DECLINED }

local function CalTitle(raid)
    return ns.Loot:InstanceName(raid.instance) .. " (GuildSR)"
end

local function Try(fn, ...)
    if type(fn) ~= "function" then return false, "missing" end
    return pcall(fn, ...)
end

function S:CreateCalendarEvent(raid)
    local C = C_Calendar
    if not C or not C.CreatePlayerEvent or not C.AddEvent then
        ns:Print("The in-game calendar is not available for addons in this client.", "important")
        return
    end
    -- herný kalendár beží v čase servera
    local t = date("*t", ns.RaidDate(raid) + ((ns.ServerOffset and ns.ServerOffset()) or 0) * 60)
    local steps = {
        function() if C.OpenCalendar then C.OpenCalendar() end end,
        function() C.CloseEvent() end,
        function()
            -- guild sign-up udalosť: vidí ju celá guilda a hlási sa sama, netreba nikoho pozývať
            if C.CreateGuildSignUpEvent then C.CreateGuildSignUpEvent() S.calKind = "guild"
            else C.CreatePlayerEvent() S.calKind = "player" end
        end,
        function() C.EventSetTitle(CalTitle(raid)) end,
        function() C.EventSetDescription("Sign up in GuildSR (/gsr -> Signups) or here in the calendar. SR: whisper an officer !sr <item>.") end,
        function() C.EventSetType((Enum and Enum.CalendarEventType and Enum.CalendarEventType.Raid) or 0) end,
        function() C.EventSetDate(t.month, t.day, t.year) end,
        function() C.EventSetTime(t.hour, t.min) end,
        function()
            -- osobná udalosť (keď guild sign-up nie je): pozvi prihlásených z addonu po mene
            if S.calKind ~= "player" or not C.EventInvite then return end
            local n = 0
            for name, su in pairs(raid.signups or {}) do
                if su.status ~= "absent" and not ns.SameName(name, ns.PlayerName()) and n < 90 then
                    pcall(C.EventInvite, name) n = n + 1
                end
            end
        end,
        function() C.AddEvent() end,
    }
    for i, fn in ipairs(steps) do
        local ok, err = pcall(fn)
        if not ok then
            ns:Print("Calendar event could not be created (step " .. i .. "): " .. tostring(err), "important")
            return
        end
    end
    -- hra potvrdí udalosťou CALENDAR_NEW_EVENT, alebo nahlási chybu
    S.calCreate = { title = CalTitle(raid), at = GetTime() }
    ns:Print("Calendar event sent to the game: " .. CalTitle(raid) .. " " .. date("%d.%m. %H:%M", ns.RaidDate(raid)) .. " - waiting for confirmation...")
    C_Timer.After(6, function()
        if S.calCreate and GetTime() - S.calCreate.at >= 5 then
            S.calCreate = nil
            ns:Print("The game did not confirm the calendar event. Forever may not allow addons to create events - please create it by hand in the calendar (title must contain the instance name), then use Sync calendar.", "important")
        end
    end)
end

-- kód chyby (CALENDAR_ERROR_...) -> čitateľný text z hry
local function CalErr(msg)
    msg = tostring(msg)
    local txt = _G[msg]
    if type(txt) == "string" and txt ~= "" then return txt .. " (" .. msg .. ")" end
    return msg
end

ns:On("CALENDAR_NEW_EVENT", function()
    if S.calCreate then
        ns:Print("Calendar event created: " .. S.calCreate.title .. (S.calKind == "guild"
            and ". It is a guild sign-up event - everyone in the guild can see it and sign up." or "."), "important")
        S.calCreate = nil
    end
end)

ns:On("CALENDAR_UPDATE_ERROR", function(msg)
    if S.calCreate or S.pendingCal then
        ns:Print("Calendar error from the game: " .. CalErr(msg), "important")
        S.calCreate = nil
    end
end)

ns:On("CALENDAR_UPDATE_ERROR_WITH_COUNT", function(msg)
    if S.calCreate then ns:Print("Calendar error from the game: " .. CalErr(msg), "important") S.calCreate = nil end
end)

ns:On("ADDON_ACTION_BLOCKED", function(addon, func)
    if addon == ADDON and type(func) == "string" and func:find("Calendar") then
        ns:Print("The game blocked " .. func .. " for addons - this calendar action has to be done by hand.", "important")
        S.calCreate = nil
    end
end)
ns:On("ADDON_ACTION_FORBIDDEN", function(addon, func)
    if addon == ADDON and type(func) == "string" and func:find("Calendar") then
        ns:Print("The game does not allow addons to use " .. func .. " - this calendar action has to be done by hand.", "important")
        S.calCreate = nil
    end
end)

-- Nájde udalosť raidu v kalendári a otvorí ju; výsledok príde v CALENDAR_OPEN_EVENT
-- quiet: volané automaticky (Sync SRs) - bez hlásenia, keď udalosť v kalendári nie je
function S:SyncCalendar(raid, quiet)
    local C = C_Calendar
    if not C or not C.OpenEvent or not C.GetNumDayEvents then
        if not quiet then ns:Print("The in-game calendar is not available for addons in this client.", "important") end
        return
    end
    -- herný kalendár beží v čase servera
    local t = date("*t", ns.RaidDate(raid) + ((ns.ServerOffset and ns.ServerOffset()) or 0) * 60)
    Try(C.OpenCalendar)
    Try(C.SetAbsMonth, t.month, t.year)
    C_Timer.After(1, function()
        local okN, n = Try(C.GetNumDayEvents, 0, t.day)
        if not okN then n = 0 end
        local inst = ns.Loot:InstanceName(raid.instance):lower()
        for i = 1, n or 0 do
            local ok, ev = Try(C.GetDayEvent, 0, t.day, i)
            local title = ok and type(ev) == "table" and ev.title or ""
            if not ns.IsSecret(title) and title:lower():find(inst, 1, true) then
                S.pendingCal = raid.id
                S.pendingQuiet = quiet
                S.pendingTitle = title
                local token = {}
                S.pendingToken = token
                Try(C.OpenEvent, 0, t.day, i)
                -- ak hra udalosť neotvorí, zabudnúť na ňu (inak by sa načítala iná udalosť, ktorú hráč otvorí sám)
                C_Timer.After(5, function()
                    if S.pendingToken == token then S.pendingCal, S.pendingQuiet, S.pendingTitle, S.pendingToken = nil, nil, nil, nil end
                end)
                return
            end
        end
        if quiet then return end
        ns:Print("No calendar event for " .. ns.Loot:InstanceName(raid.instance) .. " on " .. date("%d.%m.", ns.RaidDate(raid)) .. ". Create it first (or name it with the raid's instance).", "important")
    end)
end

-- Automatická synchronizácia kalendára (iba data owner, prípadne officeri bez data ownera):
-- po prihlásení, každých 15 minút a pri otvorení záložky Signups (najviac raz za 2 minúty).
-- Nespúšťa sa v boji ani keď má hráč otvorený herný kalendár (nepreskočil by mu mesiac).
local lastAuto = -1000
function S:AutoCalendar()
    -- iba data owner (bez neho by to robil každý officer naraz)
    if not ns:Leader() or not ns:IsSource() or InCombatLockdown() then return end
    if CalendarFrame and CalendarFrame:IsShown() then return end
    if GetTime() - lastAuto < 120 then return end
    local raid = self:Next()
    if not raid or (ns.RaidDate(raid) or 0) < ns.Now() - 6 * 3600 then return end
    lastAuto = GetTime()
    self:SyncCalendar(raid, true)
end

ns:On("GSR_READY", function()
    C_Timer.After(45, function() S:AutoCalendar() end)
    C_Timer.NewTicker(15 * 60, function() S:AutoCalendar() end)
end)

local function CalTime(ct)
    if type(ct) ~= "table" then return nil end
    local ok, v = pcall(time, { year = ct.year, month = ct.month, day = ct.monthDay or ct.day, hour = ct.hour or 0, min = ct.minute or 0, sec = 0 })
    if not ok or not v then return nil end
    -- kalendár je v čase realmu, time() ho berie ako miestny čas PC: posunúť na skutočný čas (ns.Now)
    local cur = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    local okC, c = false, nil
    if type(cur) == "table" then
        okC, c = pcall(time, { year = cur.year, month = cur.month, day = cur.monthDay or cur.day, hour = cur.hour or 0, min = cur.minute or 0, sec = 0 })
    end
    if okC and c then
        local off = c - ns.Now()
        off = math.floor(off / 900 + 0.5) * 900 -- časové pásma sú po štvrťhodinách
        v = v - off
    end
    return v
end

ns:On("CALENDAR_OPEN_EVENT", function()
    local raid = S.pendingCal and ns:GetRaid(S.pendingCal)
    local quiet, wantTitle = S.pendingQuiet, S.pendingTitle
    S.pendingCal, S.pendingQuiet, S.pendingTitle, S.pendingToken = nil, nil, nil, nil
    if not raid or not ns:IsSource() then return end
    local C = C_Calendar
    -- otvorená udalosť musí byť tá, ktorú addon hľadal (nie iná, ktorú hráč otvoril sám)
    if C.GetEventInfo then
        local okI, info = Try(C.GetEventInfo)
        local title = okI and type(info) == "table" and info.title
        if type(title) == "string" and not ns.IsSecret(title) and wantTitle and title ~= wantTitle then return end
    end
    local okN, n = Try(C.GetNumInvites)
    if not okN then ns:Print("Could not read the calendar invites.", "important") return end
    local okEdit, editRes = Try(C.EventCanEdit)
    local canEdit = okEdit and editRes == true
    local seen, imported, updated, remove, stuck = {}, 0, 0, {}, {}
    local me = ns.PlayerName()
    -- čo už addon v tejto udalosti skúsil zmeniť: každú zmenu skúsi iba raz. Ak ju hra neuloží
    -- (niektoré typy udalostí to addonom nedovolia), neopakuje ju pri každej synchronizácii.
    local cdb = ns:CharDB()
    cdb.calInv = cdb.calInv or {}
    for id in pairs(cdb.calInv) do
        local r = ns:GetRaid(id)
        if not r or r.status == "closed" then cdb.calInv[id] = nil end
    end
    local done = cdb.calInv[raid.id] or {}
    cdb.calInv[raid.id] = done
    for i = 1, n or 0 do
        local ok, inv = Try(C.EventGetInvite, i)
        if ok and type(inv) == "table" and inv.name and not ns.IsSecret(inv.name) and ns.Short(inv.name) then
            local name = ns.Short(inv.name)
            seen[name:lower()] = true
            local su = raid.signups and raid.signups[name]
            local calStatus = FROM_CAL[inv.inviteStatus]
            local okT, ct = Try(C.EventGetInviteResponseTime, i)
            local respT = okT and CalTime(ct) or nil
            -- signup, ktorý niekto zmazal, sa z kalendára znova nepridá (iba ak hráč v kalendári odpovedal neskôr)
            local deleted = raid.suDel and raid.suDel[name] and (respT or 0) <= raid.suDel[name]
            if deleted and not su and canEdit and C.EventRemoveInvite and not ns.SameName(name, me) then
                -- v addone ho odstránili: odstrániť ho aj z udalosti v kalendári
                local k = "rm:" .. name:lower()
                if done[k] then table.insert(stuck, name) else done[k] = true table.insert(remove, i) end
            elseif not su and calStatus and not deleted then
                -- odpoveď z kalendára (hráč bez addonu)
                local cls = inv.classFilename
                ns:DoOp({ op = "signup", id = raid.id, name = name, status = calStatus,
                    role = calStatus ~= "absent" and S:DefaultRole(cls) or nil, class = cls,
                    t = respT or ns.Now(), u = ns.Now(), note = calStatus == "absent" and "calendar" or nil })
                imported = imported + 1
            elseif su and canEdit and TO_CAL[su.status] and inv.inviteStatus ~= TO_CAL[su.status] then
                -- signup z addonu -> stav v kalendári
                local k = "st:" .. name:lower() .. ":" .. su.status
                if not done[k] then
                    done[k] = true
                    if Try(C.EventSetInviteStatus, i, TO_CAL[su.status]) then updated = updated + 1 end
                end
            end
        end
    end
    local removed = 0
    for k = #remove, 1, -1 do -- od konca, aby sa poradie ostatných nezmenilo
        if Try(C.EventRemoveInvite, remove[k]) then removed = removed + 1 end
    end
    -- prihlásení cez addon, ktorí v udalosti ešte nie sú: pozvať (stav sa nastaví pri ďalšej synchronizácii).
    -- Každého pozveme najviac raz za raid (aj automaticky), aby hráčom nechodili opakované pozvánky.
    local invited = 0
    if canEdit then
        for name, su in pairs(raid.signups or {}) do
            local key = name:lower()
            if not seen[key] and invited < 20 and TO_CAL[su.status] and su.status ~= "absent"
                and (not quiet or not done[key]) then
                if Try(C.EventInvite, name) then invited = invited + 1 end
                done[key] = true
            end
        end
    end
    -- niektoré verzie hry zmeny v otvorenej udalosti uložia až po "Update" (ako tlačidlo v okne udalosti)
    if canEdit and (updated + invited + removed) > 0 and C.UpdateEvent then Try(C.UpdateEvent) end
    if quiet then
        -- automatická synchronizácia: hlásiť iba nových hráčov z kalendára
        if imported > 0 then ns:Print(string.format("Calendar: %d new signup%s from the in-game calendar (%s).", imported,
            imported == 1 and "" or "s", ns.Loot:InstanceName(raid.instance))) end
        if invited > 0 then ns:Print(string.format("Calendar: %d addon signup%s added to the calendar event.", invited,
            invited == 1 and "" or "s")) end
        if removed > 0 then ns:Print(string.format("Calendar: %d removed signup%s taken out of the calendar event.", removed,
            removed == 1 and "" or "s")) end
        return
    end
    if #stuck > 0 then
        ns:Print("The game did not let GuildSR remove " .. table.concat(stuck, ", ") ..
            " from the calendar event. Remove them by hand in the event (right-click the name). They will not be added back to the signups.", "important")
    end
    ns:Print(string.format("Calendar synced: %d replies imported, %d statuses written to the calendar, %d players invited, %d removed%s.",
        imported, updated, invited, removed, canEdit and "" or " (you can't edit this event, so nothing was written to it)"), "important")
end)

---------------------------------------------------------------------------
-- Pozvánky zo signupov: pozve do skupiny prihlásených, ktorí sú online v guilde
-- which: "signed" (Sign up), "tentative" (+ Tentative), "all" (+ Bench OK)
-- Párty má 5 miest: pozve prvých 4, keď niekto príde, prerobí skupinu na raid a pozve zvyšok.
---------------------------------------------------------------------------
local inv -- { queue = { raw mená }, t = čas, waiting = true/false }
local invFrame

local function Invite(n)
    if C_PartyInfo and C_PartyInfo.InviteUnit then C_PartyInfo.InviteUnit(n) elseif InviteUnit then InviteUnit(n) end
end
local function ToRaid()
    if C_PartyInfo and C_PartyInfo.ConvertToRaid then C_PartyInfo.ConvertToRaid() elseif ConvertToRaid then ConvertToRaid() end
end
local function CanInvite()
    return not IsInGroup() or UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

function S:InviteStep()
    if not inv then return end
    if #inv.queue == 0 or GetTime() - inv.t > 180 then
        if #inv.queue > 0 then
            ns:Print("Invites stopped (nobody joined in 3 minutes). Not invited: " .. table.concat(inv.queue, ", ") .. ".", "important")
        end
        inv = nil
        if invFrame then invFrame:UnregisterEvent("GROUP_ROSTER_UPDATE") end
        return
    end
    if not CanInvite() then
        ns:Print("Invites stopped: you are no longer the group leader or an assistant.", "important")
        inv.queue = {} return self:InviteStep()
    end
    if IsInRaid() then
        for _, n in ipairs(inv.queue) do Invite(n) end
        inv.queue = {}
        return self:InviteStep()
    end
    local size = IsInGroup() and GetNumGroupMembers() or 1
    if not inv.first and size + #inv.queue <= 5 then -- po prvých 4 pozvánkach už iba raid (ďalší ešte môžu prijať)
        for _, n in ipairs(inv.queue) do Invite(n) end
        inv.queue = {}
        return self:InviteStep()
    end
    if IsInGroup() then
        if UnitIsGroupLeader("player") then
            ToRaid() -- zvyšok pozve po prerobení na raid (GROUP_ROSTER_UPDATE)
        elseif not inv.warned then
            inv.warned = true
            ns:Print("The party is full - only the party leader can turn it into a raid.", "important")
        end
        return
    end
    if not inv.first then
        inv.first = true
        for i = 1, 4 do Invite(table.remove(inv.queue, 1)) end
        ns:Print(string.format("Invited 4 players. When the first one joins, the group becomes a raid and the other %d get an invite.", #inv.queue))
    end
end

function S:InviteSignups(raid, which)
    if not raid then return end
    if not CanInvite() then
        ns:Print("Only the group leader or an assistant can invite players.", "important") return
    end
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    local want = { signed = true, tentative = which ~= "signed", bench = which == "all" }
    local online = {}
    for i = 1, (GetNumGuildMembers() or 0) do
        local raw, _, _, _, _, _, _, _, isOnline = GetGuildRosterInfo(i)
        if raw and isOnline then online[#online + 1] = raw end
    end
    local inGroup = {}
    if IsInGroup() then
        for i = 1, GetNumGroupMembers() do
            local n = GetRaidRosterInfo(i)
            if n then inGroup[#inGroup + 1] = n end
        end
    end
    local function find(list, name)
        for _, n in ipairs(list) do if ns.SameName(n, name) then return n end end
    end
    local me = ns.PlayerName()
    local queue, offline, already = {}, {}, 0
    for _, e in ipairs(self:List(raid)) do
        if want[e.su.status] and not ns.SameName(e.name, me) then
            if find(inGroup, e.name) then already = already + 1
            else
                local raw = find(online, e.name)
                if raw then queue[#queue + 1] = raw else offline[#offline + 1] = e.name end
            end
        end
    end
    local msg = string.format("Invite signups: %d to invite", #queue)
    if already > 0 then msg = msg .. string.format(", %d already in the group", already) end
    if #offline > 0 then msg = msg .. ". Offline (not invited): " .. table.concat(offline, ", ") end
    ns:Print(msg .. ".", "important")
    if #queue == 0 then return end
    inv = { queue = queue, t = GetTime() }
    if not invFrame then
        invFrame = CreateFrame("Frame")
        invFrame:SetScript("OnEvent", function() C_Timer.After(0.5, function() S:InviteStep() end) end)
    end
    invFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
    local mine = inv
    C_Timer.After(181, function() if inv == mine then S:InviteStep() end end)
    self:InviteStep()
end

---------------------------------------------------------------------------
-- Import z Raid-Helper (Discord bot): JSON z raid-helper.xyz/api/event/<id>
-- Hráč vloží celý text, addon nájde (alebo vytvorí) raid a pridá prihlásených.
---------------------------------------------------------------------------
local RH_ROLE = { Tanks = "TANK", Healers = "HEAL", Melee = "MDPS", Ranged = "RDPS" }
local RH_STATUS = { Bench = "bench", Tentative = "tentative", Absence = "absent", Late = "signed" }
-- spek z Raid-Helperu -> povolanie (Raid-Helper rozlišuje rovnaké názvy číslom: Holy1 = paladin, Restoration1 = shaman)
local RH_SPECCLASS = {
    Arms = "WARRIOR", Fury = "WARRIOR", Protection = "WARRIOR",
    Holy1 = "PALADIN", Protection1 = "PALADIN", Retribution = "PALADIN",
    Beastmastery = "HUNTER", Marksmanship = "HUNTER", Survival = "HUNTER",
    Assassination = "ROGUE", Combat = "ROGUE", Subtlety = "ROGUE",
    Discipline = "PRIEST", Holy = "PRIEST", Shadow = "PRIEST", Smite = "PRIEST",
    Elemental = "SHAMAN", Enhancement = "SHAMAN", Restoration1 = "SHAMAN",
    Arcane = "MAGE", Fire = "MAGE", Frost = "MAGE",
    Affliction = "WARLOCK", Demonology = "WARLOCK", Destruction = "WARLOCK",
    Balance = "DRUID", Feral = "DRUID", Guardian = "DRUID", Restoration = "DRUID",
}
local RH_SPEC = { Beastmastery = "Beast Mastery", Guardian = "Feral (bear)" }
local RH_ALIAS = { ony = "ONYXIA", ubrs = "UBRS", lbrs = "LBRS", strat = "STRAT", scholo = "SCHOLO", brd = "BRD" }

function S:RaidHelperURL(text)
    local id = tostring(text or ""):match("raid%-helper%.%a+/event/(%d+)") or tostring(text or ""):match("^%s*(%d%d%d%d%d%d%d%d+)%s*$")
    return id and ("https://raid-helper.xyz/api/v4/events/" .. id) or nil
end

function S:ParseRaidHelper(text)
    text = tostring(text or "")
    local start = text:find("{", 1, true)
    if not start then
        local url = self:RaidHelperURL(text)
        if url then return nil, "That is the event link. Open " .. url .. " in your browser, copy everything (Ctrl+A, Ctrl+C) and paste it here." end
        return nil, "Paste the text from raid-helper.xyz/api/event/<event ID>."
    end
    local ok, d = pcall(ns.JsonDecode, text:sub(start))
    if ok and type(d) == "table" then
        d.signups = d.signups or d.signUps -- /api/v4/events (tlačidlo JSON) má signUps
        d.unixtime = d.unixtime or d.startTime
    end
    if not ok or type(d) ~= "table" or type(d.signups) ~= "table" then
        return nil, "This is not Raid-Helper event data (" .. tostring(not ok and d or "no signups") .. ")."
    end
    return d
end

-- inštancia podľa názvu eventu ("Barrows" -> The Barrow Deeps). Body = súčet dĺžok slov, ktoré sedia;
-- skratky (ony, brd ...) majú prednosť. Nejednoznačné -> nil (hráč vyberie z menu).
function S:RaidHelperInstance(d)
    local title = ((d.displayTitle or "") .. " " .. (d.title or "")):lower()
    local score = {}
    for w in title:gmatch("%a+") do
        local a = RH_ALIAS[w]
        if a and ns.LootData[a] then score[a] = (score[a] or 0) + 100 end
    end
    for _, key in ipairs(ns.Loot:Instances()) do
        local name = (ns.Loot:InstanceName(key) or ""):lower()
        local seen = {}
        for w in title:gmatch("%a+") do
            local stem = w:gsub("s$", "")
            if #stem >= 4 and not seen[stem] and name:find(stem, 1, true) then
                seen[stem] = true
                score[key] = (score[key] or 0) + #stem
            end
        end
    end
    local best, bestScore, tie
    for key, sc in pairs(score) do
        if not bestScore or sc > bestScore then best, bestScore, tie = key, sc, false
        elseif sc == bestScore then tie = true end
    end
    if tie then return nil end
    return best
end

-- existujúci (neuzavretý) raid tej istej inštancie do 3 h od času eventu
function S:RaidHelperRaid(d, inst)
    local when = tonumber(d.unixtime)
    if not when or not inst then return nil end
    local raid, diff
    for _, r in pairs(ns:S().raids) do
        local dd = math.abs((ns.RaidDate(r) or 0) - when)
        if r.instance == inst and r.status ~= "closed" and dd <= 3 * 3600 and (not diff or dd < diff) then raid, diff = r, dd end
    end
    return raid
end

local function RosterName(n)
    if not n or n == "" then return end
    for full in pairs(ns.roster or {}) do
        if ns.SameName(full, n) then return full end
    end
end

-- Discord prezývka -> postava v guilde: "iRage (Metapal)", "DDomko/Belad", "Name [GM]"
-- skúsi časti v zátvorkách, časti oddelené / | , a celé meno; inak prvú časť
local function MatchName(raw)
    raw = tostring(raw or "")
    local tries = {}
    for inner in raw:gmatch("%((.-)%)") do tries[#tries + 1] = inner end
    for inner in raw:gmatch("%[(.-)%]") do tries[#tries + 1] = inner end
    local base = raw:gsub("%b()", ""):gsub("%b[]", "")
    tries[#tries + 1] = strtrim(base)
    for part in base:gmatch("[^/|,]+") do tries[#tries + 1] = part end
    for _, t in ipairs(tries) do
        local full = RosterName(strtrim(t))
        if full then return full, true end
    end
    local first = strtrim((base:match("^[^/|,]+") or base))
    return ns.Short(first ~= "" and first or raw), false
end

-- signup, ktorý si hráč urobil sám (v addone, šepotom, v kalendári) - import / párovanie ho nemaže
local function OwnSignup(su, name)
    return su and su.by and ns.SameName(su.by, name) or false
end

-- vráti počty alebo nil, chyba
function S:ImportRaidHelper(d, inst)
    if not ns:IsSource() then return nil, "Only the data owner can import signups (officers when no data owner is set)." end
    local when = tonumber(d.unixtime)
    if not when then return nil, "The event has no date." end
    inst = inst or self:RaidHelperInstance(d)
    if not inst then return nil, "pick" end
    local st = ns:S()
    local raid = self:RaidHelperRaid(d, inst)
    local created = false
    if not raid then
        local now = ns.Now()
        -- vznik raidu pred prvým prihlásením, aby ostalo poradie z Raid-Helperu
        local first = now
        for _, e in ipairs(d.signups) do
            local t = type(e) == "table" and (tonumber(e.entryTime) or tonumber(e.signuptime))
            if t and t < first then first = t end
        end
        local createdAt = math.max(now - 30 * 86400, first - 60)
        local id = inst .. "-" .. date("%Y%m%d-%H%M", when) .. "-" .. ns.PlayerName()
        if st.raids[id] then raid = st.raids[id]
        elseif ns:DoOp({ op = "create", id = id, inst = inst, srCount = st.config.srPerRaid, created = createdAt, date = when }) then
            raid, created = st.raids[id], true
        end
        if not raid then return nil, "Could not create the raid." end
    end
    if raid.status == "closed" then return nil, "That raid is already closed." end
    local added, changed, same, skipped, kept, notGuild = 0, 0, 0, 0, 0, {}
    local list = {}
    for _, e in ipairs(d.signups) do if type(e) == "table" and e.name then list[#list + 1] = e end end
    table.sort(list, function(a, b) return (tonumber(a.position) or 999) < (tonumber(b.position) or 999) end)
    for i, e in ipairs(list) do
        local uid = tostring(e.userId or e.userid or "")
        local map = self:DiscordNames()
        local rec = uid ~= "" and map[uid] or nil
        local name, inGuild
        local synced = uid ~= "" and self:SyncedName(uid)
        if synced then name, inGuild = synced, true
        elseif rec and rec.n then name, inGuild = rec.n, true
        else name, inGuild = MatchName(e.name) end
        if not inGuild then notGuild[#notGuild + 1] = tostring(e.name) end
        local rhClass = tostring(e.className or e.class or e.cClassName or e.cClass or "")
        local status = RH_STATUS[rhClass] or "signed"
        local specRaw = tostring(e.specName or e.spec or e.cSpecName or e.cSpec or "")
        local class = rhClass:upper()
        if not S.SPECS[class] then class = RH_SPECCLASS[specRaw] end
        local r = ns.roster and ns.roster[name]
        class = class or (r and r.class)
        -- zapamätať Discord meno -> postava (panel Discord names; ručné spárovanie sa neprepíše)
        if uid ~= "" then
            rec = rec or {}
            -- ten istý hráč bol predtým pod iným menom (zmena prezývky, roster ešte nebol načítaný): starý signup zmazať
            -- ten istý Discord hráč bol predtým pod iným menom (zmena prezývky, iné párovanie, automaticky
            -- nájdený alt): ten starý signup zmazať, ak si ho ten hráč neurobil sám
            local olds = { rec.raw, (MatchName(e.name)) }
            for _, oldRaw in ipairs(olds) do
                local su = oldRaw and oldRaw ~= name and raid.signups and raid.signups[oldRaw]
                if su and not OwnSignup(su, oldRaw) then
                    ns:DoOp({ op = "signup", id = raid.id, name = oldRaw, u = ns.Now() })
                end
            end
            rec.d, rec.t = tostring(e.name), ns.Now()
            rec.class = class or rec.class
            rec.raw = name -- meno, pod ktorým je signup v addone
            if not rec.manual then rec.n = inGuild and name or nil end
            map[uid] = rec
        end
        local spec = RH_SPEC[specRaw] or specRaw:gsub("%d+$", "")
        if class == "DRUID" and spec == "Feral" then spec = "Feral (cat)" end
        if not (class and self:SpecInfo(class, spec)) then spec = nil end
        local role = RH_ROLE[e.roleName or e.role or e.cRoleName]
        if status == "absent" then role = nil end
        local note = rhClass == "Late" and "Late (Raid-Helper)" or nil
        local cur = raid.signups and raid.signups[name]
        local del = raid.suDel and raid.suDel[name]
        local stime = tonumber(e.entryTime) or tonumber(e.signuptime) or ns.Now()
        if del and del >= stime then
            skipped = skipped + 1 -- v addone odstránený po prihlásení v Raid-Helperi
        elseif cur and cur.by and ns.SameName(cur.by, name) and not ns.SameName(name, ns.PlayerName()) and (tonumber(cur.u) or 0) > stime then
            kept = kept + 1 -- hráč si to v GuildSR (alebo v kalendári) zmenil neskôr: jeho voľba platí
        elseif cur and cur.status == status and (not role or cur.role == role) and (not spec or cur.spec == spec)
            and (cur.note or "") == (note or "") then
            same = same + 1
        else
            local t = math.max(stime, (tonumber(raid.created) or 0) + i) -- poradie z Raid-Helperu
            local tnow = ns.Now()
            if status ~= "absent" and not role then
                local info = self:SpecInfo(class, spec)
                role = info and info.role or (cur and cur.role) or self:DefaultRole(class)
            end
            if ns:DoOp({ op = "signup", id = raid.id, name = name, status = status, role = role, spec = spec,
                class = class, note = note, t = math.min(t, tnow), u = tnow }) then
                if cur then changed = changed + 1 else added = added + 1 end
            end
        end
    end
    return { raid = raid, created = created, added = added, changed = changed, same = same, skipped = skipped, kept = kept, notGuild = notGuild }
end

---------------------------------------------------------------------------
-- Párovanie Discord mien s postavami v guilde (lokálne, pre každú guildu zvlášť)
-- [userId] = { d = Discord meno, n = postava, manual = ručne, class, raw = meno signupu, t }
---------------------------------------------------------------------------
function S:DiscordNames()
    GuildSRDB.discordNames = GuildSRDB.discordNames or {}
    local key = ns:GuildKey()
    GuildSRDB.discordNames[key] = GuildSRDB.discordNames[key] or {}
    local map = GuildSRDB.discordNames[key]
    -- ručné párovania zdieľané v guilde (od data ownera) prevezmú prednosť
    local st = ns:S()
    for uid, e in pairs(type(st.config.dnames) == "table" and st.config.dnames or {}) do
        local rec = map[uid]
        if e.del then
            if rec and rec.manual then rec.n, rec.manual = nil, nil end
        else
            rec = rec or {}
            rec.d = rec.d or e.d
            rec.class = rec.class or e.class
            if rec.n ~= e.n then rec.n = e.n end
            rec.manual = true
            map[uid] = rec
        end
    end
    return map
end

-- párovanie zdieľané v guilde (nil = žiadne)
function S:SyncedName(uid)
    local st = ns:S()
    local e = type(st.config.dnames) == "table" and st.config.dnames[uid]
    return e and not e.del and e.n or nil
end

-- Spárovať (alebo zrušiť, char = nil). Otvorené raidy: signup pod starým menom presunie na postavu.
function S:PairDiscord(uid, char)
    local rec = self:DiscordNames()[uid]
    if not rec then return end
    -- zdieľať s officermi (uloží sa do dát guildy, ako ostatné zmeny data ownera)
    if not ns:DoOp({ op = "dname", uid2 = uid, d = rec.d, n = char, class = rec.class }) then return end
    -- mená, pod ktorými môže byť jeho signup: posledné z importu a automaticky nájdená postava (napr. alt)
    local olds = { rec.raw }
    local auto = rec.d and MatchName(rec.d)
    if auto and auto ~= rec.raw then olds[#olds + 1] = auto end
    if char then
        rec.n, rec.manual, rec.raw = char, true, char
    else
        rec.n, rec.manual = nil, nil
        return
    end
    self:MoveDiscordSignups(rec, olds, char)
end

-- presunie signupy z iných mien (starý import, automaticky nájdený alt) na spárovanú postavu
function S:MoveDiscordSignups(rec, olds, char)
    if not ns:IsSource() or not char then return 0 end
    local moved = 0
    for _, old in ipairs(olds) do
      if old ~= char then
        for _, r in pairs(ns:S().raids) do
        local su = r.status ~= "closed" and r.signups and r.signups[old]
        if su and not OwnSignup(su, old) then
            local now = ns.Now()
            -- postava už má vlastný signup (prihlásila sa aj v addone): ten ostane, starý pod Discord menom zmizne
            local ok = r.signups[char] ~= nil or ns:DoOp({ op = "signup", id = r.id, name = char, status = su.status, role = su.role,
                spec = su.spec, class = su.class, note = su.note, t = su.t, u = now })
            if ok then
                ns:DoOp({ op = "signup", id = r.id, name = old, u = now })
                moved = moved + 1
            end
        end
        end
      end
    end
    if moved > 0 then ns:Print(string.format("%s is now %s (signup moved in %d raid%s).", rec.d or "?", char, moved, moved == 1 and "" or "s")) end
    return moved
end

-- už spárovaní hráči, ktorých signup ostal pod automaticky nájdeným altom (staršia verzia): opraviť
function S:ReconcileDiscord()
    if not ns:IsSource() then return end
    for _, rec in pairs(self:DiscordNames()) do
        if rec.manual and rec.n and rec.d then
            local auto = MatchName(rec.d)
            if auto and auto ~= rec.n then self:MoveDiscordSignups(rec, { auto }, rec.n) end
        end
    end
end

---------------------------------------------------------------------------
-- Automatické zamknutie SR 2 min po začiatku raidu (robí to addon data ownera)
-- Každý raid sa zamkne iba raz - keď ho data owner znova otvorí, ostane otvorený.
---------------------------------------------------------------------------
function S:AutoLock()
    local st = ns:S()
    if (tonumber(st.config.autoLock) or 1) ~= 1 or not ns:IsSource() then return end
    local done = ns:CharDB()
    done.autoLocked = done.autoLocked or {}
    local now = ns.Now()
    for id, r in pairs(st.raids) do
        local start = ns.RaidDate(r) or 0
        -- raid naplánovaný tesne pred / po začiatku: hráči majú aspoň 30 min na SR
        local planned = tonumber(r.plannedAt) or tonumber(r.created) or 0
        local lockAt = math.max(start, planned + 30 * 60) + 120
        -- r.lockedAt = raid už niekedy bol zamknutý (ručne alebo automaticky, ktorýmkoľvek officerom):
        -- keď ho niekto znova otvoril, je to zámer - automaticky ho už nezamykať
        -- autoLocked si pamätá termín, pre ktorý už zamykal (presunutý raid sa zamkne znova v novom čase)
        local doneFor = done.autoLocked[id]
        if r.status == "open" and not r.lockedAt and doneFor ~= start and now >= lockAt and now < start + 12 * 3600 then
            done.autoLocked[id] = start
            if ns:DoOp({ op = "status", id = id, status = "locked", auto = true }) then
                ns:Print(string.format("SRs for %s %s are now locked (auto lock). Unlock SR in the Raid tab opens them again.",
                    ns.Loot:InstanceName(r.instance), date("%H:%M", start)), "important")
            end
        end
    end
    for id, t in pairs(done.autoLocked) do if not st.raids[id] and now - (tonumber(t) or 0) > 30 * 86400 then done.autoLocked[id] = nil end end
end

ns:On("GSR_READY", function()
    if not C_Timer.NewTicker then return end
    C_Timer.NewTicker(30, function() S:AutoLock() end)
end)

ns:On("GSR_READY", function()
    C_Timer.After(40, function() S:ReconcileDiscord() end)
end)
