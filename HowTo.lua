-- GuildSR - "How to" sprievodca
-- Ukáže sa sám pri prvom spustení addonu (raz na účet), potom cez Help v ľavej lište alebo /gsr help.
-- Témy: Start, Raider, Rolls, PUG, Officer, Raid tools.
local ADDON, ns = ...

local H = {}
ns.HowTo = H

local Y = "|cffffd100" -- nadpis
local G = "|cff66ff66" -- tlačidlo / príkaz
local E = "|r"
local function btn(t) return G .. t .. E end

H.TOPICS = {
    { key = "start", label = "Start", icon = "Interface\\AddOns\\GuildSR\\Media\\GuildSR", text = {
        Y .. "Welcome to GuildSR" .. E,
        "GuildSR handles soft reserves (SR), raid signups, attendance, rolls and loot for your guild - all inside the game.",
        "",
        Y .. "The main idea" .. E,
        "Reserve the same item raid after raid and you get a bonus on your roll for it: +100 for every raid you attend. After 10 raids in a row you roll with +900.",
        "Late costs 50, a no-show costs 100, two absences in a row reset the bonus, and winning the item resets it.",
        "",
        Y .. "Open the window" .. E,
        "Type " .. btn("/gsr") .. ", click the minimap button, or set a key in " .. btn("Settings") .. " (Open GuildSR key).",
        "",
        Y .. "The tabs (left bar)" .. E,
        btn("My SR") .. " - pick the raid and reserve your items.",
        btn("Signups") .. " - tell the raid lead if you are coming.",
        btn("Raid") .. " - attendance and raid tools for officers.",
        btn("Groups") .. " - the raid groups: see which group you are in.",
        btn("Loot") .. " - every drop of the raid and who got it.",
        btn("Points") .. " - everyone's bonus and who is next for each item.",
        btn("Officer") .. " - plan raids, rules and guild data (officers only).",
        btn("PUG") .. " - soft reserve for groups from the world.",
        btn("Events") .. " - guild events: raffles, duel cups, death roll, quizzes, races.",
        "",
        "Pick a topic on the left to learn more. You can open this guide again any time with " .. btn("Help") .. " in the left bar or " .. btn("/gsr help") .. ".",
    } },
    { key = "raider", label = "Raider", icon = "Interface\\Icons\\INV_Misc_Note_01", text = {
        Y .. "1. Sign up" .. E,
        "Open " .. btn("Signups") .. ", pick your spec and press " .. btn("Sign up") .. ". You can also choose Tentative, Bench OK or Can't come (with a reason).",
        "The number next to your name is your signup order. Changing your role or spec keeps your place.",
        "",
        Y .. "2. Reserve your items" .. E,
        "Open " .. btn("My SR") .. ", pick the raid date, find the item (search or browse the bosses) and press " .. btn("+ Reserve") .. ". Then press " .. btn("Submit SR") .. ".",
        "You get a confirmation when the data owner receives it - also later, if they are offline now.",
        "Keep reserving the same item to build up your bonus. Switching to another item loses the bonus of the old one.",
        "Click " .. btn("Your reserves") .. " at the bottom of My SR to see your reserved items (and remove one).",
        "",
        Y .. "3. Item tooltips" .. E,
        "Hover any item: GuildSR shows how many players reserved it, your bonus and the highest bonus. Turn it off in " .. btn("Settings") .. " if you don't want it.",
        "",
        Y .. "No addon?" .. E,
        "Friends without GuildSR can whisper an officer: " .. btn("!sr <item>") .. ", " .. btn("!sr list") .. ", " .. btn("!signup tank / heal / melee / ranged") .. ".",
    } },
    { key = "rolls", label = "Rolls", icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up", text = {
        Y .. "When an item is rolled" .. E,
        "A roll window opens with a countdown. If you reserved the item, your roll is done for you and your bonus is added.",
        "Everyone else picks:",
        btn("Main spec (100)") .. " - you need it for your main spec.",
        btn("Off spec (99)") .. " - for your other spec.",
        btn("Gold (98)") .. " - you only want to sell it.",
        "",
        Y .. "Priority" .. E,
        "SR (roll + bonus) > main spec > off spec > gold. Ties get a reroll.",
        "If your guild uses the " .. btn("+1 rule") .. ": once you win an item with a main spec roll, your next main spec rolls in that raid come after everyone else's (still before off spec).",
        "Players without the addon use " .. btn("/roll 100") .. ", " .. btn("/roll 99") .. " or " .. btn("/roll 98") .. ".",
        "",
        Y .. "Getting the item" .. E,
        "The winner gets the item from the corpse (master loot) or by trade from the collector. GuildSR puts it into the trade window by itself.",
    } },
    { key = "groups", label = "Groups", icon = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude", text = {
        Y .. "Your group" .. E,
        "The " .. btn("Groups") .. " tab shows the raid groups planned for the raid. Your group is highlighted, and you get a message when the plan is saved.",
        "",
        Y .. "Plan the groups (raid lead)" .. E,
        "Drag a player from the list into a group (or click the player, then the group). Right-click sends them back to the list.",
        btn("Auto") .. " builds the groups from the buffs that reach only the party: tanks and melee with a paladin, casters with a healer or elemental shaman (Mana Spring) and the shadow priest, healers together. " .. btn("Ideas...") .. " has other layouts.",
        "Not everyone signed up yet? Drag a " .. btn("spec icon") .. " (top right) into a group to plan a slot for that spec.",
        "Turn on " .. btn("Auto groups") .. " and everyone who joins the raid (for example after Invite signups) goes straight into their group - from the plan you see in the Groups tab, saved or not. Chat says why if someone can't be moved.",
        btn("Save & share") .. " shows everyone their group. " .. btn("From raid") .. " takes the current game groups. " .. btn("Apply to raid") .. " moves the players in the game raid (raid leader or assistant, not in combat).",
        "",
        Y .. "The buff cells" .. E,
        "Under each group: gold frame = only this group (Mana Spring / Mana Tide / Healing Stream, paladin aura, Dark Inspiration, Blood Pact), blue = whole raid (Battle Shout, Windfury, Strength of Earth, Leader of the Pack / Moonkin, Trueshot, Fortitude, Mark of the Wild, Blessings, Arcane Intellect), red = debuff on the boss. Hover an icon to see who gives it.",
        "The note cell says what is missing, for example casters without Mana Spring or tanks without Devotion Aura.",
    } },
    { key = "pug", label = "PUG", icon = "Interface\\Icons\\INV_Misc_GroupNeedMore", text = {
        Y .. "Soft reserve for a group from the world" .. E,
        "PUG mode is local: nothing is sent to your guild and guild points don't change.",
        "",
        Y .. "As the PUG leader" .. E,
        "1. Open " .. btn("PUG") .. " and press " .. btn("Import") .. " (softres.it export) or pick the instance and start a session.",
        "2. Post the rules to the raid. Players whisper you " .. btn("!sr <item>") .. " or reserve in My SR if they have GuildSR.",
        "3. " .. btn("Lock SR") .. " before the first boss.",
        "4. Roll and award items like in a guild raid. Hard reserves go to the player without a roll.",
        "",
        Y .. "As a PUG member" .. E,
        "If you have GuildSR, the PUG shows in your " .. btn("My SR") .. " tab and you get the roll window.",
    } },
    { key = "events", label = "Events", icon = "Interface\\Icons\\INV_Misc_Ticket_Darkmoon_01", text = {
        Y .. "Guild events" .. E,
        "The " .. btn("Events") .. " tab lists raffles, duel cups, death roll nights, quizzes, races and more. Pick one and press " .. btn("Sign up") .. ".",
        "Event points are a separate pool with seasons (" .. btn("Season ladder") .. ") - they never change SR points, raids or loot.",
        "",
        Y .. "Who runs events" .. E,
        "Officers and " .. btn("Event hosts") .. " (a list of names officers keep in the addon) can press " .. btn("New event") .. ", pick a template and fill in a few fields.",
        "Only the host changes, starts and finishes their event. Officers can't change someone else's event; the data owner or the GM can only cancel it, give it to another host or delete it.",
        "The host starts the event, and " .. btn("Finish") .. " gives the event points and writes the prize gold owed. Tick it off with " .. btn("Paid") .. " in the Season ladder.",
        "The host's addon posts reminders to guild chat 1 hour before and at the start.",
        "",
        Y .. "The templates" .. E,
        btn("Raffle") .. " - tickets bought by trading gold to the host (the host's addon asks whether to count it), plus free tickets the host switches on: raids, on time, bench, flask and world buffs at the ready check, other events, given by hand. The draw is a /roll everyone sees.",
        btn("Death roll") .. " - tables of 4-5 roll down from 1000, whoever rolls 1 is out, table winners meet at the final. The host's addon checks the turn and the range.",
        btn("Duel cup") .. " - a bracket; the host's addon reads each duel result from the game.",
        btn("Quiz") .. " - questions in guild chat, answer A-D in the Events tab or whisper the host " .. btn("!a B") .. ".",
        btn("Leveling race") .. " - levels from the guild roster. " .. btn("Fishing derby") .. " - your addon counts your fish.",
        btn("Checkpoint race") .. ", " .. btn("Treasure hunt") .. " and " .. btn("Hide & seek") .. " use your position (outdoors only) - sign up and your addon does the rest.",
    } },
    { key = "officer", label = "Officer", icon = "Interface\\Icons\\INV_Misc_Gear_01", text = {
        Y .. "Who changes the data" .. E,
        "The GM picks one " .. btn("Data owner") .. " (Officer tab). Only the data owner plans and closes raids and changes points; everyone else gets the data from them.",
        "If the data owner can't come, another officer takes over the raid: Raid tab -> Raid lead -> Take over this raid.",
        "Officers can ask the data owner for fresh data with " .. btn("Request data") .. " (both must be online).",
        "",
        Y .. "Before the raid" .. E,
        "1. Officer tab -> " .. btn("Plan a raid") .. " (instance, date, time, number of SRs).",
        "2. Raid tab -> " .. btn("Announce SR") .. " so everyone knows how to reserve.",
        "   Signed up in Discord with Raid-Helper? Signups tab -> " .. btn("Import from Raid-Helper") .. ".",
        "   Discord names that are not character names: pair them once in " .. btn("Discord names") .. " (Signups tab) - it is remembered and shared with the officers.",
        "3. Signups tab -> " .. btn("Invite signups") .. " invites everyone who signed up and is online. Groups tab -> plan and " .. btn("Apply to raid") .. ".",
        "4. A few minutes before the start: " .. btn("Sync SRs") .. ". SRs lock by themselves 2 minutes after the start (rule Auto lock SR), or press " .. btn("Lock SR") .. ".",
        "   Planned raids -> " .. btn("Edit") .. " changes the SR per player and the +1 main spec rule for one raid.",
        "   Not enough players? Raid tab -> " .. btn("Move") .. " (or Edit -> Move to another day) moves the raid to another day. Signups and SRs stay.",
        "",
        Y .. "Raid groups" .. E,
        "Groups tab: " .. btn("Auto") .. " or " .. btn("Ideas...") .. " splits everyone into groups (or drag players by hand), " .. btn("Save & share") .. " shows everyone their group, " .. btn("Apply to raid") .. " moves the players in the game raid.",
        "",
        Y .. "During the raid" .. E,
        btn("Group = Present") .. " marks everyone in your group. Signups tab -> " .. btn("Apply to attendance") .. ". Set Late, Bench and No-show by hand.",
        "When you lead the raid and its start time comes, GuildSR asks how you hand out the loot: master loot (you) or a collector (" .. btn("/gsr loot") .. " asks again).",
        "Loot tab: pick a " .. btn("Collector") .. " (or none for need / greed) and the roll time. Try " .. btn("Test roll") .. " first - nothing is posted or changed.",
        "Roll items from the loot list or with Alt+click, then " .. btn("Award") .. ".",
        "",
        Y .. "After the raid" .. E,
        btn("Close raid") .. " calculates the points. Backups are made by themselves (Officer tab -> Backups).",
        "",
        Y .. "Fixing points after the raid" .. E,
        "Attendance can't be changed once the raid is closed, but points can (the GM, or the officer running a raid of that instance):",
        "1. " .. btn("Points") .. " tab -> pick the instance -> click the item.",
        "2. Next to the player press " .. btn("Edit") .. ".",
        "3. Leave the box " .. Y .. "empty" .. E .. " = the bonus is removed, as if the player had never had it (a fresh start, no penalty). Or type the right number.",
        "Do it for each item the player reserved. Don't type 0 for a fresh start: 0 means they already collect points for the item. The change goes to the whole guild and the log records who made it.",
    } },
    { key = "tools", label = "Raid tools", icon = "Interface\\RaidFrame\\ReadyCheck-Ready", text = {
        Y .. "Raid control panel" .. E,
        "For the party / raid leader and assistants: a panel at the edge of the screen. Click its tab to hide it. To move it open the game's Edit Mode and drag it to any edge. Each Edit Mode layout keeps its own position.",
        "Buttons: Ready check, Pull 10, Pull 5, Stop pull, Role poll, Raid cooldowns, Break, GuildSR, and the Unit marks and Ground marks sections.",
        "",
        Y .. "Ready check with buffs" .. E,
        "Ready check opens an overview of everyone's food, flask, weapon buff, class buffs and world buffs. An empty cell = missing. It closes by itself when the ready check ends.",
        "",
        Y .. "Break" .. E,
        "Pick the minutes and everyone with GuildSR sees a countdown bar. Click Break again to change or cancel it.",
        "",
        Y .. "Raid cooldowns" .. E,
        "Turn on " .. btn("Show the raid cooldowns window") .. " in Settings: battle res, Ankh, Soulstone and Divine Intervention of the group, Ready or the time left. Players need GuildSR to show their cooldown (otherwise ?).",
        "The " .. btn("gear") .. " on the window chooses which cooldowns to track. Move the window in the game's Edit Mode (also the break bar).",
        "",
        Y .. "Buff assignments" .. E,
        "The " .. btn("Buff assignments") .. " button (or " .. btn("/gsr assign") .. ", or Buffs in the Groups tab) opens who gives which buff: paladin Blessing, aura and judgement, shaman totems, warlock curses, sunder, and Fortitude / Mark of the Wild / Intellect by groups.",
        btn("Auto") .. " fills it in from the groups, click any cell to change it, " .. btn("Save & share") .. " shows it to everyone (each player gets a message with their own buffs), " .. btn("Announce") .. " posts it to raid chat. No planned raid? Pick " .. btn("Current group") .. " at the top for the raid or party you are in now.",
        "",
        Y .. "Commands" .. E,
        btn("/gsr rc") .. " ready check, " .. btn("/gsr buffs") .. " buff overview, " .. btn("/gsr break") .. " break, " .. btn("/gsr panel") .. " show the panel, " .. btn("/gsr cd") .. " raid cooldowns.",
    } },
}

