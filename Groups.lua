-- GuildSR - group builder: rozdelenie raidu do skupín (8 x 5)
-- Plán sa ukladá k raidu (raid.groups = { [meno] = číslo skupiny }), zdieľa sa s guildou
-- a jedným klikom sa dá použiť v hernom raide (presun hráčov do skupín).
local ADDON, ns = ...

local G = {}
ns.Groups = G
G.MAX, G.SIZE = 8, 5

local function Short(n) return n and ns.Short(n) or nil end

---------------------------------------------------------------------------
-- Operácia: uložiť plán skupín (celý naraz)
---------------------------------------------------------------------------
function ns.Ops.groups(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is closed" end
    if type(op.map) ~= "table" then return false, "bad groups" end
    local map, n, count = {}, 0, {}
    for name, g in pairs(op.map) do
        g = tonumber(g)
        if type(name) ~= "string" or not g or g < 1 or g > G.MAX or g % 1 ~= 0 then return false, "bad groups" end
        n = n + 1
        count[g] = (count[g] or 0) + 1
        if n > 60 or count[g] > G.SIZE then return false, "too many players in a group" end
        map[Short(name)] = g
    end
    -- náhradníci (spek bez hráča - plán, kým nie sú všetci prihlásení)
    local ph
    if type(op.ph) == "table" then
        ph = {}
        local k = 0
        for name, e in pairs(op.ph) do
            k = k + 1
            if type(name) ~= "string" or #name > 40 or type(e) ~= "table" or k > 40 then return false, "bad groups" end
            ph[name] = { class = type(e.class) == "string" and e.class:sub(1, 20) or nil,
                spec = type(e.spec) == "string" and e.spec:sub(1, 30) or nil,
                role = type(e.role) == "string" and e.role:sub(1, 5) or nil }
        end
    end
    local me = ns.PlayerName()
    local old = r.groups and r.groups[me]
    r.groupsPh = ph
    r.groups = map
    r.groupsT = ns.OpNow()
    -- hráčovi dať vedieť, v ktorej skupine je (iba keď sa zmenila)
    if map[me] and map[me] ~= old then
        ns:Print(string.format("Raid groups for %s: you are in group %d.", ns.Loot:InstanceName(r.instance), map[me]), "important")
    end
    return true
end

---------------------------------------------------------------------------
-- Operácia: priradenie buffov (kto dáva ktorý blessing, auru, judgement, totem, curse, buff)
-- raid.assign = { [meno] = { bless =, aura =, judge =, earth =, air =, water =, fire =, task =, groups = } }
---------------------------------------------------------------------------
local ASSIGN_KEYS = { bless = true, aura = true, judge = true, earth = true, air = true, water = true, fire = true, task = true, groups = true, target = true }
function ns.Ops.assign(st, op)
    local r = st.raids[op.id]
    if not r then return false, "raid does not exist" end
    if r.status == "closed" then return false, "raid is closed" end
    if type(op.map) ~= "table" then return false, "bad assignments" end
    local BA = ns.BuffAssign
    -- povolené hodnoty: len to, čo ponúka okno (nič iné sa nedostane do raid chatu)
    local allowed = {}
    if BA then
        for k, list in pairs(BA.OPT or {}) do
            allowed[k] = {}
            for _, v in ipairs(list) do allowed[k][v] = true end
        end
        allowed.task = {}
        for _, list in pairs(BA.TASKS or {}) do for _, t in ipairs(list) do allowed.task[t[1]] = true end end
    end
    local function ok(k, v)
        if k == "groups" then return v == "All" or v:match("^[1-8]$") ~= nil or v:match("^[1-8]%-[1-8]$") ~= nil end
        if k == "target" then return v:find("[|%c%s]") == nil end
        return allowed[k] == nil and v:find("[|%c]") == nil or (allowed[k] and allowed[k][v]) or false
    end
    local map, n = {}, 0
    for name, e in pairs(op.map) do
        if type(name) ~= "string" or #name > 40 or type(e) ~= "table" then return false, "bad assignments" end
        local key = Short(name)
        if not key or key == "" or key:find("[|%c]") then return false, "bad assignments" end
        n = n + 1
        if n > 60 then return false, "too many players" end
        local t = {}
        for k, v in pairs(e) do
            if not ASSIGN_KEYS[k] or type(v) ~= "string" or #v > 40 then return false, "bad assignments" end
            if v ~= "" and v ~= "-" then
                if not ok(k, v) then return false, "bad assignments" end
                t[k] = v
            end
        end
        if next(t) then map[key] = t end
    end
    local me = ns.PlayerName()
    local oldMap = type(r.assign) == "table" and r.assign or {}
    local old = BA and BA.Summary and BA:Summary(oldMap[me]) or ""
    r.assign = map
    r.assignT = ns.OpNow()
    local new = BA and BA.Summary and BA:Summary(map[me]) or ""
    if new ~= "" and new ~= old then
        ns:Print(string.format("Your buffs for %s: %s", ns.Loot:InstanceName(r.instance), new), "important")
    end
    if BA and BA.Refresh then C_Timer.After(0, function() pcall(BA.Refresh, BA) end) end
    return true
end

---------------------------------------------------------------------------
-- Hráči pre plán: signupy (Signed up, Tentative, Bench OK) + kto je práve v hernom raide
---------------------------------------------------------------------------
local ROLE_FROM_POLL = { TANK = "TANK", HEALER = "HEAL" }
local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }

function G:Players(raid)
    local list, byName = {}, {}
    local S = ns.Signups
    for _, e in ipairs(raid and S:List(raid) or {}) do
        local su = e.su
        if su.status ~= "absent" then
            local r = ns.roster[e.name]
            local p = { name = e.name, class = su.class or (r and r.class), role = su.role or S:DefaultRole(su.class),
                spec = su.spec, status = su.status, order = e.order }
            list[#list + 1] = p
            byName[e.name] = p
        end
    end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local raw, _, sub, _, _, cls = GetRaidRosterInfo(i)
            local name = Short(raw)
            if name and not ns.IsSecret(name) then
                local p
                for n, q in pairs(byName) do if ns.SameName(n, name) then p = q break end end
                if not p then
                    local unit = "raid" .. i
                    local poll = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
                    local role = ROLE_FROM_POLL[poll or ""]
                        or (cls and (RANGED_CLASS[cls] and "RDPS" or S:DefaultRole(cls)))
                    if role == "HEAL" and poll == "DAMAGER" then role = RANGED_CLASS[cls] and "RDPS" or "MDPS" end
                    p = { name = name, class = cls, role = role or "MDPS", status = "raid" }
                    list[#list + 1] = p
                    byName[name] = p
                end
                p.inRaid, p.sub, p.raidIndex = true, sub, i
            end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- Automatické rozdelenie (návrhy). Vráti mapu meno -> skupina.
---------------------------------------------------------------------------
local MELEE_BUFFER = { PALADIN = true, SHAMAN = true }
local function sortPlayers(t)
    table.sort(t, function(a, b)
        if (a.order or 999) ~= (b.order or 999) then return (a.order or 999) < (b.order or 999) end
        return a.name < b.name
    end)
end

-- hráčov rozdelí podľa roly; status Bench / Tentative ide na koniec (nemusia prísť)
local function byRole(players)
    local out = { TANK = {}, HEAL = {}, MDPS = {}, RDPS = {} }
    local late = {}
    for _, p in ipairs(players) do
        if p.status == "bench" or p.status == "tentative" then late[#late + 1] = p
        else table.insert(out[p.role] or out.MDPS, p) end
    end
    for _, t in pairs(out) do sortPlayers(t) end
    sortPlayers(late)
    return out, late
end

local function newPlan(n)
    local groups = math.max(1, math.min(G.MAX, math.ceil(n / G.SIZE)))
    return { map = {}, size = {}, groups = groups }
end
local function put(plan, p, g)
    if not g or (plan.size[g] or 0) >= G.SIZE then return false end
    plan.map[p.name] = g
    plan.size[g] = (plan.size[g] or 0) + 1
    return true
end
-- najmenej obsadená skupina z daných (alebo zo všetkých)
local function emptiest(plan, allowed)
    local best, bs
    for g = 1, plan.groups do
        if not allowed or allowed[g] then
            local s = plan.size[g] or 0
            if s < G.SIZE and (not bs or s < bs) then best, bs = g, s end
        end
    end
    return best
end
local function fill(plan, list, allowed)
    for _, p in ipairs(list) do
        if not plan.map[p.name] then
            if not put(plan, p, emptiest(plan, allowed)) then put(plan, p, emptiest(plan)) end
        end
    end
end

---------------------------------------------------------------------------
-- "Smart" rozdelenie: hodnotí skupiny podľa buffov, ktoré platia iba na skupinu (WoW Forever),
-- a hľadá najlepšie rozdelenie (výmeny hráčov, kým sa skóre zlepšuje).
-- Iba skupina: Mana Spring / Mana Tide / Healing Stream (shaman), paladin aury (Devotion, Retribution,
-- Concentration), Dark Inspiration (shadow priest - Spirit), Blood Pact (warlock), Tranquility, Prayer of Healing.
-- Celý raid (na skupine nezáleží): Battle Shout, Trueshot Aura, Leader of the Pack / Moonkin Aura,
-- Strength of Earth, Grace of Air, Windfury / Flametongue, resistance totemy a aury, Aspect of the Wild.
---------------------------------------------------------------------------
local function Kind(p)
    if p.role == "TANK" then return "tank" end
    if p.role == "HEAL" then return "heal" end
    if p.role == "MDPS" then return "melee" end
    return "ranged"
end
-- shaman a paladin sú "nositelia" skupinových buffov: kde stoja, nevadí miešanie
local FLEX = { SHAMAN = true, PALADIN = true }
local MANA = { heal = true, caster = true, hunter = true }

-- skóre jednej skupiny (zoznam hráčov)
local function GroupScore(m, w)
    local sc, n = 0, #m
    if n == 0 then return 0 end
    local kinds, shaman, paladin, shadow, lock = {}, false, false, false, false
    local physMix, rangedMix, hunters = 0, 0, 0
    for _, p in ipairs(m) do
        local k = Kind(p)
        kinds[k] = (kinds[k] or 0) + 1
        if p.class == "HUNTER" then hunters = hunters + 1 end
        if not FLEX[p.class or ""] then
            if k == "melee" or k == "tank" then physMix = physMix + 1 elseif k == "ranged" then rangedMix = rangedMix + 1 end
        end
        if p.class == "SHAMAN" and p.role ~= "MDPS" then shaman = true end -- Mana Spring (healer / elemental shaman)
        if p.class == "PALADIN" then paladin = true end
        if p.class == "WARLOCK" then lock = true end
        if p.class == "PRIEST" and p.role == "RDPS" then shadow = true end
    end
    local mana = (kinds.heal or 0) + (kinds.ranged or 0) - hunters * 0.5
    local phys = (kinds.melee or 0) + (kinds.tank or 0)
    if shaman then sc = sc + mana * w.manaSpring end                    -- Mana Spring / Mana Tide
    if paladin then sc = sc + phys * w.aura + (kinds.tank or 0) * w.aura + mana * w.aura * 0.6 end -- Devotion (tanky navyše) / Retribution / Concentration
    if shadow then sc = sc + mana * w.spirit end                          -- Dark Inspiration
    if lock then sc = sc + n * 0.2 end                                    -- Blood Pact
    -- rovnaké roly spolu (melee pri bossovi, ranged spolu, healeri spolu)
    for k, c in pairs(kinds) do
        local pairBonus = (k == "heal" and w.healTogether) or (k == "tank" and w.tankTogether) or w.together
        if k == "tank" then
            -- tanky s melee sú v poriadku
            sc = sc + (c - 1) * pairBonus + c * (kinds.melee or 0) * 0.6
        else
            sc = sc + c * (c - 1) / 2 * pairBonus
        end
    end
    -- zmiešať melee a caster v jednej skupine je horšie (iná pozícia, iné buffy)
    sc = sc - physMix * rangedMix * w.mix
    -- druhý shaman / paladin v tej istej skupine nič nepridá
    return sc
end

local function Optimize(players, w)
    local list = {}
    local late = {}
    for _, p in ipairs(players) do
        if p.status == "bench" or p.status == "tentative" then late[#late + 1] = p else list[#list + 1] = p end
    end
    local ng = math.max(1, math.min(G.MAX, math.ceil(#list / G.SIZE)))
    -- začiatok: zoradiť podľa roly a postupne plniť skupiny
    local order = { tank = 1, melee = 2, ranged = 3, heal = 4 }
    table.sort(list, function(a, b)
        local ka, kb = order[Kind(a)], order[Kind(b)]
        if ka ~= kb then return ka < kb end
        return a.name < b.name
    end)
    local best, bestTotal
    -- viac začiatkov (postupne plniť / striedavo), z každého vylepšovať, nechať najlepší výsledok
    for start = 0, 3 do
    local groups = {}
    for g = 1, ng do groups[g] = {} end
    for i, p in ipairs(list) do
        local g
        if start == 0 then g = math.min(ng, math.floor((i - 1) / G.SIZE) + 1)
        else g = ((i - 1 + start) % ng) + 1 end
        while #groups[g] >= G.SIZE do g = g % ng + 1 end
        table.insert(groups[g], p)
    end
    local score = {}
    for g = 1, ng do score[g] = GroupScore(groups[g], w) end
    -- vylepšovanie: výmena dvoch hráčov alebo presun do skupiny s voľným miestom
    for _ = 1, 30 do
        local improved = false
        for a = 1, ng do
            for b = a + 1, ng do
                local A, B = groups[a], groups[b]
                for i = 1, #A + 1 do
                    for j = 1, #B + 1 do
                        local pi, pj = A[i], B[j]
                        if (pi or pj) and not (not pi and #A >= G.SIZE) and not (not pj and #B >= G.SIZE)
                            and not (pi and not pj and #B >= G.SIZE) and not (pj and not pi and #A >= G.SIZE) then
                            local nA, nB = {}, {}
                            for k, p in ipairs(A) do if k ~= i then nA[#nA + 1] = p end end
                            for k, p in ipairs(B) do if k ~= j then nB[#nB + 1] = p end end
                            if pj then nA[#nA + 1] = pj end
                            if pi then nB[#nB + 1] = pi end
                            local sa, sb = GroupScore(nA, w), GroupScore(nB, w)
                            if sa + sb > score[a] + score[b] + 0.001 then
                                groups[a], groups[b], score[a], score[b] = nA, nB, sa, sb
                                A, B = nA, nB
                                improved = true
                            end
                        end
                    end
                end
            end
        end
        if not improved then break end
    end
    local total = 0
    for g = 1, ng do total = total + score[g] end
    if not bestTotal or total > bestTotal + 0.001 then best, bestTotal = groups, total end
    end
    local groups = best
    -- skupiny zoradiť: tanky prvé, potom melee, ranged, healeri
    local function rank(m)
        local t, me, h = 0, 0, 0
        for _, p in ipairs(m) do local k = Kind(p) if k == "tank" then t = t + 1 elseif k == "melee" then me = me + 1 elseif k == "heal" then h = h + 1 end end
        return -t * 100 - me * 10 + h
    end
    table.sort(groups, function(x, y) return rank(x) < rank(y) end)
    local map = {}
    for g, m in ipairs(groups) do for _, p in ipairs(m) do map[p.name] = g end end
    -- Bench / Tentative do zvyšných miest
    local size = {}
    for _, g in pairs(map) do size[g] = (size[g] or 0) + 1 end
    for _, p in ipairs(late) do
        for g = 1, G.MAX do
            if (size[g] or 0) < G.SIZE then map[p.name] = g size[g] = (size[g] or 0) + 1 break end
        end
    end
    return map
end

G.PRESETS = {
    {
        key = "smart", name = "Smart - by party buffs (recommended)",
        desc = "Melee with the tanks and a paladin (Devotion / Retribution Aura), casters and hunters with a shaman (Mana Spring) and the shadow priest (Dark Inspiration), healers together with a shaman and a paladin (Mana Spring, Mana Tide, Concentration Aura). Battle Shout, Trueshot, Leader of the Pack / Moonkin, Strength of Earth, Grace of Air and Windfury reach the whole raid, so they don't decide the groups.",
        run = function(players)
            return Optimize(players, { manaSpring = 1.2, aura = 1.0, spirit = 0.6, together = 0.5, healTogether = 0.6, tankTogether = 0.4, mix = 0.9 })
        end,
    },
    {
        key = "balanced", name = "Even - a healer in every group",
        desc = "One healer in each group (Tranquility and healing totems reach only the group), tanks spread over the first groups, then melee and ranged evenly. Good default for most raids.",
        run = function(players)
            local r, late = byRole(players)
            local plan = newPlan(#players - #late)
            for i, p in ipairs(r.HEAL) do put(plan, p, ((i - 1) % plan.groups) + 1) end
            for i, p in ipairs(r.TANK) do put(plan, p, ((i - 1) % plan.groups) + 1) end
            fill(plan, r.MDPS) fill(plan, r.RDPS)
            plan.groups = G.MAX
            fill(plan, late)
            return plan.map
        end,
    },
    {
        key = "roles", name = "By role - tank, melee and caster groups",
        desc = "Group 1: tanks with a paladin healer (Devotion Aura). Then melee groups with a paladin (Retribution Aura) and caster / hunter groups with a shaman healer (Mana Spring). Every group gets one healer - like the example layouts in the WoW Forever guides.",
        run = function(players)
            local r, late = byRole(players)
            local plan = newPlan(#players - #late)
            local tankG = { [1] = true }
            -- melee skupiny: koľko treba (v skupine 4 melee + healer); zvyšok miesta v tank skupine dostanú melee
            local tankFree = math.max(0, G.SIZE - #r.TANK - 1)
            local nMelee = math.min(plan.groups - 1, math.ceil(math.max(0, #r.MDPS - tankFree) / 4))
            local meleeG, rangedG = {}, {}
            for g = 2, plan.groups do
                if g <= 1 + nMelee then meleeG[g] = true else rangedG[g] = true end
            end
            for _, p in ipairs(r.TANK) do if not put(plan, p, 1) then put(plan, p, emptiest(plan, meleeG) or emptiest(plan)) end end
            -- healeri: v každej skupine jeden. Tank skupina: paladin (Devotion Aura); melee: shaman (Windfury,
            -- Strength of Earth - totemy sú iba na skupinu); caster skupiny: priest / druid
            local heal = {}
            for _, p in ipairs(r.HEAL) do heal[#heal + 1] = p end
            local PREF = {
                tank = { PALADIN = 1, DRUID = 2, PRIEST = 3, SHAMAN = 4 },
                melee = { PALADIN = 1, DRUID = 2, PRIEST = 3, SHAMAN = 4 },
                ranged = { SHAMAN = 1, PRIEST = 2, DRUID = 3, PALADIN = 4 },
            }
            local function kind(g) return tankG[g] and "tank" or meleeG[g] and "melee" or "ranged" end
            local function take(g)
                local pref, bi, bs = PREF[kind(g)]
                for i, p in ipairs(heal) do
                    local sc = pref[p.class or ""] or 9
                    if not bs or sc < bs then bi, bs = i, sc end
                end
                if bi then put(plan, table.remove(heal, bi), g) end
            end
            for g = 1, plan.groups do take(g) end
            for _, p in ipairs(heal) do
                local pref = p.class == "PALADIN" and meleeG or rangedG
                local ok = put(plan, p, emptiest(plan, pref)) or put(plan, p, emptiest(plan))
            end
            -- melee: melee skupiny, potom tank skupina; ranged: caster skupiny, potom čokoľvek
            for _, p in ipairs(r.MDPS) do
                local ok = put(plan, p, emptiest(plan, meleeG)) or put(plan, p, emptiest(plan, tankG)) or put(plan, p, emptiest(plan))
            end
            for _, p in ipairs(r.RDPS) do
                local ok = put(plan, p, emptiest(plan, rangedG)) or put(plan, p, emptiest(plan, meleeG)) or put(plan, p, emptiest(plan))
            end
            plan.groups = G.MAX
            fill(plan, late)
            return plan.map
        end,
    },
    {
        key = "tankheal", name = "Tank group with extra healers",
        desc = "Group 1 gets the tanks and up to two healers (a paladin and a priest or druid if possible) so party heals land on the tanks. The other healers and the damage dealers are spread evenly. Good for bosses with heavy tank damage.",
        run = function(players)
            local r, late = byRole(players)
            local plan = newPlan(#players - #late)
            for _, p in ipairs(r.TANK) do put(plan, p, 1) end
            local h = 0
            for _, cls in ipairs({ "PALADIN", "PRIEST", "DRUID", "SHAMAN" }) do
                for _, p in ipairs(r.HEAL) do
                    if h < 2 and p.class == cls and not plan.map[p.name] and put(plan, p, 1) then h = h + 1 end
                end
            end
            local others = {}
            for _, p in ipairs(r.HEAL) do if not plan.map[p.name] then others[#others + 1] = p end end
            local allowed = {}
            for g = 2, plan.groups do allowed[g] = true end
            if not next(allowed) then allowed = nil end
            fill(plan, others, allowed)
            fill(plan, r.MDPS) fill(plan, r.RDPS)
            plan.groups = G.MAX
            fill(plan, late)
            return plan.map
        end,
    },
}

function G:Preset(key) for _, p in ipairs(self.PRESETS) do if p.key == key then return p end end end

-- súčasné skupiny v hernom raide ako plán
function G:FromRaid(players)
    local map = {}
    for _, p in ipairs(players) do if p.inRaid and p.sub then map[p.name] = p.sub end end
    return map
end

---------------------------------------------------------------------------
-- Rady ku skupine (WoW Forever): čo v nej je a čo chýba
-- Raid-wide vo Forever: Battle Shout, Windfury / Strength of Earth / Grace of Air / Flametongue totem,
-- Trueshot Aura, Leader of the Pack, Moonkin Aura -> na skupine nezáleží.
---------------------------------------------------------------------------
-- Buffy a debuffy podľa povolania / speku (zdroj: Raid-Helper "Buffs, Debuffs & Cooldowns" pre WoW Forever,
-- OXM.GG a info z guildy). kind: "party" = iba skupina, "raid" = celý raid, "debuff" = debuff na bossa.
local function IsSpec(p, ...)
    for _, sp in ipairs({ ... }) do if p.spec == sp then return true end end
    return false
end
G.BUFFS = {
    -- iba skupina
    { key = "manaspring", kind = "party", icon = "Spell_Nature_ManaRegenTotem", name = "Mana Spring, Mana Tide, Healing Stream",
      desc = "Healer and elemental shaman totems for this group only (Mana Tide: restoration). Also Tremor, Grounding, Stoneskin / Windwall, Poison / Disease Cleansing.",
      from = function(p) return p.class == "SHAMAN" and p.role ~= "MDPS" end },
    { key = "aura", kind = "party", icon = "Spell_Holy_DevotionAura", name = "Paladin aura",
      desc = "Devotion (tanks, melee), Retribution (melee) or Concentration (casters, healers) - one aura per paladin, this group only.",
      from = function(p) return p.class == "PALADIN" end },
    { key = "darkinsp", kind = "party", icon = "Spell_Shadow_UnsummonBuilding", name = "Dark Inspiration, Vampiric Embrace",
      desc = "Shadow priest: more Spirit (mana) and healing for this group.",
      from = function(p) return p.class == "PRIEST" and p.role == "RDPS" end },
    { key = "bloodpact", kind = "party", icon = "Spell_Shadow_BloodBoil", name = "Blood Pact", desc = "Warlock imp: Stamina for this group.",
      from = function(p) return p.class == "WARLOCK" end },
    { key = "healers", kind = "party", icon = "Spell_Holy_PrayerOfHealing02", name = "Healers",
      desc = "Tranquility (druid) heals only this group. Prayer of Healing heals the group of the priest's target, so priests can heal any group.",
      from = function(p) return p.role == "HEAL" end },
    -- celý raid
    { key = "shout", kind = "raid", icon = "Ability_Warrior_BattleShout", name = "Battle Shout", desc = "Attack power.",
      from = function(p) return p.class == "WARRIOR" end },
    { key = "totems", kind = "raid", icon = "Spell_Nature_Windfury", name = "Windfury, Grace of Air, Strength of Earth",
      desc = "Enhancement shaman totems for the whole raid. Windfury and Grace of Air are both Air totems: one shaman puts down only one of them.",
      from = function(p) return p.class == "SHAMAN" and p.role == "MDPS" end },
    { key = "crit", kind = "raid", icon = "Spell_Nature_UnyeildingStamina", name = "Leader of the Pack / Moonkin Aura",
      desc = "3% crit (feral: melee and ranged, balance: spells). They don't stack - one druid is enough.",
      from = function(p) return p.class == "DRUID" and (p.role == "MDPS" or p.role == "TANK" or p.role == "RDPS") end },
    { key = "trueshot", kind = "raid", icon = "Ability_TrueShot", name = "Trueshot Aura", desc = "Attack power (Marksmanship).",
      from = function(p) return p.class == "HUNTER" and (p.spec == nil or p.spec == "Marksmanship") end },
    { key = "fort", kind = "raid", icon = "Spell_Holy_WordFortitude", name = "Fortitude, Divine Spirit, Shadow Protection",
      desc = "Priest buffs for the whole raid.", from = function(p) return p.class == "PRIEST" end },
    { key = "motw", kind = "raid", icon = "Spell_Nature_Regeneration", name = "Mark of the Wild", desc = "Druid buff for the whole raid.",
      from = function(p) return p.class == "DRUID" end },
    { key = "blessings", kind = "raid", icon = "Spell_Magic_GreaterBlessingofKings", name = "Blessings (Kings, Might, Wisdom)",
      desc = "One Blessing per paladin on each player - more paladins, more Blessings.", from = function(p) return p.class == "PALADIN" end },
    { key = "ai", kind = "raid", icon = "Spell_Holy_MagicalSentry", name = "Arcane Intellect", desc = "Mage buff for the whole raid.",
      from = function(p) return p.class == "MAGE" end },
    -- debuffy na bossa
    { key = "armor", kind = "debuff", icon = "Ability_Warrior_Sunder", name = "Sunder / Expose Armor",
      desc = "Major armor reduction on the boss (warrior Sunder Armor or rogue Expose Armor - they don't stack).",
      from = function(p) return p.class == "WARRIOR" or p.class == "ROGUE" end },
    { key = "ff", kind = "debuff", icon = "Spell_Nature_FaerieFire", name = "Faerie Fire", desc = "Armor reduction on the boss (druid).",
      from = function(p) return p.class == "DRUID" end },
    { key = "curses", kind = "debuff", icon = "Spell_Shadow_ChillTouch", name = "Curses (Elements, Recklessness, Weakness, Tongues)",
      desc = "One warlock keeps up one curse - more warlocks, more curses.", from = function(p) return p.class == "WARLOCK" end },
    { key = "demo", kind = "debuff", icon = "Ability_Warrior_WarCry", name = "Demoralizing Shout, Thunder Clap",
      desc = "Less boss damage: attack power and attack speed reduction (warrior; also bear druid and retribution paladin).",
      from = function(p) return p.class == "WARRIOR" or (p.class == "DRUID" and p.role == "TANK") or (p.class == "PALADIN" and p.role == "MDPS") end },
    { key = "judge", kind = "debuff", icon = "Spell_Holy_RighteousFury", name = "Judgements", desc = "Judgement of Wisdom, Light or the Crusader (paladin).",
      from = function(p) return p.class == "PALADIN" end },
    { key = "msmod", kind = "debuff", icon = "Ability_Warrior_SavageBlow", name = "Healing reduction",
      desc = "Mortal Strike (arms warrior) or Wound Poison (rogue).", from = function(p) return (p.class == "WARRIOR" and p.spec == "Arms") or p.class == "ROGUE" end },
}

-- vráti buffy skupiny (s počtom hráčov, ktorí ich dávajú) a poznámky (čo chýba)
function G:Hints(members, ctx)
    local buffs, notes = {}, {}
    for _, b in ipairs(self.BUFFS) do
        local n, who = 0, {}
        for _, p in ipairs(members) do
            if b.from(p) then n = n + 1 who[#who + 1] = p.name end
        end
        if n > 0 then
            buffs[#buffs + 1] = { icon = b.icon, name = b.name, desc = b.desc, raid = b.kind ~= "party", debuff = b.kind == "debuff",
                count = n, who = table.concat(who, ", ") }
        end
    end
    local has, roles, mana, phys = {}, {}, 0, 0
    for _, p in ipairs(members) do
        has[p.class or "?"] = true
        roles[p.role or "?"] = true
        if p.role == "HEAL" or (p.role == "RDPS" and p.class ~= "HUNTER") then mana = mana + 1 end
        if p.role == "MDPS" or p.role == "TANK" then phys = phys + 1 end
    end
    local spring = false
    for _, p in ipairs(members) do if p.class == "SHAMAN" and p.role ~= "MDPS" then spring = true end end
    if mana >= 2 and not spring and ctx and ctx.shamans then notes[#notes + 1] = "Casters / healers without Mana Spring." end
    if roles.TANK and not has.PALADIN and ctx and ctx.paladins then notes[#notes + 1] = "Tanks without a paladin: no Devotion Aura." end
    if phys >= 3 and not has.PALADIN and ctx and ctx.paladins and not roles.TANK then notes[#notes + 1] = "Melee without a paladin aura." end
    return buffs, notes
end

---------------------------------------------------------------------------
-- Použiť plán v hernom raide: po jednom presune, kým nie sú všetci v svojej skupine
---------------------------------------------------------------------------
local applying
function G:CanApply()
    if not IsInRaid() then return false, "You are not in a raid group." end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return false, "Only the raid leader or an assistant can move players." end
    if InCombatLockdown() then return false, "Not during combat." end
    return true
end

function G:Apply(map, only)
    local ok, err = self:CanApply()
    if not ok then if not only then ns:Print(err, "important") end return end
    if applying then return end
    applying = { map = map, steps = 0, moved = 0, only = only, full = {} }
    self:ApplyStep()
    return true
end

function G:ApplyStep()
    local a = applying
    if not a then return end
    a.steps = a.steps + 1
    local ok, err = self:CanApply()
    if not ok or a.steps > 80 then
        ns:Print("Moving players stopped" .. (err and (": " .. err) or ".") , "important")
        applying = nil
        if G.OnApplyDone then G:OnApplyDone() end
        return
    end
    -- súčasný stav raidu
    local rows, count = {}, {}
    for i = 1, GetNumGroupMembers() do
        local raw, _, sub = GetRaidRosterInfo(i)
        local name = Short(raw)
        if name then
            local target
            for n, g in pairs(a.map) do if ns.SameName(n, name) then target = g break end end
            rows[#rows + 1] = { i = i, name = name, sub = sub, target = target }
            count[sub] = (count[sub] or 0) + 1
        end
    end
    -- predchádzajúci presun ešte server nepotvrdil: počkať (opakovaná výmena by ho vrátila späť)
    if a.wait then
        local w, done = a.wait, true
        for _, r in ipairs(rows) do if r.name == w.name and r.sub ~= w.target then done = false end end
        if not done and w.tries < 8 then
            w.tries = w.tries + 1
            a.steps = a.steps - 1
            C_Timer.After(0.3, function() G:ApplyStep() end)
            return
        end
        a.wait = nil
    end
    for _, r in ipairs(rows) do
        if r.target and r.target ~= r.sub and (not a.only or a.only[r.name]) and not a.full[r.name] then
            local did
            if (count[r.target] or 0) < G.SIZE then
                SetRaidSubgroup(r.i, r.target)
                did = true
            elseif not a.only then
                -- skupina je plná: vymeniť s niekým, kto do nej nepatrí
                local swap
                for _, o in ipairs(rows) do
                    if o.sub == r.target and o.target ~= r.target then swap = o break end
                end
                if swap then SwapRaidSubgroup(r.i, swap.i) did = true end
            end
            if did then
                a.wait = { name = r.name, target = r.target, tries = 0 }
                a.moved = a.moved + 1
                C_Timer.After(0.4, function() G:ApplyStep() end)
                return
            end
            -- nedá sa (plná skupina; Auto groups nehýbe hráčmi, čo už v raide sú): preskočiť, pokračovať ďalej
            a.full[r.name] = r.target
        end
    end
    local fullList = {}
    for n, g in pairs(a.full) do fullList[#fullList + 1] = n .. " (group " .. g .. ")" end
    if #fullList > 0 then
        table.sort(fullList)
        ns:Print("Group full, not moved: " .. table.concat(fullList, ", ") .. ".", "important")
    end
    if a.only then
        if a.moved > 0 then ns:Print(string.format("Moved %d new player%s into the planned group.", a.moved, a.moved == 1 and "" or "s")) end
    else
        ns:Print(a.moved > 0 and string.format("Raid groups applied (%d move%s).", a.moved, a.moved == 1 and "" or "s")
            or "Everyone is already in their group.", "important")
    end
    applying = nil
    if ns.UI then ns.UI:Refresh() end
    if G.OnApplyDone then G:OnApplyDone() end
end

---------------------------------------------------------------------------
-- Auto groups (prepínač v záložke Groups): kto príde do raidu (napr. po Invite signups),
-- ide hneď do svojej naplánovanej skupiny. Ostatných nehýbe.
---------------------------------------------------------------------------
-- plán pre Auto groups: 1) to, čo je práve v záložke Groups (aj neuložené zmeny),
-- 2) uložený plán raidu vybraného v GuildSR, 3) najbližší otvorený raid s plánom skupín
function G:CurrentPlan()
    local UI = ns.UI
    local d = UI and UI.gbDraft
    if d and type(d.map) == "table" and next(d.map) then
        local r = ns:GetRaid(d.raidId)
        if r and r.status ~= "closed" then return d.map end
    end
    local sel = UI and UI.selectedRaid and ns:GetRaid(UI.selectedRaid)
    if sel and sel.status ~= "closed" and type(sel.groups) == "table" and next(sel.groups) then return sel.groups end
    local now, best, bd = ns.Now(), nil, nil
    for _, r in pairs(ns:S().raids) do
        if r.status ~= "closed" and type(r.groups) == "table" and next(r.groups) then
            local dd = math.abs(now - (ns.RaidDate(r) or 0))
            if dd < 24 * 3600 and (not bd or dd < bd) then best, bd = r, dd end
        end
    end
    return best and best.groups
end

-- seen: kto už bol v skupine (aj v partii, aby sa po prerobení na raid nezabudlo na prvých pozvaných)
-- pending: noví hráči, ktorých ešte treba presunúť (napr. počas boja alebo kým beží iný presun)
local seen, wasParty, pending = nil, false, {}
local lastNote = {}
local function Note(key, msg)
    if GetTime() - (lastNote[key] or -999) < 60 then return end
    lastNote[key] = GetTime()
    ns:Print("Auto groups: " .. msg)
end

function G:AutoTry()
    if not next(pending) then return end
    if not (GuildSRDB.ui and GuildSRDB.ui.autoGroups) or not IsInRaid() then wipe(pending) return end
    -- nie som leader / assist: potichu (napr. v cudzom raide)
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then wipe(pending) return end
    if InCombatLockdown() or applying then return end -- skúsi sa znova po boji / po dokončení presunu
    local map = self:CurrentPlan()
    if not map then
        wipe(pending)
        Note("noplan", "no group plan for an open raid - plan the groups in the Groups tab.")
        return
    end
    local missing = {}
    for n in pairs(pending) do
        local planned
        for pn in pairs(map) do if ns.SameName(pn, n) then planned = true break end end
        if not planned then pending[n] = nil missing[#missing + 1] = n end
    end
    if #missing > 0 then
        table.sort(missing)
        ns:Print("Auto groups: not in the group plan, left where the game put them: " .. table.concat(missing, ", ") .. ".")
    end
    if not next(pending) then return end
    local only = {}
    for n in pairs(pending) do only[n] = true end
    if self:Apply(map, only) then wipe(pending) end
end

function G:OnApplyDone()
    if next(pending) then C_Timer.After(0.5, function() G:AutoTry() end) end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("GROUP_ROSTER_UPDATE")
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
local queued
watch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if next(pending) then C_Timer.After(1, function() G:AutoTry() end) end
        return
    end
    if queued then return end
    queued = true
    C_Timer.After(1.5, function()
        queued = false
        if not IsInGroup() then seen, wasParty = nil, false wipe(pending) return end
        local me = ns.PlayerName and ns.PlayerName()
        local now = {}
        if IsInRaid() then
            for i = 1, GetNumGroupMembers() do
                local raw = GetRaidRosterInfo(i)
                local n = raw and ns.Short(raw)
                if n and not ns.IsSecret(n) then now[n] = true end
            end
        else
            for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
                local raw = UnitExists(unit) and GetUnitName(unit, true)
                local n = raw and ns.Short(raw)
                if n and not ns.IsSecret(n) then now[n] = true end
            end
        end
        local fromParty = IsInRaid() and wasParty
        local fresh = {}
        for n in pairs(now) do
            -- práve prerobené z partie na raid: aj prví pozvaní (okrem mňa) sú "noví"
            if (seen and not seen[n]) or (fromParty and not (me and ns.SameName(n, me))) then fresh[n] = true end
        end
        seen, wasParty = now, not IsInRaid()
        for n in pairs(pending) do if not now[n] then pending[n] = nil end end -- medzitým odišiel
        if not IsInRaid() then return end
        if not (GuildSRDB.ui and GuildSRDB.ui.autoGroups) then return end
        for n in pairs(fresh) do pending[n] = true end
        G:AutoTry()
    end)
end)
