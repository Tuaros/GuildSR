# Changelog

## v0.8.1 (in progress)

- New players see the planned raids and guild events even when the data owner is offline: if at least 5 online players and 70% of those who answer have the same schedule, one of them sends it (raids: instance, date and SR count; events: type, time, host, prize - no SRs, sign-ups, points or history). The schedule is checked against what the majority has. The player can sign up and reserve right away; SRs, sign-ups, points and history come from the data owner when they are online.
- Events: only the host changes, starts and finishes their event (officers no longer can). The data owner or the GM can only cancel it, give it to another host (... › Give to another host) or delete it.
- Help: the raffle text says the host's addon asks before counting traded gold.
- Event changes made while the data owner was offline are resent only when the owner's events differ, and changes the owner already has are dropped (fewer messages when the owner logs in).
- A cancelled event stays cancelled. The data owner or GM can cancel or hand over only planned or running events, and can't hand an event to themselves.
- Fixes: an old sign-up resent after leaving an event no longer signs the player up again; a big schedule is shortened so it still fits; a cancel or hand-over by the data owner / GM that crosses a change by the old host ends the same for everyone; a host's delete made while the data owner was offline is no longer lost.
- `/gsr debug` also shows the data owner, the reset epoch and the roster size.

## v0.8.0

- **Guild events**: a new Events tab (under PUG; Officer moved above Help). Raffle, duel cup, death roll, quiz, leveling race, fishing derby, checkpoint race, treasure hunt, hide & seek and custom events. Everyone can sign up; officers and **Event hosts** (a list of names officers keep) create and run them. Events are shared with the guild like raids, and players who were offline get them when they log in.
- **Event points and seasons**: every finished event gives event points (for joining, the winner and 2nd place). The Season ladder shows the season's standings and the prize gold hosts still owe (tick it off with Paid). Event points never change SR points, raids or loot.
- **Raffle**: tickets bought by trading gold to the host (the host's addon asks after each trade whether to count the gold), plus free tickets the host switches on or off: raid attendance, on time, bench, flask and world buffs at the ready check, other guild events, and tickets given by hand with a reason. The draw is a /roll everyone sees; an optional 2nd place.
- **Death roll**: tables of 4-5 players roll down from 1000; the host's addon checks the turn and the range of each /roll, table winners play the final table. Optional buy-in by trade, pot split.
- **Duel cup** (bracket, results from the game's duel message), **quiz** (questions in guild chat, answers in the addon or by whisper "!a B", points and a fastest bonus), **leveling race** (levels from the guild roster), **fishing derby** (each fisher's addon counts their catch), **checkpoint race** and **treasure hunt** (positions checked by the addon, outdoors only), **hide & seek** (hot / cold from the host's addon, works across layers).
- Reminders in guild chat 1 hour before an event and at its start (sent by the host's addon).
- The ready check now stores flask and world buffs with the raid (for raffle tickets).
- Event changes made by an Event host while no officer was online reach the officers when they log in.

## v0.7.4

- **Slovak and Czech**: tooltips and the Help guide can now be in Slovenčina or Čeština. Switch in Settings -> Language, or with the language button at the bottom left of Help. Button and tab names and words like SR, data owner or officer stay in English, so they match what you see in the addon. Chat messages stay in English. The setting is per account and changes nothing for other players.
  Letters the game's main font doesn't have (č, ľ, ť, š, ž, ř, ů, ě...) are drawn with the tooltip font, so they no longer show as squares.
- **Buff assignments**: a new window (Buffs button in the Groups tab, raid control panel button, or /gsr assign) for who gives which buff: paladin Blessing, aura and judgement (Wisdom, Light, Crusader), shaman totems (Earth / Air / Water / Fire), warlock curses, sunder / Demoralizing Shout for the tanks, Faerie Fire, Innervate (and who gets it), and Fortitude / Mark of the Wild / Arcane Intellect split by groups. Auto fills it in from the groups (Windfury, Grace of Air and Strength of Earth reach the whole raid on Forever, so each goes to a different shaman), click any cell to change it. Save & share stores it with the raid like the group plan: everyone with GuildSR can look (only the data owner or the officer running the raid can change it), and each player gets a message with their own buffs. Announce posts it to raid chat so players without GuildSR see it too. Works from your raid, before the raid from the group plan, or for the raid or party you are in right now without any planned raid (Current group - kept only on your computer, share it with Announce).
- Fix: items given by master loot right after a roll stayed **pending** in the Loot tab (the roll ran before the drop was listed, so the award and the drop weren't joined). They are joined now, and GuildSR fixes the raids of the last 45 days by itself when the data owner logs in.
- Fix: GuildSR didn't recognise some raids by the zone name the game gives (for example The Barrow Deeps), so the boss loot wasn't listed when you opened it. Zone names are matched more loosely now, and if the name is still unknown, the open raid whose loot table has the item is used.

## v0.7.3

- **Move a raid to another day**: Raid tab -> Move (or Officer tab -> Planned raids -> Edit -> Move to another day): next day, in 2 days, in a week (same time) or any date and time. Signups and SRs stay. If the raid hasn't started yet, locked SRs open again and lock by themselves at the new time. Everyone with GuildSR gets a chat message, and you can announce the new date in guild chat. GuildSR warns when another raid of the same instance is within 12 hours, or when the raid already has attendance.
- **Loot at the start of the raid**: when you lead the group (raid or party) and the raid's start time comes, GuildSR asks once how you hand out the loot: master loot (you loot the boss, GuildSR gives the items) or a collector (pick the player). It asks only for the raid that belongs to your group, and again after the raid is moved. /gsr loot asks any time.
- **Times**: you plan the raid in your computer's time and everyone sees it in their own time; the server time is shown next to it in Plan a raid and in the Signups tab. In-game calendar events are now created in server time (they were an hour off for players whose time differs from the server).
- Fix: an automatic SR lock no longer makes an old copy of the raid win over newer data from a substitute raid lead.
- Fix: when two copies of a raid were changed in the same second, the one with the award / attendance wins (a member who missed an award got it back only after the next change).
- Players still on v0.7.2 get a moved raid right away too (the data owner sends the whole raid after the move).

## v0.7.2

- **Fewer and smarter addon messages** (tested with a simulated 40-man raid and 80-member guild):
  - Messages are sent within the game's limit (10 at once, then about 1 per second) instead of being retried, in three lanes: rolls, breaks and data changes first (in order), small messages next, big data transfers last.
  - Big data (the whole database) can take longer than 5 minutes to arrive; it is now kept while parts keep coming, so a guild with a long raid history still syncs.
  - When several members log in with old data, the data owner sends it once to the guild instead of to each player separately (before: up to 2 hours of sending before a raid, now a few minutes). Each member gets it at most once, and only counts as sent when it really arrived. An officer no longer re-sends his data to the owner over and over.
  - Sync SRs: SRs that an officer already confirmed are not sent again, so far fewer confirmations.
  - Request fresh data waits until the roll is over.
  - The roll window always gets the real time left; if it arrives late, the roll is extended to at least 5 seconds.
  - Raid cooldowns: no more repeated messages while a cooldown is running.
- Fixes from a full review of the addon:
  - Raid data run by a substitute is taken only from officers (an incomplete copy from a member could remove awards).
  - Undoing a substitute's award after the raid was closed gives the player's points back correctly.
  - Importing a raid from Raid-Helper no longer makes the data look different for everyone (no endless full syncs).
  - A forgotten open raid no longer stops old raids from being cleaned up.
  - Backups when data arrives at most once an hour, so older backups are not pushed out in one evening.
  - Load present also marks players who were set to Can't come or Bench but came anyway.
  - SR lock can't be bypassed with an old SR time.
  - Roll announcement split into two lines (the end was cut off with several SR holders).
  - A player signed up to two parallel raids no longer gets the bench bonus twice.
  - A raid deleted right after creating it stays deleted. Drop detection uses the corpse when the loot source is unknown.
  - Apply to raid waits until the server confirms each move (on a laggy server swaps were undone).
  - Ready check buff window: no Lua error when the game hides a name in combat; off-hand oil check works in every client language.
  - The Blizzard raid manager is shown again only if GuildSR hid it (other addons may hide it).
  - Shift-click on an item filters the Raid tab search. Window size applies to all GuildSR windows. The roll window shows "+N more" with more than 8 players. Apply to raid unlocks after combat.
- Raid control panel: **ground marks look different from unit marks** - tinted background and a frame in the color of the mark on the ground, a small down arrow, and a greenish section box. Clear ground marks is now eight crossed-out colored dots (it no longer looks like the red Cross mark).

## v0.7.1

- **Raid cooldowns** window (Settings: Show the raid cooldowns window, for everyone; also a button on the raid control panel, /gsr cd): druid Rebirth (battle res), shaman Reincarnation (Ankh), warlock Soulstone and paladin Divine Intervention of everyone in the group - Ready or the time left. Players with GuildSR report their exact cooldown and "no Soulstone / no Ankh" in the bags, only when it changes (the game doesn't let addons read the combat log). The small options button on the window chooses which of the four cooldowns to track; turned-off ones, and the whole window turned off in Settings, ignore the messages from the others. Move it in the game's Edit Mode (it shows there with a blue frame).
- The raid control panel, the break bar and the raid cooldowns window move **only in the game's Edit Mode**, and each Edit Mode layout remembers its own positions (a new layout starts from the last one).
- **Auto groups** (Groups tab, left of Apply to raid): when it is ON, everyone who joins the raid - for example after Invite signups - goes straight into their group from the plan in the Groups tab (unsaved changes too), or the saved plan of the selected / nearest open raid. Players joining during combat are moved when it ends; if a player is not in the plan or the group is full, chat says so. Players already in the raid are not moved. OFF: as before.
- Fix: the "blocked from an action only available to the Blizzard UI" popup (the addon no longer touches the combat log). Settings texts no longer run outside the window.
- How To guide: new **Groups** page (your group, planning the groups, Auto, spec slots, Apply to raid, what the buff colors mean). Raider: the Your reserves list. Officer: Discord names, Auto lock SR, Edit on a planned raid (SR per player, +1 rule). Tools: raid cooldowns, Edit Mode moving.

## v0.7.0

- **Group builder** (new **Groups** tab): plan the 8 raid groups for a raid. Players come from the signups (Signed up, Tentative, Bench OK) and from the game raid. Drag a player into a group (or click the player, then the group; right-click sends them back to the list).
  - **Auto** (Smart) builds the groups from the buffs that reach only the party in WoW Forever: tanks and melee with a paladin (Devotion / Retribution Aura), casters and hunters with a shaman (Mana Spring) and the shadow priest (Dark Inspiration, Vampiric Embrace), healers together with a shaman and a paladin (Mana Spring, Mana Tide, Concentration Aura). It tries many swaps and keeps the best result. **Ideas...** also has: Even (a healer in every group, like the guides' example layouts), By role, Tank group with extra healers. Bench and Tentative go last.
  - Under each group: a cell with everything the group brings, in up to two rows (from the Raid-Helper buff list for WoW Forever): gold frame = only this group (Mana Spring / Mana Tide / Healing Stream from healer and elemental shamans, paladin aura, Dark Inspiration / Vampiric Embrace, Blood Pact, healers), blue = whole raid (Battle Shout, Windfury / Grace of Air / Strength of Earth from enhancement shamans, Leader of the Pack / Moonkin, Trueshot, Fortitude / Divine Spirit, Mark of the Wild, Blessings, Arcane Intellect), red = debuffs on the boss (Sunder / Expose Armor, Faerie Fire, curses, Demoralizing Shout / Thunder Clap, Judgements, healing reduction). Each icon shows how many players give it and the tooltip says who. A note cell shows what is missing (casters / healers without Mana Spring, tanks without Devotion Aura, melee without a paladin aura).
  - Whole raid in WoW Forever (the group doesn't matter): Battle Shout, Trueshot Aura, Leader of the Pack / Moonkin Aura, Strength of Earth, Grace of Air, Windfury / Flametongue, resistances, Aspect of the Wild, Fortitude, Divine Spirit, Mark of the Wild, Arcane Intellect, Blessings.
  - **Spec icons** (top right, every spec of every class): drag one into a group to plan a slot for that spec before everyone has signed up (click adds it to the list). A slot works like a player (Auto and the buff hints count it), shows as "(slot)" in its class color, is saved with the plan and skipped by Apply to raid. Right-click a slot in the list to remove it, right-click a spec icon to remove all slots.
  - **Save & share** sends the plan to the guild: every player sees their group (highlighted) and gets a message. **From raid** takes the current game groups. **Apply to raid** moves the players in the game raid into their groups (raid leader or assistant, not in combat).

## v0.6.1

- **New version notice**: the window comes only once for each new version (after that a line in chat and the red text in the GuildSR window), it says where to update, and the addon remembers the newest version it has seen - you get the reminder after login even when nobody else is online. After updating you get a short "GuildSR updated" message. Officers see "X uses an old GuildSR" at most once in 12 hours per player instead of at every login.
- Officer tab, Point rules: Buff check for officers, +1 main spec rule and Auto lock SR are On / Off buttons instead of 0 / 1 (click, then Save rules).
- Officer tab, **Planned raids**: the **Edit** button (or a click on the raid) changes the SR per player of a planned raid and the +1 main spec rule for it, or opens it in My SR. Players who already have more SRs than the new number keep them until they change their SR, and the log lists them.
- **Auto lock SR**: SRs lock by themselves 2 minutes after the raid start time (done by the data owner's addon, also if they log in later). A raid planned at the last minute stays open at least 30 minutes. A raid that was locked once (by hand or automatically, by any officer) is not locked again - Unlock SR in the Raid tab opens it and it stays open. Rule "Auto lock SR" in the Officer tab, on by default.
- **+1 main spec rule** (optional, rule "+1 main spec rule" in the Officer tab, off by default): a player who already won an item with a main spec roll in this raid rolls after everyone else on the next main spec rolls, but still before off spec and gold. The roll window shows them as "MS +1". SR rolls are not affected and SR wins don't count. It can also be turned on or off for one raid: the **+1 MS** button under Plan a raid, or click the raid under Planned raids (raids with the rule show +1).
- **Import from Raid-Helper** (data owner: Officer tab next to Plan a raid, Signups tab under the raid list, Raid tab when no raid is planned): open the event on raid-helper.xyz, click JSON, copy everything and paste it (pasting the event link tells you the right address). GuildSR finds the raid with the same instance and time (within 3 hours) or plans it, and adds everyone with their role, class and spec in the Raid-Helper order. Tentative, Bench and Absence become Tentative, Bench OK and Can't come; Late is signed up with a note. Importing again only adds or updates changes; players you removed in GuildSR are not added back. Names not found in the guild are listed in the log.
- **Discord names** (Signups tab, data owner): a panel next to the main window with every Discord name from Raid-Helper imports. Pair a name with a character in the guild once (pick from the guild members of that class or type the name) and every next import uses it; the signup in open raids moves to the character (also from an alt that was matched automatically, unless that character signed up by themselves). Names that match the guild by themselves show as (auto). Opens by itself after an import with unknown names. Pairings you make are shared with the other officers through the guild data (so a new data owner has them too).
- Signups tab: the officer buttons are in two rows (calendar buttons on top), so they all fit.
- **Invite signups** (Signups tab, officers): invites everyone who signed up for the raid and is online in the guild - choose Signed up, + Tentative, or + Bench OK. Offline players and players already in your group are skipped and listed in the log. From a solo start it invites 4 players, turns the party into a raid when the first one joins, then invites the rest.
- **How to** guide: opens by itself the first time you start GuildSR, then any time from **Help** in the left bar or /gsr help. Short pages for Start, Raider, Rolls, PUG, Officer and Raid tools. It opens to the right of the main window.
- My SR: the Reserved filter moved to the bottom panel. Click **Your reserves for ...** (full width, arrow on the right) and a list of your reserved items slides up with the header on top of it, with Remove buttons; click an item to see its detail. The progress bar has rounded ends and shows "2 of 2 SR reserved" under it.

## v0.6.0

- New roll type **Gold (98)** for players who only want to sell the item: lowest priority (SR > main spec > off spec > gold). Players without the addon use /roll 98. The roll buttons have icons (dice for main and off spec, a gold coin for gold).
- Key binding to open GuildSR: set it in Settings (Open GuildSR key) or in Esc -> Key Bindings -> AddOns -> GuildSR.
- Item tooltips show GuildSR info: how many SRs the item has for the next raid, your bonus and the highest bonus (in a PUG: who reserved it). Can be turned off in Settings.
- Settings open to the left of the Log (or of the main window) and close when you click anywhere else.
- Roll window: off spec has its own icon (dual wield).
- Loot tables updated from AtlasLoot's WoW Forever data: Hyjal Summit 262 items (+22), The Barrow Deeps 136 (+31), Onyxia's Lair 26 (+6), Upper Blackrock Spire 108 (+27), Scholomance 150 (+38). Stratholme is split into **Stratholme - Living** and **Stratholme - Undead** with their own bosses (+47 items). Items that were in the old tables but not in AtlasLoot are kept under "Other".
- 31 more dungeons from AtlasLoot: Lower Blackrock Spire, Blackrock Depths, Dire Maul (East, North, West), Scarlet Monastery (4 wings), the other classic dungeons and the new Forever dungeons (Alcaz Prison, Blackmaw Hold, City of Dalaran, Excavation Site: Wetlands, Krol'dok Stronghold, Ruins of Lordaeron, Shaper's Terrace, The Drowned City, The Hall of Thanes). In menus the raids come first, then the dungeons; long menus show in columns; the Points tab has one Dungeons button.
- Dungeons show their level range (from AtlasLoot) and are sorted by level, highest first. Change the order in Settings (Dungeon order) or by right-clicking DUNGEONS in My SR: highest level first, lowest level first, or A - Z.
- **Request data** (Officer tab, for officers; /gsr fresh): asks the data owner for fresh data. The data owner collects SRs and signups from everyone online (like Sync SRs) and sends you the result. Only when both of you are online, at most every 3 minutes, not during combat or a roll. The data owner keeps the Send data button.
- **Ready check with buffs and consumables** (Raid tab button Ready check, /gsr rc), in the style of Method Raid Tools: one row per player (class color, ready / not ready / waiting), and a column for each buff with its icon and minutes left - food, flask or elixirs, weapon oil or stone (players with GuildSR), class buffs (Fortitude, Spirit, Shadow Protection, Mark of the Wild, Thorns, Arcane Intellect, Kings, Might, Wisdom - Salvation is not in WoW Forever; always shown) and up to 4 world buffs. An empty cell = missing. The column headers are buff icons (hover for the name). Ready check opens the overview right away and it closes by itself when the ready check ends. Officers see it too when the rule "Buff check for officers" is 1. Every player sees in chat what they are missing. Raid assistants see it too. The **Buffs** button in the Raid tab (/gsr buffs) opens and closes the overview any time; opening it by itself on a ready check can be turned off in Settings.
- **Raid control panel** (icon buttons with tooltips) at the edge of the screen for the party / raid leader and assistants: Ready check, Pull 10, Pull 5, Stop pull, Role poll (colored role icons), Break, GuildSR, and two framed sections that open with an arrow and stay open: **Unit marks** (marks for your target, clear) and **Ground marks** (world markers, clear all). It shows by itself in a group; click its tab to hide it to the edge, drag the tab to move it up or down, right-click to dock it left / right / top / bottom or to turn it off; at the top or bottom the icons are side by side (also in Settings). In the game's Edit Mode it shows with a blue frame and can be dragged anywhere. /gsr panel shows it any time.
- **Break** (raid control panel, /gsr break): the leader picks the minutes, everyone with GuildSR in the group sees a countdown bar and a raid warning is posted; a sound plays when it ends. Click Break again to change or cancel it (0). The bar moves with Shift + drag or in Edit Mode.
- Setting: **Hide the Blizzard raid manager** (the default raid tools on the left side of the screen) if you use the GuildSR raid control instead. Off by default.

## v0.5.13
- Calendar sync runs automatically for the data owner: the replies from the in-game calendar event of the next raid are read after login, every 15 minutes, when the Signups tab is opened and with Sync SRs, so players who signed up in the calendar appear in the Signups tab. Players who signed up in GuildSR are added to the calendar event automatically (each one invited only once per raid, not players who can't come) and their status is written there. A player removed from the signups in GuildSR is not imported back from the calendar (GuildSR tries once to remove them from the event too; if the game doesn't allow it, it says so and they can be removed by hand). Each change to the calendar event is tried only once (fixed: the calendar reply time was read in realm time, so a removed player could come back).(Not in combat and not while the calendar window is open; the button Sync calendar still does a full sync.)
- Signups tab: tooltips for Copy for Discord, Create calendar event, Sync calendar, Add player and Apply to attendance.
- Signups tab: players who can't come are now clickable like the others - click your own name to change your status (officers get the player menu). A little more space between the raid name and the date in the raid list.
- New: Officer -> Reset - deletes the data of the whole guild (raids, SRs, signups, attendance, loot history, points, log). The GM sets a reset password; only the data owner can reset, with the password, by typing DELETE and confirming. Settings, loot tables and the data owner stay. The data owner's addon saves a backup first (kept in Backups until the next reset); players who were offline are reset when they log in, and their old data is not synced back. Players' unsent signups and SRs from the old raids are dropped.
- Officer tab: the button Sync SRs was removed (it is the same as Sync SRs in the Raid tab), so the DATA buttons are wider. Fixed: a dialog that opens another dialog (e.g. password, then repeat password) closed the second one at once.
- Backups: only the data owner makes and restores them (one a day by itself, before a reset or a restore, or by hand). Officers and the GM can request a copy of the data owner's data in Backups when both are online; only whoever is the data owner can restore it. (Before, an officer restoring an old backup could bring deleted data back for everyone.)
- Changing the data owner: the current and the new data owner must both be online. The data is handed over first; the role changes only when the new data owner has all of it, otherwise the current one stays. "No data owner" asks for confirmation.
- Raids can't be planned in the past (checked when planning). An empty Time field means the current time.
- Fixed: a raid deleted while a player was offline could come back for that player after the next sync (the deletion record was ignored when the player had none yet).
- A restored backup now counts as the newest data, so a sync from an officer before Send data does not remove it again.
- Fixed: with a reset password set (or after a reset), the data owner and officers on an older GuildSR sent each other the whole data again and again. The sync now also stops asking the same player again for 10 minutes when their data can't match.

## v0.5.12
**Highlights since v0.4.0:**
- **Raid signups**: Signups tab (Tank / Healer / Melee / Ranged with spec, Tentative, Bench OK, Can't come), signup order, whisper `!signup`, Copy for Discord, Apply signups, in-game calendar (experimental).
- **Data owner** (set by the GM): one officer owns the guild's data - plans and closes raids and sends data to everyone. **Sync SRs** collects SRs and signups before the raid. Another officer can **take over a raid** (Raid lead) when the data owner cannot come.
- **Raid tab for everyone** (read-only for players) with an **item filter and search** - who reserved which item and how many.
- **Safer data sync**: data from officers is merged, nothing is lost; changes are retried when sending fails; large data is compressed; crafted messages cannot freeze the game; automatic backups.
- **Points**: only players with an SR or a signup get absences; signed-up players without a status get Bench; parallel groups do not get absences; award undo gives the bonus back.
- **PUG**: sessions end automatically after 12 hours, reports of finished PUGs go to the data owner.
- SR per player up to 20, tooltips for all officer tools.

**Changes in v0.5.12:**
- Raid tab: item filter (top right of the roster). Pick an item to see only the players who reserved it and how many they are; the list shows every reserved item with its count, most reserved first.
- Loot recording with a data owner: drops from loot windows and "X receives loot" messages are recorded by the data owner, or by the substitute who runs the raid (before, a substitute recorded nothing).
- Raid tab: "Manager" is now called "Raid lead" (the officer who runs this raid). Officer tab: "Raid leader" is now called "Data owner" (the one officer who plans and closes raids and sends the guild's data).
- Raid tab: "Load present" is now called "Group = Present" (everyone in your group gets Present).
- SR per player can be up to 20 (was 10). A higher number shows a message. Raids with more than 10 SRs need v0.5.12 for everyone.
- Officer tab: every button, field and point rule has a tooltip explaining what it does.
- PUG reports for the data owner: when a guild member ends a PUG session, their addon whispers the PUG (instance, SRs, who won what) directly to the data owner as soon as both are online. The data owner sees these PUGs in the PUG tab history ("Report" prints the loot list).
- Signups tab: click a raid in the list to open it (the "Open" button that covered the text is gone).
- Raid tab: search box next to it - type part of an item name (e.g. "deep") or a player name, or shift-click an item link.

## v0.5.11
- Raid tab for everyone: players can see the raid roster (who reserved which items, their bonus, and the attendance status the data owner set). Players see it read-only, without buttons.

## v0.5.10
- When the data owner (or an officer) changes your SR, your My SR tab now shows the new SR right away and you get a message with the new items. Before, the tab kept showing your old choice until you reloaded.
- Players without the addon get a whisper when an officer sets their SR.
- No more red "stale" message when your old SR is not re-sent because an officer changed it.
- Officer tab: the buttons in the Data section fit the window.

## v0.5.9
- Substitute raid lead: when the data owner cannot come, another officer can take over a raid (Raid tab -> Raid lead -> Take over this raid), press Sync SRs, lock the SRs, mark attendance, roll and hand out loot. Only the data owner closes the raid (points) later.
- The data owner automatically gets the data of a raid run by a substitute from any player who is online (also when the substitute is offline), and sends it to everyone.
- Loot won in a substitute's raid resets the winner's points when the data owner closes the raid.
- The GM can change the data owner at any time (Officer tab -> Data owner).

## v0.5.8
- Data owner: the GM can set one data owner (Officer tab -> Data owner). While a data owner is set, only they change the guild's data (plan raids, attendance, loot, points) and only they send data to others; other officers can view. Without a data owner everything works as before.
- Sync SRs (Raid tab and Officer tab): the data owner collects the SRs and signups of all online players before the raid, then locks the SRs. SRs chosen before the lock and delivered by Sync SRs are accepted.
- A closed raid always stays closed when data is merged (the first close counts).
- Old raids removed after the 40-raid limit no longer come back (no more full data transfers at every login after a few months).
- A backup restored and sent with "Send data" (GM / data owner) now stays, even when an officer who was offline logs in later.
- Clearer texts: Apply signups and the Close raid window explain who gets Bench and who gets No-show.

## v0.5.7
Fixes from a review of realistic guild use. Everyone should update.
- Sync: officers' data is now merged instead of replaced. Raids that only one side has are added (a raid planned by one officer no longer disappears when another officer was offline); for the same raid the newer officer version wins; SRs are merged per player by time, signups by time; points per player and instance by the time of the last change. Deleted raids do not come back.
- Members on v0.5.3-0.5.5 can SR and sign up again (their change IDs are accepted).
- Your own SR or signup change is no longer dropped just because an officer once set it for you - the newer one wins.
- Raid manager: changes to a raid with a raid manager are made only by the manager (or the GM); manual point edits only by the GM or the manager of an open raid of that instance.
- Absences: only players who had an SR or signed up for the raid get an absence. Players who signed up but have no status when the raid is closed get Bench (Can't come / Tentative = excused). The close window lists who gets Bench and who gets No-show.
- PUG: a PUG session ends automatically after 12 hours, you are reminded after login, and it is not used while you are in the instance of an open guild raid.
- Loot is only recorded inside the instance of an open raid (no more items from farming added to a raid's loot table).
- Signups: new signups go to the next upcoming raid, not to an old raid that was never closed.

## v0.5.6
Fixes from a fifth code review. Everyone should update.
- Sync: which data is newer is now decided by the time of the latest officer change (not by the number of changes). When data differs, the newest officer change wins; a backup is made and officers are told.
- An officer's change to a member's SR or signup is no longer undone when that member's addon re-sends an older version; the member is told that an officer changed it.
- Security: change IDs must belong to the sender, so nobody can block an officer's changes by reusing their IDs; large messages that arrive before the guild roster has loaded are checked once it has loaded.
- The officer-rank setting made by the GM now reaches everyone, even through another officer's sync.
- /gsr restore now only changes your own data, as the message says; the GM / raid manager can share it with "Send data".
- A whisper to a player who just went offline no longer blocks other addon messages; officers stop resending their own SRs and signups.
- A player who logs in while the officer is in a long fight still gets the data afterwards.
- Absences: only a run of the same instance at the same time (parallel group, within 12 hours) excuses a player; separate runs on different days count normally.
- Points editor: text that is not a number no longer deletes the points.
- Smaller fixes: duplicate awards of two copies of an item are kept after a name change; crafted roll messages are cleaned.

## v0.5.5
Fixes from a fourth code review. Everyone should update.
- Security: a crafted addon message could freeze the game (endless loop). Messages are now checked strictly; large and compressed messages are only accepted from officers.
- Sync simplified: when data differs, the officer data with the newest change wins (a backup is made first and officers are told). Old changes are no longer re-applied after a sync, so values changed later by an officer can no longer come back. Your own SRs and signups are still re-sent until an officer confirms them.
- Sync: a player whose data differs is fixed even when several players need data at the same time; large data by whisper is no longer rejected for taking long.
- Undoing an award made after the raid was closed no longer adds the raid's +100 twice.
- Change IDs can no longer collide between players with similar names.
- Signups: signup order can no longer be faked with an old time; signup syncs are sent at most once every 10 minutes per player.
- PUG: SRs by addon are only accepted from players in your group.
- Faster: the data fingerprint is cached and only computed by officers.

## v0.5.4
Fixes from a third code review. Everyone should update.
- Sync: data that split (for example two officers changing things while not online at the same time) is now detected by a fingerprint of the content and merged - both sides' changes are kept.
- Sync: every client keeps a history of the last 200 changes, so changes the other side did not have are applied again after a sync.
- Sync: a data sync by whisper is only accepted after the officer announced it in the guild channel; overwriting the guild's data (force) only works through the guild channel.
- Sync: times stored in the data (awards, raid closing, drops) come from the change itself, so they are the same for everyone.
- Closing a raid no longer changes points of players who were excused (for example a parallel group in the same instance).
- Signups: calendar and whisper signups no longer trigger a signup sync on every login; signup order is the same for everyone.
- Whisper !sr and !signup: players from other realms are ignored outside PUG mode; !signup only works for guild members; whisper SR and signups are retried and protected against duplicates like other changes.
- Messages that cannot be sent (for example during a long boss fight) are retried for up to about 15 minutes; roll messages are retried too.
- Loot: the collector can mark traded items as handed over even if they are not an officer; two copies of the same item for the same player are no longer rejected; group loot recognises the winner even with a different name spelling.
- The window redraws once for many changes at once (faster during syncs).

## v0.5.3
Fixes from a second code review. Everyone should update.
- SR: an SR made while no officer was online is now re-sent until an officer confirms it.
- Closing a raid sends the final result (raid and points) to everyone, so all players have the same points even if their data differed a little.
- Sync: full data is built at the moment it is sent (not when it was queued), and every change has an ID, so changes are never lost or applied twice after a sync.
- Sync: a player who needs data gets it by whisper (not the whole guild), at most once every 2 minutes; only one officer answers.
- Sync: messages that cannot be sent (for example during a boss fight) are retried later instead of being lost; a failed message no longer blocks the others.
- Large messages are compressed (raid results, signup lists).
- Signups: officers confirm signups, so your signup is only re-sent when needed; signup times are the same for everyone, so logins rarely trigger a signup sync; signup order can be moved at most 3 hours back.
- Rolls: a second officer's roll no longer overwrites a roll that is still running.
- Players from other realms: PUG replies, whisper replies and PUG SR confirmations now reach them; they cannot fake a roll outside a PUG.
- Two groups in the same instance (within 3 days) no longer give each other absences.
- Undoing an award after the raid is closed also gives back that raid's +100.
- Items removed from a loot table no longer come back when loot is opened.
- Smaller fixes: names with spaces at the start, shift-click link insertion on all clients, faster loot table and data access.

## v0.5.2
Fixes from a full code review. Everyone in the guild should update - older versions no longer receive data syncs.
- Sync: the data version now counts only officer changes, so it no longer drifts between players. Players who were online for a long time no longer stop receiving officer data.
- Sync: when an officer logs in, players with older data ask for it again automatically (before, they had to wait for their own next login).
- Sync: full data is compressed (about 10x smaller) and sent with low priority, so roll windows and other messages are no longer delayed behind it. Only one full sync is sent at a time.
- Sync: changes that arrive while full data is being received are no longer lost.
- Sync: points history is no longer cut to 100 entries on every sync.
- Sync: only the GM can change the officer rank, also through a data sync.
- Security: data, SR and signup messages are accepted only from the guild channel; players from other realms cannot pose as an officer.
- SR: whispering an officer "!sr" no longer gets around locked SRs.
- Loot: "Reset to pending (undo award)" and giving an awarded item to someone else now undo the award and give the bonus back.
- Loot: awards from the loot list are recorded as SR wins when the player had an SR.
- Loot: items handed out by master loot are marked as handed over; loot tracking falls back to the raid leader when the raid manager or collector is offline.
- Signups: a removed signup no longer comes back after a sync; an officer's change to your signup is not overwritten by your old one.
- Signups: signup order can no longer be faked with an early time; logins only trigger a signup sync when something differs.
- Smaller fixes: bad messages no longer cause error popups, SR confirmations are only accepted from officers, SR per player must be 1-10, calendar edit check, guild data is not lost right after login.

## v0.5.1
- Players who log in now get the current signups right away (no /reload needed); messages that arrive before the guild roster loads are no longer dropped.
- Your own signups are re-sent automatically when an officer logs in, so signups made while officers were offline are not lost.
- Calendar: Create calendar event now makes a guild sign-up event (the whole guild sees it and can sign up) instead of mass-inviting, which failed with "Did not find any players".
- Calendar errors from the game are shown as readable text.

## v0.5.0
- New Signups tab: sign up for planned raids as Tank, Healer, Melee DPS or Ranged DPS with your spec (icon), or Tentative, Bench OK, Can't come (with a reason).
- The number next to each name shows the signup order (#1 = first to sign up). Changing role or spec keeps your place.
- Role counts, a roster in four columns and the Can't come list. Officers can change or add signups for others.
- Whisper signups for players without the addon: !signup tank / heal / melee / ranged / tentative / bench / no <reason>.
- Apply signups (Raid tab or Signups tab): Can't come becomes Excused (no penalty), Bench OK becomes Bench.
- Copy for Discord: a ready-to-paste signup list.
- In-game calendar (experimental): create a raid event for the guild, read replies from players without the addon and write addon signups into the event.

## v0.4.0
- New PUG mode (PUG tab) for groups from the world. Local only: nothing is sent to your guild and guild points do not change.
  - Start a session: instance, SR per player (1-3), roll time.
  - SRs by whisper (!sr [item]) from anyone, by import from softres.it (Gargul Export or CSV), or added by you.
  - Other players with GuildSR see 'X runs this PUG' in their PUG tab (they cannot start or change a session there) and and reserve with + Reserve / Submit SR.
  - Import softres.it straight from the start screen: the session starts by itself with the raid, SR count and reserves. The import also sets the instance and SR count. Supports the current softres.it CSV (Item ID, Raider Name).
  - Option: SR the same item more times (e.g. 3x with 3 SR). Every SR = one more /roll, the highest roll counts. Kept from softres.it imports too.
  - Adding SR / hard reserves: pick the player from a list (group + players with SR) and the item from a boss list.
  - Hard reserves: items that go to a player without a roll (from softres.it or added by you).
  - Post rules to /rw, remind players without SR by whisper, lock SR.
  - Rolls are announced in /rw with a 5-4-3-2-1 countdown. Players with GuildSR get the roll window (marked PUG).
  - Awards use master loot or auto-trade like in guild raids. The last 10 PUG sessions are kept with who won what.
- Item fields accept shift-click (old and new chat API) or the item's name.
- Includes LibDeflate (zlib license) and LibStub (public domain) for the softres.it import.

## v0.3.4
- Officers can remove an item from an instance's loot table (Officer -> Loot table -> Remove), for loot that changed on Forever. Points stay, and the item comes back automatically if it drops again.
- Automatic backups: before another officer overwrites your data, GuildSR keeps a backup (last 5). Restore in Officer -> Backups or with /gsr restore.
- Only the GM or the raid manager can force-overwrite the guild's data ("Send data"). Other officers still sync normally (only newer data is accepted).
- Security: players can only change their own SR, always stored under their own full name.
- Minimap button follows square and corner-shaped minimaps (ElvUI, SexyMap, ...).

## v0.3.3
- Free loot tracking: with no collector and no master loot, everyone rolls need/greed/pass themselves and GuildSR records who won each item ("won need/greed" on the Loot page). If the winner had the item in SR, it counts as an SR win and their bonus resets.

## v0.3.2
- Roll window: an arrow next to Award lets the raid manager give the item to anyone in the group, ignoring the roll result.
- Fixed: a player could appear twice in a raid (first name only from an !sr whisper, full name from the addon). The two entries are now merged automatically, also in existing raids.
- Fixed: auto-trade did not find items awarded to a player stored under a different form of their name.

## v0.3.1
- Off spec rolls: /roll 100 = main spec, /roll 99 = off spec. Order: SR (roll + bonus) > main spec > off spec. The roll window has Main spec and Off spec buttons and shows MS/OS next to every roll.
- Master loot from the corpse: awarded items are given automatically when the master looter opens the loot window (also when it was closed during the roll). Clearer message when an item could not be given and why.
- Setting: close the roll window automatically when the roll ends (on by default).
- Setting: give awarded items automatically when I open loot (master looter, on by default).

## v0.3.0
- New modern look: icon rail on the left, flat dark panels, item icons with quality borders, accent themes (Royal, Emerald, Crimson, Gold, Violet, Midnight).
- My SR: instance tree with raid dates and bosses, search, filters (Weapons, Armor, Jewelry, My class, Reserved), "+ Reserve" buttons and a progress bar.
- Item detail panel: your roll bonus and progress, priority queue, loot history.
- Raids have a date and time. Officers plan them in the Officer tab and players pick the date they reserve for.
- Raid tab (officers only): player cards with the bonus next to every reserved item, attendance bar.
- Points tab: item leaderboard showing who is next in line for each item.
- New roll window for everyone with the addon: countdown bar, roll + bonus bars, SR players still waiting.
- The raid manager can set the roll time per raid (10-60 s) in the Loot tab or the loot panel.

## v0.2.5
- Dungeon loot tables: Stratholme and Scholomance (rare items are tracked there).
- Log moved to a side panel left of the main window, toggled with the Log button bottom left.
- Window size setting (70-150%) in Settings.
- Officers saving their own SR no longer see "waiting for an officer".
- Settings window (button bottom right): theme and all personal options in one place.
- Raid manager: after locking SRs one officer can be set as the only one who manages the raid.
- Fixed: raid name in the header was dimmed by the theme background.
- Themes: Classic, Royal Blue (default), Midnight, Crimson, Emerald. Choose in the Log tab or with /gsr theme.
- Raid tab redesigned: header row, status summary, one row per player with its items below, bonus before -> after for closed raids.
- TOC supports interface 16001 (1.60.1) and 16002 (1.60.2).
- Automatic release to GitHub and CurseForge.

## v0.2.4
- MIT license, English README, new logo and in-game icon.

## v0.2.3
- Addon messages go to a Log tab instead of chat; important ones flash on screen.
- Warning popup for players with an outdated GuildSR.

## v0.2.2
- Active window is always on top.
- First name / full name (surname) of characters are matched, old records merged.
- Protection against awarding the same item twice.

## v0.2.1
- Officers get a confirmation request and rejection reasons for member SRs; members get a confirmation.
- Request SRs, version check and debug tools.

## v0.2.0
- Loot master: loot detection, Loot tab, collector with auto-pass, auto-trade, Alt+click roll.

## v0.1.x
- Soft reserves with stacking roll bonus, attendance, points, rolls, loot tables for Hyjal Summit, The Barrow Deeps, Onyxia's Lair and Upper Blackrock Spire, SR by whisper, minimap button, English UI.