function H:Create()
    if self.frame then return end
    local UI = ns.UI
    local W, C = UI.W, UI.W.C
    local f = W.Window("GuildSRHowToFrame", 640, 480, "HOW TO USE GUILDSR")
    f:Hide()
    self.frame = f

    -- témy vľavo
    self.tabs = {}
    for i, t in ipairs(self.TOPICS) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(130, 32)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -40 - (i - 1) * 36)
        W.Skin(b, C.panel2, C.border2)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(22, 22)
        b.icon:SetPoint("LEFT", 6, 0)
        b.icon:SetTexture(t.icon)
        b.label = W.Label(b, t.label, "GameFontHighlight")
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
        b:SetScript("OnClick", function() H:Show(t.key) end)
        self.tabs[t.key] = b
    end

    -- text vpravo (posúvateľný)
    local sf = W.Scroll(f)
    sf:SetPoint("TOPLEFT", f, "TOPLEFT", 156, -40)
    sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 50)
    self.scroll = sf
    local txt = sf.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    txt:SetPoint("TOPLEFT", 4, -2)
    txt:SetWidth(450)
    txt:SetJustifyH("LEFT")
    txt:SetJustifyV("TOP")
    txt:SetSpacing(3)
    self.text = txt

    -- dole: predchádzajúca / ďalšia téma, otvoriť GuildSR
    self.prev = W.Btn(f, "< Back", 90, function() H:Step(-1) end)
    self.prev:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 156, 14)
    self.next = W.Btn(f, "Next >", 90, function() H:Step(1) end, "primary")
    self.next:SetPoint("LEFT", self.prev, "RIGHT", 8, 0)
    local open = W.Btn(f, "Open GuildSR", 120, function()
        f:Hide()
        if UI.frame and UI.frame:IsShown() then return end
        UI:Toggle()
    end)
    open:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
    -- jazyk návodu (rovnaké nastavenie ako Settings -> Language)
    self.langBtn = W.Btn(f, ns.LangLabel(), 110, function(btn)
        local items = {}
        for _, l in ipairs(ns.LANGS) do
            items[#items + 1] = { text = l.label, checked = ns.Lang() == l.key, fn = function() ns.SetLang(l.key) H:Show(H.current) end }
        end
        UI:ShowMenu(btn, items)
    end)
    self.langBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 14)
