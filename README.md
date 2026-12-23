<p align="center">
  <img src="Media/banner.png" alt="GuildSR" width="760">
</p>

<p align="center">
  <b>Soft reserve with a stacking roll bonus, raid attendance and loot master tools — inside the game.</b><br>
  For <b>World of Warcraft: Forever</b> (patch 1.60.1, interface 16001).
  &nbsp;·&nbsp; <a href="README.sk.md">Slovenská verzia</a>
</p>

---

## What is GuildSR?

GuildSR is a guild loot addon built around one idea: **showing up should earn you priority.**

Every raider soft-reserves (SR) items before a raid. The first time you reserve an item it is a normal SR roll. Every following raid where you reserve **the same item** and attend, you gain a bonus (+100 by default) that is added to your `/roll` for that item. The bonus stacks, so a rare drop you have reserved 10 raids in a row rolls with **+900**. Switch items or skip raids without notice and you lose it. Sitting on the bench, online and on time, still earns the bonus, so nobody is punished for being ready.

Everything runs inside the game: reserving, attendance, rolling, awarding and handing items over by trade. Players without the addon can reserve by whisper.

## Features

**Soft reserves**
- Pick SRs from the full loot tables of Hyjal Summit, The Barrow Deeps, Onyxia's Lair, Upper Blackrock Spire, Stratholme and Scholomance, with search by item or boss name.
- Officers set the number of SRs per raid, lock and unlock reserves, and can set SRs for other players.
- Several raids can be open at once (e.g. Hyjal and UBRS in the same week).
- **SR by whisper** for players without the addon: `!sr Felstriker`, `!sr remove …`, `!sr list`.
- One-click **Announce SR** posts the whisper instructions to `/rw`.

**Points (stacking roll bonus)**
- Attendance per raid: Present, Late, Bench, Excused, No-show.
- Points are calculated when the raid is closed and are fully configurable (see the table below).
- Full change history and manual corrections for officers.

**Loot master (Gargul-style)**
- Detects loot from boss loot windows and from "X receives loot" chat messages.
- **Loot tab** with every drop, its SR holders and its status (pending → awarded → done, disenchant, guild bank).
- Rolls with SR bonuses, ties and rerolls, captured automatically from `/roll`.
- **Collector mode**: raiders with GuildSR auto-pass on group loot rolls so one officer collects the loot.
- **Auto-trade**: open a trade with the winner and GuildSR puts their awarded items into the trade window.
- Uses master loot directly if the game allows it. **Alt+click** any item to roll it.

**Guild sync**
- Data syncs between all guild members through hidden addon messages.
- Only officers (guild rank you choose) can change raids, attendance and points; every client verifies this.
- Confirmation when an officer receives your SR, a warning when someone runs an outdated version, and a message log inside the addon instead of chat spam.
- JSON export, ready for a future Discord bot.

## Point rules (defaults)

| When the raid is closed | Result for each item in your SR |
|---|---|
| Present | **+100** (first raid 0 → 100, so the 10th raid in a row rolls +900) |
| Late | +100 − 50 |
| Bench (online, on time) with SR | +100 |
| Bench without SR | nothing gained, nothing lost |
| Reserved a **different** item | bonus for the old item is lost |
| Excused absence | no change |
| Reserved but did not show up | −100 and one absence |
| 2 absences in a row | all bonus points for that raid are reset |
| Won the item | bonus for that item is reset |

All values can be changed in the Officer tab. Points never go below 0.

## Installation

1. Download the latest version: **Code → Download ZIP** (or a release).
2. Unzip it into the `Interface\AddOns` folder of your WoW: Forever installation.
3. Rename the folder to exactly **`GuildSR`**, so the path is `…\Interface\AddOns\GuildSR\GuildSR.toc`.
4. Start the game, make sure GuildSR is enabled on the character screen (AddOns), and type `/gsr`.

Everybody in the guild should run **the same version**.

## Quick start

**Officers**
1. `/gsr` → **Raid** tab → **Create raid** (choose the instance and number of SRs).
2. **Announce SR (/rw)** so everybody knows how to reserve.
3. Before the pull: **Lock SR** and **Load present**; set Bench / Late / Excused with **Status…**.
4. Optional: **Loot** tab → **Collector** to collect all loot yourself.
5. Roll items from the loot panel, the Loot tab, or with Alt+click, then **Award** and trade.
6. After the raid: **Close raid (points)**.

**Raiders**
- `/gsr` → **My SR** → tick your items → **Submit SR**. You get a confirmation when an officer receives it.
- No addon? Whisper an officer: `!sr <item name or link>`.

## Commands

| Command | |
|---|---|
| `/gsr` | open / close the window (or click the minimap button) |
| `/gsr roll [item]` | start a roll (officers) |
| `/gsr announce` | post SR instructions to the raid (officers) |
| `/gsr requestsr` | ask all online members to re-send their SRs (officers) |
| `/gsr versions` | show the GuildSR version of online members |
| `/gsr sync` | send all data to the guild (officers) |
| `/gsr export` | JSON export |
| `/gsr log` · `/gsr chat` | open the message log · also print addon messages to chat |
| `/gsr minimap` · `/gsr notify` · `/gsr whisper` · `/gsr hidewhispers` | toggles |
| `/gsr autotrade` · `/gsr autopass` · `/gsr altclick` | loot master toggles |

## Notes and limitations

- WoW: Forever applies the Midnight addon restrictions ("secret values"). GuildSR therefore does not sync during combat and some chat information may be hidden during boss encounters.
- The loot method and item trading rules of Forever raids were not fully documented when this was written. Auto-trade only works if raid loot can be traded to other raid members.
- Loot tables come from public Forever loot databases (conquestcapped.com, wowtbc.gg). Missing items are learned automatically when an officer opens a boss loot window.
- Character names: Forever sometimes reports only the first name and sometimes the full name with surname. GuildSR matches them using the guild and raid roster.

## License

[MIT](LICENSE) © 2026 Tuaros

## Third-party libraries

GuildSR includes [LibDeflate](https://github.com/SafeteeWoW/LibDeflate) (zlib License) and LibStub (public domain), used to read softres.it exports in PUG mode.
