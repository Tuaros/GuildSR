-- GuildSR - SR cez šepot (pre hráčov bez addonu)
--
-- Hráč pošle šepot officerovi, ktorý má addon:
--   !sr Felstriker              pridá item do SR (hľadá podľa mena, stačí časť mena)
--   !sr [item link]             pridá item podľa linku (shift-klik)
--   !sr ubrs Felstriker         ak je otvorených viac raidov, dá sa určiť inštancia
--   !sr remove Felstriker       odoberie item zo SR
--   !sr clear                   zmaže všetky SR (v otvorených raidoch)
--   !sr list                    pošle späť aktuálne SR a body
--   !sr help                    nápoveda
-- Odpovedá iba officer, ktorému šepot prišiel (šepot dostane vždy len jeden človek).
local ADDON, ns = ...

local W = {}
ns.Whisper = W

local INSTANCE_WORDS = {
    hyjal = "HYJAL", hs = "HYJAL",
    barrow = "BARROW", bd = "BARROW", barrowdeeps = "BARROW",
    ony = "ONYXIA", onyxia = "ONYXIA", onyxias = "ONYXIA",
    ubrs = "UBRS", brs = "UBRS",
    strat = "STRAT", stratholme = "STRAT",
    scholo = "SCHOLO", scholomance = "SCHOLO", sholo = "SCHOLO",
}

local function SendWhisper(msg, target)
    local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    fn(msg, "WHISPER", nil, target)
end
ns.SendWhisper = SendWhisper

local rawFor = {} -- meno -> meno s realmom (odpoveď musí ísť na celé meno)
local function Reply(target, msg)
    target = rawFor[target] or target
    -- WoW chat správa má limit 255 znakov
    if #msg > 250 then msg = msg:sub(1, 247) .. "..." end
    SendWhisper("[GuildSR] " .. msg, target)
end

local function ItemText(id)
    local _, link = ns.ItemInfo(id)
    return link or (ns.Loot:ItemName(id) or ("item " .. id))
end

-- Môže tento hráč posielať SR šepotom? (člen guildy alebo hráč v mojej skupine)
local function Allowed(name)
    if ns.roster[name] then return true end
    if IsInGroup() then
        for i = 1, GetNumGroupMembers() do
            local n
            if IsInRaid() then n = GetRaidRosterInfo(i) else n = UnitName(i < GetNumGroupMembers() and ("party" .. i) or "player") end
            if ns.Short(n) == name then return true end
        end
    end
    return false
end

-- Otvorené raidy, voliteľne iba pre jednu inštanciu
local function CandidateRaids(instFilter)
    local out = {}
    for _, r in ipairs(ns:OpenRaids()) do
        if not instFilter or r.instance == instFilter then table.insert(out, r) end
    end
    return out
end