end

-- pri otvorení: vpravo vedľa hlavného okna (zarovnané dole), inak v strede obrazovky
function H:Place()
    ns.UI:DockBeside(self.frame, "BOTTOM")
end

-- téma v zvolenom jazyku (Settings -> Language); chýbajúci preklad = anglicky
function H:Local(t)
    local tr = self.LANG and self.LANG[ns.Lang()] and self.LANG[ns.Lang()][t.key]
    return (tr and tr.label) or t.label, (tr and tr.text) or t.text
end

function H:Index(key)
    for i, t in ipairs(self.TOPICS) do if t.key == key then return i end end
    return 1
end

function H:Step(d)
    local i = self:Index(self.current) + d
    if i < 1 or i > #self.TOPICS then return end
    self:Show(self.TOPICS[i].key)
end

function H:Show(key)
    self:Create()
    local W = ns.UI.W
    local i = self:Index(key)
    local t = self.TOPICS[i]
    self.current = t.key
    for _, tt in ipairs(self.TOPICS) do
        local b = self.tabs[tt.key]
        if b then ns.SetFitText(b.label, (self:Local(tt))) end
    end
    ns.SetFitButton(self.langBtn, ns.LangLabel())
    for k, b in pairs(self.tabs) do
        local on = k == t.key
        local a = ns.UI:Accent()
        if on then W.SetBorderColor(b, a) else W.SetBorderColor(b, W.C.border2) end
        b.label:SetTextColor(on and 1 or 0.75, on and 1 or 0.75, on and 1 or 0.75)
    end
    local _, text = self:Local(t)
    ns.SetFitText(self.text, table.concat(text, "\n"))
    self.scroll.content:SetSize(460, (self.text:GetStringHeight() or 300) + 12)
    self.scroll:SetVerticalScroll(0)
    if self.scroll.UpdateThumb then self.scroll:UpdateThumb() end
    self.prev:SetEnabled(i > 1)
    self.next:SetEnabled(i < #self.TOPICS)
    if not self.frame:IsShown() then self:Place() end
    self.frame:Show()
end

function H:Toggle(key)
    self:Create()
    if self.frame:IsShown() and not key then self.frame:Hide() return end
    self:Show(key or self.current or "start")
end

-- pri prvom spustení (raz na účet) sa sprievodca otvorí sám
ns:On("GSR_READY", function()
    GuildSRDB.ui = GuildSRDB.ui or {}
    if GuildSRDB.ui.howtoSeen then return end
    C_Timer.After(8, function()
        if InCombatLockdown and InCombatLockdown() then return end -- nabudúce
        GuildSRDB.ui.howtoSeen = true
        H:Show("start")
    end)
end)
