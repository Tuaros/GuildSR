<p align="center">
  <img src="Media/banner.png" alt="GuildSR" width="760">
</p>

<p align="center">
  <b>Soft reserve with a stacking roll bonus, raid signups, attendance, loot master tools and a PUG mode — inside the game.</b><br>
  For <b>World of Warcraft: Forever</b> (patch 1.60.1, interface 16001).
  &nbsp;·&nbsp; <a href="README.sk.md">Slovenská verzia</a>
</p>

---

## What is GuildSR?

GuildSR is a guild loot addon built around one idea: **showing up should earn you priority.**

Every raider soft-reserves (SR) items before a raid. The first time you reserve an item it is a normal SR roll. Every following raid where you reserve **the same item** and attend, you gain a bonus (+100 by default) that is added to your `/roll` for that item. The bonus stacks, so a rare drop you have reserved 10 raids in a row rolls with **+900**. Switch items or skip raids without notice and you lose it. Sitting on the bench, online and on time, still earns the bonus, so nobody is punished for being ready.

Everything runs inside the game: reserving, attendance, rolling, awarding and handing items over. Players without the addon can reserve by whisper. For groups from the world there is a separate **PUG mode** with softres.it import.

## Features

**Soft reserves**
- Modern window with icons: instances, **raid dates** and bosses in a tree, search, filters (Weapons, Armor, Jewelry, My class, Reserved) and **+ Reserve** buttons.
- **Item detail** with your current bonus, progress, the priority queue and loot history.
- Loot tables of Hyjal Summit, The Barrow Deeps, Onyxia's Lair, Upper Blackrock Spire, Stratholme and Scholomance. Officers can add or remove items when Forever changes the loot.
- Officers plan raids with a date and time, set the number of SRs, lock reserves and can reserve for other players. Several raids can be open at once.
- **SR by whisper** for players without the addon: `!sr Felstriker`, `!sr remove ...`, `!sr list`.
- One click posts the whisper instructions to `/rw`. Closed raids can be hidden from the list.