-- Nájde item podľa linku alebo mena v daných raidoch.
-- Vráti raid, itemID alebo nil + chybovú hlášku.
local function FindItem(text, raids)
    local linkID = text:match("item:(%d+)")
    local query = strtrim(text):lower()
    local exact, partial = {}, {}
    for _, r in ipairs(raids) do
        for _, e in ipairs(ns.Loot:GetItems(r.instance)) do
            if linkID then
                if e.id == tonumber(linkID) then table.insert(exact, { raid = r, id = e.id }) end
            else
                local nm = (ns.Loot:ItemName(e.id) or ""):lower()
                if nm == query then
                    table.insert(exact, { raid = r, id = e.id })
                elseif query ~= "" and nm:find(query, 1, true) then
                    table.insert(partial, { raid = r, id = e.id })
                end
            end
        end
    end
    local list = (#exact > 0) and exact or partial
    if #list == 0 then
        return nil, nil, "no item matches \"" .. text .. "\" in the open raid(s)."
    end
    -- rovnaký item v dvoch raidoch / viac itemov s podobným menom
    local ids = {}
    for _, m in ipairs(list) do ids[m.id] = true end
    local nIds = 0
    for _ in pairs(ids) do nIds = nIds + 1 end
    if nIds > 1 then
        local names = {}
        for id in pairs(ids) do
            if #names < 5 then table.insert(names, ns.Loot:ItemName(id) or tostring(id)) end
        end
        return nil, nil, "more items match \"" .. text .. "\": " .. table.concat(names, ", ") .. ". Be more specific."
    end
    if #list > 1 then
        return nil, nil, "that item is in more open raids. Add the raid, e.g. !sr ubrs " .. text
    end
    return list[1].raid, list[1].id
end

local function ApplySR(raid, name, items)
    -- whisper sa aplikuje s officerom ako odosielateľom -> zámok musíme overiť tu
    if raid.status == "locked" and not ns:IsOfficer(name) then return false, "SRs are locked" end
    if raid.status == "closed" then return false, "raid is closed" end
    return ns:DoOp({ op = "sr", id = raid.id, name = name, items = items })
end

local function SRLine(raid, name)
    local st = ns:S()
    local sr = raid.sr[name] or {}
    local parts = {}
    for _, id in ipairs(sr) do
        table.insert(parts, ItemText(id) .. " (+" .. ns.Points.Get(st, name, raid.instance, id) .. ")")
    end
    return string.format("%s: %s [%d/%d]%s", ns.Loot:InstanceName(raid.instance),
        #parts > 0 and table.concat(parts, ", ") or "no SR", #sr, raid.srCount,
        raid.status == "locked" and " (locked)" or "")
end

local HELP = {
    "SR by whisper: !sr <item name or link> adds an item, !sr remove <item>, !sr clear, !sr list.",
    "More open raids? Add the raid: !sr hyjal / barrow / ony / ubrs / strat / scholo <item>.",
}

function W:Handle(msg, sender)
    local rest = msg:match("^%s*![sS][rR]%s*(.-)%s*$")
    if not rest then return end
    if GuildSRDB.ui.whisperSR == false then return end
    -- PUG session: SR ide do PUGu, môže ho poslať ktokoľvek
    if ns.Pug:Active() then
        ns.Pug:HandleWhisper(rest, sender, function(m) Reply(sender, m) end)
        return
    end
    if not ns:IsOfficer() then return end
    if not Allowed(sender) then
        Reply(sender, "only guild members or players in my group can SR.")
        return
    end

    local lower = rest:lower()
    if lower == "" or lower == "help" or lower == "?" then
        for _, line in ipairs(HELP) do Reply(sender, line) end
        return
    end

    -- voliteľná inštancia na začiatku: "!sr ubrs ..."
    local first, after = rest:match("^(%S+)%s*(.-)$")
    local instFilter = first and INSTANCE_WORDS[first:lower()]
    if instFilter then rest = after or "" lower = rest:lower() end

    local raids = CandidateRaids(instFilter)
    if #raids == 0 then
        Reply(sender, instFilter and ("no open raid for " .. ns.Loot:InstanceName(instFilter) .. ".") or "there is no open raid right now.")
        return
    end

    if lower == "list" or lower == "" then
        for _, r in ipairs(raids) do Reply(sender, SRLine(r, sender)) end
        return
    end

    if lower == "clear" then
        local cleared = 0
        for _, r in ipairs(raids) do
            if r.sr[sender] then
                local ok, err = ApplySR(r, sender, {})
                if ok then cleared = cleared + 1 else Reply(sender, ns.Loot:InstanceName(r.instance) .. ": " .. tostring(err)) end
            end
        end
        Reply(sender, cleared > 0 and "your SRs were cleared." or "you have no SR to clear.")
        return
    end

    local removeText = rest:match("^[rR][eE][mM][oO][vV][eE]%s+(.+)$") or rest:match("^[dD][eE][lL]%s+(.+)$")
    if removeText then
        local raid, id, err = FindItem(removeText, raids)
        if not raid then Reply(sender, err) return end
        local new, found = {}, false
        for _, x in ipairs(raid.sr[sender] or {}) do
            if x == id then found = true else table.insert(new, x) end
        end
        if not found then Reply(sender, ItemText(id) .. " is not in your SR.") return end
        local ok, e2 = ApplySR(raid, sender, new)
        Reply(sender, ok and ("removed. " .. SRLine(raid, sender)) or tostring(e2))
        return
    end

    -- pridanie: môže byť viac itemov (linky alebo mená oddelené čiarkou)
    local pieces = {}
    if rest:find("|Hitem:") then
        for id in rest:gmatch("|Hitem:(%d+)") do table.insert(pieces, "item:" .. id) end
    else
        for part in rest:gmatch("[^,;]+") do
            part = strtrim(part)
            if part ~= "" then table.insert(pieces, part) end
        end
    end
    if #pieces == 0 then
        for _, line in ipairs(HELP) do Reply(sender, line) end
        return
    end

    local changed = {}
    for _, piece in ipairs(pieces) do
        local raid, id, err = FindItem(piece, raids)
        if not raid then
            Reply(sender, err)
        else
            local cur = ns.DeepCopy(raid.sr[sender] or {})
            local has = false
            for _, x in ipairs(cur) do if x == id then has = true end end
            if has then
                Reply(sender, ItemText(id) .. " is already in your SR.")
            elseif #cur >= raid.srCount then
                Reply(sender, string.format("your SR is full (%d/%d). Use !sr remove <item> first. %s",
                    #cur, raid.srCount, SRLine(raid, sender)))
            else
                table.insert(cur, id)
                local ok, e2 = ApplySR(raid, sender, cur)
                if ok then changed[raid.id] = raid else Reply(sender, tostring(e2)) end
            end
        end
    end
    for _, raid in pairs(changed) do
        Reply(sender, "OK! " .. SRLine(raid, sender))
        if GuildSRDB.ui.notifySR ~= false then
            ns:Print(sender .. " set SR by whisper: " .. SRLine(raid, sender))
        end
    end
end

-- Officer: oznámenie do raidu, ako si dať SR
local KEYWORD = { HYJAL = "hyjal", BARROW = "barrow", ONYXIA = "ony", UBRS = "ubrs", STRAT = "strat", SCHOLO = "scholo" }

function W:Announce(raid)
    local me = ns.PlayerName()
    local SendChat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local open = ns:OpenRaids()
    if not raid or raid.status == "closed" then
        ns:Print("Select an open raid first.", "important")
        return
    end
    if raid.status == "locked" then
        ns:Print("|cffff8040Note: SRs for this raid are locked - players cannot add items now.|r", "important")
    end

    local headline = string.format("SR open: %s (%d SR) - whisper %s: !sr <item>",
        ns.Loot:InstanceName(raid.instance), raid.srCount, me)
    local details = string.format("[GuildSR] Whisper %s: !sr <item name or link> | !sr list | !sr remove <item> | !sr help. Addon users: /gsr", me)
    local multi
    if #open > 1 then
        local words = {}
        for _, r in ipairs(open) do table.insert(words, KEYWORD[r.instance] or r.instance:lower()) end
        multi = string.format("[GuildSR] %d raids open - add the raid name: !sr %s <item>", #open, table.concat(words, "/"))
    end

    local ch = ns.Comm:GroupChannel()
    if ch == "RAID" and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        SendChat(headline, "RAID_WARNING")
        SendChat(details, "RAID")
        if multi then SendChat(multi, "RAID") end
    elseif ch then
        if ch == "RAID" then ns:Print("You need lead or assist for /rw - posting to raid chat instead.", "important") end
        SendChat("[GuildSR] " .. headline, ch)
        SendChat(details, ch)
        if multi then SendChat(multi, ch) end
    elseif IsInGuild() then
        SendChat("[GuildSR] " .. headline, "GUILD")
        SendChat(details, "GUILD")
        if multi then SendChat(multi, "GUILD") end
        ns:Print("Not in a group - posted to guild chat.", "important")
    else
        ns:Print("Not in a group or guild.", "important")
    end
end

ns:On("CHAT_MSG_WHISPER", function(msg, sender)
    if type(msg) ~= "string" or ns.IsSecret(msg) or ns.IsSecret(sender) then return end
    if not msg:find("^%s*![sS][rR]") then return end
    local name = ns.Short(sender)
    if not name or name == ns.PlayerName() then return end
    -- iný realm: v guild režime nie (meno by sa mohlo zhodovať s naším členom), v PUG-u áno
    if ns.IsForeign(sender) and not ns.Pug:Active() then return end
    rawFor[name] = sender
    W:Handle(msg, name)
end)

-- Skryť príkazy "!sr" a odpovede addonu v chate officera, nech to nezahlcuje
local function FilterIncoming(_, _, msg)
    if GuildSRDB and GuildSRDB.ui.hideWhispers and type(msg) == "string" and not ns.IsSecret(msg)
        and msg:find("^%s*![sS][rR]") and (ns:IsOfficer() or ns.Pug:Active()) then
        return true
    end
end
local function FilterOutgoing(_, _, msg)
    if GuildSRDB and GuildSRDB.ui.hideWhispers and type(msg) == "string" and not ns.IsSecret(msg)
        and msg:find("^%[GuildSR%]") then
        return true
    end
end
local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
if addFilter then
    addFilter("CHAT_MSG_WHISPER", FilterIncoming)
    addFilter("CHAT_MSG_WHISPER_INFORM", FilterOutgoing)
end