**Raid signups**
- **Signups** tab: sign up for a planned raid as Tank, Healer, Melee DPS or Ranged DPS with your spec, or Tentative, Bench OK, Can't come (with a reason).
- The number next to each name shows the signup order (#1 = first). Changing role or spec keeps your place.
- Whisper signups for players without the addon: `!signup tank / heal / melee / ranged / tentative / bench / no <reason>`.
- **Copy for Discord**: a ready-to-paste signup list. **Apply signups**: Can't come becomes Excused, Bench OK becomes Bench.
- In-game calendar (experimental): create a guild sign-up event and sync replies.

**Points (stacking roll bonus)**
- Attendance per raid: Present, Late, Bench, Excused, No-show.
- Points are calculated when the raid is closed and are fully configurable (see the table below).
- **Item leaderboard**: who is next in line for every item.
- **Raid roster** (everyone, buttons only for officers): a card per player with the bonus next to every reserved item, their attendance, and the change after the raid, e.g. `-100 (+200 -> +100)`. **Item filter and search**: see who reserved a specific item and how many (type e.g. `deep` or shift-click an item).
- Full change history and manual corrections for officers.

**Rolls and loot master (Gargul-style)**
- **Roll window** for everyone with the addon: countdown, roll + bonus bars, players still waiting. Closes by itself when the roll ends (setting).
- Order: **SR (roll + bonus) > main spec (`/roll 100`) > off spec (`/roll 99`) > gold, to sell (`/roll 98`)**. Ties and rerolls are handled.
- The raid manager sets the roll time (10-60 s) per raid and can **award to anyone** in the group, ignoring the result.
- **Test roll**: try the whole flow without posting to chat, awarding items or changing points (fake rolls and player view included).
- Detects loot from boss loot windows and from "X receives loot" chat messages. **Loot tab** with every drop and its status.
- **Master loot from the corpse**: awarded items are given automatically, even if the loot window was closed during the roll.
- **Collector mode**: raiders with GuildSR auto-pass and one player collects the loot. Without a collector everyone rolls need/greed and GuildSR still records who won.
- **Auto-trade**: open a trade with the winner and GuildSR puts their items into the trade window. **Alt+click** any item to roll it.

**PUG mode**
For groups from the world. Local only: nothing is sent to your guild and guild points do not change.
- **Import from softres.it** (Gargul Export or CSV): the session starts with the raid, SR count, reserves and hard reserves.
- SRs by whisper (from anyone), by import, or added by you from a list of group members.
- **Hard reserves**: items that go to a player without a roll.
- Option to SR **the same item more times**: every SR = one more roll, the highest counts.
- Players with GuildSR see the PUG in their **My SR** tab and get the roll window. Only the PUG leader can change the session.
- Rolls are announced in raid warning with a **5-4-3-2-1 countdown**. The last 10 sessions are kept with who won what.

**Data owner and guild sync**
- The GM can set one **data owner** (Officer tab). While a data owner is set, only they change the guild's data (plan raids, attendance, loot, points) and only they send data to others. Without a data owner all officers can change data.
- Players set their SRs and signups any time. Their addon keeps them until the data owner confirms them. A few minutes before the raid the data owner presses **Sync SRs** to collect them from everyone online, then **Lock SR**.
- **Substitute**: when the data owner cannot come, another officer takes over the raid (Raid tab -> Raid lead -> Take over this raid), syncs, runs attendance, rolls and loot. The data owner closes the raid (points) later and gets the raid's data from any player online.
- When the data owner changes a player's SR, the player sees it right away (players without the addon get a whisper).
- Data from different officers is merged, nothing is lost: raids, SRs and signups per player by time, points per player and instance. Large messages are compressed; every client verifies who sent a change. **Automatic backups** (last 5) with `/gsr restore`.
- Confirmation when an officer receives your SR, a warning when someone runs an outdated version, and a message log instead of chat spam.
- Themes, window size, minimap button (round and square minimaps), JSON export.

## Point rules (defaults)

| When the raid is closed | Result for each item in your SR |
|---|---|
| Present | **+100** (first raid 0 → 100, so the 10th raid in a row rolls +900) |
| Late | +100 − 50 |
| Bench (online, on time) with SR | +100 |
| Bench without SR | nothing gained, nothing lost |
| Reserved a **different** item | bonus for the old item is lost |
| Excused absence (also Can't come / Tentative signup) | no change |
| Signed up, but has no status when the raid is closed | treated as Bench |
| Reserved, not signed up and did not show up | −100 and one absence |
| No SR and no signup for this raid | no change (no absence) |
| 2 absences in a row | all bonus points for that raid are reset |
| Won the item | bonus for that item is reset |

All values can be changed in the Officer tab. Points never go below 0.

## Installation

1. Download the latest version from [CurseForge](https://www.curseforge.com/projects/1893175) or from [Releases](https://github.com/Tuaros/GuildSR/releases) (`GuildSR-vX.Y.Z.zip`).
2. Delete an old `GuildSR` folder, then unzip into the `Interface\AddOns` folder of your WoW: Forever installation.
3. The path must be `…\Interface\AddOns\GuildSR\GuildSR.toc`.
4. Start the game, make sure GuildSR is enabled on the character screen (AddOns), and type `/gsr`.

Everybody in the guild should run **the same version**.

## Quick start

**GM (once)**
- **Officer** tab -> **Data owner** -> pick the officer who owns the guild's data (plans and closes raids, points).

**Data owner**
1. `/gsr` -> **Officer** tab -> **Plan a raid** (instance, date, time, number of SRs).
2. **Raid** tab -> **Announce SR** so everybody knows how to reserve. Players sign up in the **Signups** tab.
3. A few minutes before the raid, when everyone is online: **Sync SRs**, then **Lock SR**, **Group = Present** (everyone in your group gets Present), **Apply signups**, set Late / No-show.
4. **Loot** tab: choose a **Collector** (or none for need/greed) and the **roll time**. Try **Test roll** first.
5. Roll items from the loot panel or with Alt+click, then **Award**. Items go out by master loot or trade.
6. After the raid: **Close raid** - points are calculated.

**Raiders**
- `/gsr` -> **Signups** -> pick your spec -> **Sign up** (or Tentative / Bench OK / Can't come).
- `/gsr` -> **My SR** -> pick the raid date -> **+ Reserve** -> **Submit SR**. You get a confirmation when the data owner receives it (also later, if they are offline now).
- No addon? Whisper an officer: `!sr <item name or link>`.
- When a roll starts, the roll window pops up: **Main spec (100)**, **Off spec (99)** or **Gold (98)** (you only want to sell it).

**PUG**
- `/gsr` -> **PUG** -> **Import softres.it** (or choose the instance and **Start PUG session**) -> **Post rules (/rw)**.
- Players whisper you `!sr [item]` or use **My SR**. Roll and award as in a guild raid.

## Commands

| Command | |
|---|---|
| `/gsr` | open / close the window (or click the minimap button) |
| `/gsr roll [item]` | start a roll (officers, PUG leader) |
| `/gsr testroll [item]` | test roll - nothing is posted, awarded or changed |
| `/gsr announce` | post SR instructions to the raid (officers) |
| `/gsr requestsr` | Sync SRs: collect SRs and signups from all online members (data owner) |
| `/gsr versions` | show the GuildSR version of online members |
| `/gsr sync` | send all data to the guild (data owner; GM if no data owner is set) |
| `/gsr backups` · `/gsr restore <n>` | list / restore automatic backups |
| `/gsr pug` | show the current PUG session (debug) |
| `/gsr export` | JSON export |
| `/gsr log` · `/gsr chat` | open the message log · also print addon messages to chat |
| `/gsr minimap` · `/gsr notify` · `/gsr whisper` · `/gsr hidewhispers` | toggles |
| `/gsr autotrade` · `/gsr autopass` · `/gsr altclick` | loot master toggles |

## Notes and limitations

- WoW: Forever applies the Midnight addon restrictions ("secret values"). GuildSR therefore sends large data only outside combat, retries messages that fail during boss encounters, and some chat information may be hidden during encounters.
- Addons have no internet access. A future Discord bot would work through a small helper app reading the addon's saved data.
- Giving items from the corpse needs the loot method **Master Looter** with you as the master looter. Otherwise use a collector and trade.
- Linking items to chat is limited by the game inside battlegrounds.
- Loot tables come from public Forever loot databases (conquestcapped.com, wowtbc.gg). Missing items are learned automatically when an officer opens a boss loot window.
- Character names: Forever sometimes reports only the first name and sometimes the full name with surname. GuildSR matches them using the guild and raid roster.

## License

[MIT](LICENSE) © 2026 Tuaros

## Third-party libraries

GuildSR includes [LibDeflate](https://github.com/SafeteeWoW/LibDeflate) (zlib License) and LibStub (public domain), used to read softres.it exports in PUG mode.
