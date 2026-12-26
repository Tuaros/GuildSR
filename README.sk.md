<p align="center"><img src="Media/banner.png" alt="GuildSR" width="760"></p>

# GuildSR – Soft Reserve, signupy, body, loot master a PUG režim pre WoW Forever

[English version](README.md) · Licencia: [MIT](LICENSE)

Addon pre **World of Warcraft: Forever 1.60.1**. Rozhranie addonu je v angličtine.

## Myšlienka
Kto chodí na raidy, má prednosť. Hráč si pred raidom dá **SR** (soft reserve) na itemy. Prvé SR na item je obyčajný roll. Za každý ďalší raid, na ktorý príde s rovnakým SR, získa **+100** k rollu na ten item (dá sa zmeniť). Bonus sa sčítava, takže 10. raid za sebou rolluje s **+900**. Kto zmení item alebo vynechá raidy bez ospravedlnenia, bonus stratí. Bench (online a načas) bonus získava tiež.

## Inštalácia
1. Stiahni najnovšiu verziu z [CurseForge](https://www.curseforge.com/projects/1893175) alebo z [Releases](https://github.com/Tuaros/GuildSR/releases) (`GuildSR-vX.Y.Z.zip`).
2. Zmaž starý priečinok `GuildSR` a zip rozbaľ do `World of Warcraft\_forever_\Interface\AddOns`.
3. Cesta musí byť `...\Interface\AddOns\GuildSR\GuildSR.toc`.
4. V hre otvoríš okno príkazom `/gsr` alebo tlačidlom pri minimape.

Všetci v guilde by mali mať **rovnakú verziu**. Hráč so starou verziou dostane upozornenie.

## Záložky
- **My SR** – strom inštancií s **dátumami raidov** a bossmi, vyhľadávanie, filtre (Weapons, Armor, Jewelry, My class, Reserved), tlačidlá **+ Reserve** a **Submit SR**. Vpravo **Item detail**: tvoj bonus, progres, poradie hráčov a história lootu. Uzavreté raidy sa dajú skryť.
- **Signups** – prihlásenie na raid ako Tank / Healer / Melee DPS / Ranged DPS so spekom, alebo Tentative, Bench OK, Can't come (s dôvodom). Číslo pri mene = poradie prihlásenia. **Copy for Discord**, **Apply signups**, kalendár v hre (experimentálne). Hráč bez addonu: šepot `!signup tank / heal / melee / ranged / tentative / bench / no <dôvod>`.
- **Raid** (vidia všetci, tlačidlá iba officeri) – **filter a hľadanie itemu** (koľko ľudí a kto má SR na konkrétny item, stačí napísať napr. `deep` alebo shift-klik na item), karta pre každého hráča s bonusom pri každom SR iteme, dochádzka, **Sync SRs**, Lock SR, **Group = Present** (všetci v skupine dostanú Present), Announce SR, **Raid lead** (zástupca), Close raid. Po uzavretí ukáže zmenu bodov, napr. `-100 (+200 -> +100)`.
- **Loot** – všetky dropy raidu a ich stav, **Collector**, **čas na roll** (10–60 s), **Test roll**.
- **Points** – rebríček: kto je na rade na každý item. Officeri môžu body upraviť.
- **Officer** – plánovanie raidov (inštancia, dátum, čas, počet SR), **Data owner** (nastavuje GM), pravidlá bodov, pridanie/odstránenie itemov z loot tabuľky, synchronizácia, zálohy, export.
- **PUG** – SR pre skupiny z worldu (nižšie).

## Rolly a loot
- **Roll okno** vyskočí každému s addonom: odpočítavanie, roll + bonus, kto ešte nerollol. Po skončení sa samo zavrie (dá sa vypnúť v Settings).
- Poradie: **SR (roll + bonus) > main spec (`/roll 100`) > off spec (`/roll 99`) > gold, na predaj (`/roll 98`)**. Remízy sa rerollujú.
- Raid manager potvrdí **Award**. Šípkou vedľa môže item dať komukoľvek v skupine bez ohľadu na výsledok.
- **Test roll** – vyskúšanie bez písania do chatu, bez pridelenia a bez zmeny bodov (fake rolly aj pohľad hráča).
- **Master loot z mobky** – pri spôsobe lootu *Master Looter* ide item víťazovi rovno. Ak sa loot okno počas rollu zavrelo, addon item rozdá pri ďalšom otvorení.
- **Collector** – hráči s addonom automaticky passnú a jeden hráč zbiera loot. Bez collectora si každý rolluje need/greed sám a addon zapíše, kto čo vyhral.
- **Auto-trade** – pri trade s víťazom addon vloží jeho itemy do trade okna. **Alt+klik** na item spustí roll.

## PUG režim
Pre skupiny z worldu. Všetko je iba u vedúceho PUGu – nič sa neposiela guilde a guildové body sa nemenia.
- **Import softres.it** (Gargul Export alebo CSV) – session sa spustí sama s raidom, počtom SR, rezerváciami aj hard reserves.
- SR prídu **šepotom** (od kohokoľvek), importom, alebo ich vedúci pridá za hráča zo zoznamu.
- **Hard reserve** – item ide hráčovi bez rollu.
- Voľba **rovnaký item viackrát** – každé SR = jeden hod navyše, počíta sa najvyšší.
- Hráči s GuildSR vidia PUG v **My SR** a dostanú roll okno. Meniť session môže iba vedúci.
- Roll sa oznamuje v raid warningu s odpočítavaním **5-4-3-2-1**. Posledných 10 PUGov sa ukladá aj s výhrami.

## SR cez šepot (pre hráčov bez addonu)
Hráč pošle šepot officerovi s addonom (v PUGu vedúcemu PUGu). Addon odpovie šepotom.

| Šepot | Čo spraví |
|---|---|
| `!sr Felstriker` | pridá item (stačí časť mena) |
| `!sr [item]` | pridá item podľa linku (shift-klik) |
| `!sr Felstriker, Eye of Rend` | viac itemov naraz |
| `!sr ubrs Felstriker` | keď je otvorených viac raidov: hyjal / barrow / ony / ubrs / strat / scholo |
| `!sr remove Felstriker` | odoberie item |
| `!sr clear` | zmaže všetky SR |
| `!sr list` | pošle späť aktuálne SR |
| `!sr help` | nápoveda |

## Kto čo môže
- **Officer** = guild rank `<=` nastavenej hodnoty (predvolene GM a rank 1). Hodnotu mení iba GM.
- **Data owner** – nastavuje ho GM (Officer → Data owner). Kým je nastavený, dáta guildy mení iba on: plánuje raidy, zapisuje dochádzku, rozdáva loot, upravuje a počíta body. Iba on posiela dáta ostatným. Bez data ownera môžu meniť všetci officeri.
- **Pred raidom** (keď sú všetci online): data owner klikne **Sync SRs** (stiahne SR a signupy od všetkých online), potom **Lock SR**. Potom už hráči nič nezmenia.
- **Zástupca** – keď data owner nemôže prísť, iný officer raid prevezme (Raid → Raid lead → Take over this raid), dá Sync SRs, vedie dochádzku, rolly a loot. Raid (body) zatvorí neskôr data owner – údaje o raide si vypýta od hocikoho online.
- **Člen** mení iba svoje vlastné SR a signup. Addon ich drží, kým ich data owner nepotvrdí. Keď mu data owner SR zmení, hráč to hneď uvidí (hráč bez addonu dostane šepot).
- Každý addon overuje rank odosielateľa sám podľa guild rosteru. Meno odosielateľa dopĺňa server hry, takže sa nedá sfalšovať.
- Dáta od rôznych officerov sa **spájajú**, nič sa nestratí (raidy, SR a signupy po hráčoch podľa času, body po hráčoch a inštanciách). Pred každou synchronizáciou si addon uloží **zálohu** (posledných 5): Officer → Backups alebo `/gsr restore`. Natrvalo ju do guildy pošle data owner (bez neho GM) cez **Send data**.

## Pravidlá bodov (predvolené)

| Situácia pri uzavretí raidu | Výsledok |
|---|---|
| Prítomný, item v SR | +100 |
| Neskoro, item v SR | +100 −50 |
| Bench (online, načas), mal SR | +100 |
| Bench bez SR | nič sa nemení |
| SR na iný item | body za pôvodný item prepadnú |
| Ospravedlnený (aj signup Can't come / Tentative) | nič sa nemení |
| Prihlásený (signup), ale pri uzavretí bez statusu | ako Bench |
| Mal SR, neprihlásil sa a neprišiel | −100 a +1 absencia |
| Nemal SR ani signup na tento raid | nič sa nemení (žiadna absencia) |
| 2 absencie po sebe | body v inštancii sa zmažú |
| Získal item | body za ten item sa zmažú |

Všetko sa dá zmeniť v záložke Officer. Body nikdy neklesnú pod 0.

## Loot tabuľky
Hyjal Summit, The Barrow Deeps, Onyxia's Lair, Upper Blackrock Spire, Stratholme a Scholomance (zdroje: conquestcapped.com, wowtbc.gg). Chýbajúci item si addon zapíše sám, keď raid manager otvorí loot bossa. Officeri môžu itemy pridať alebo odstrániť v Officer → Loot table, keď Forever zmení loot.

## Príkazy

| Príkaz | |
|---|---|
| `/gsr` | otvorí / zavrie okno |
| `/gsr roll [item]` · `/gsr testroll [item]` | roll · testovací roll |
| `/gsr announce` | návod na SR do raidu |
| `/gsr requestsr` · `/gsr versions` | Sync SRs (data owner) · verzie addonu online členov |
| `/gsr sync` | poslať dáta guilde (data owner; bez neho GM) |
| `/gsr backups` · `/gsr restore <n>` | zoznam / obnovenie záloh |
| `/gsr pug` | výpis aktuálnej PUG session |
| `/gsr export` | JSON export |
| `/gsr log` · `/gsr chat` | log správ · výpis správ aj do chatu |
| `/gsr minimap` · `/gsr notify` · `/gsr whisper` · `/gsr hidewhispers` | prepínače |
| `/gsr autotrade` · `/gsr autopass` · `/gsr altclick` | prepínače loot mastera |

## Obmedzenia
- Forever má Midnight obmedzenia pre addony („secret values“). Addon preto neposiela veľké dáta počas boja a správy, ktoré sa počas boja s bossom nepodarí poslať, skúsi poslať neskôr.
- Addony nemajú prístup na internet. Budúci Discord bot by fungoval cez malú pomocnú aplikáciu, ktorá číta uložené dáta addonu.
- Rozdávanie z mobky vyžaduje spôsob lootu *Master Looter* a teba ako master lootera.
- V battlegroundoch hra obmedzuje linkovanie itemov do chatu.

## Vydanie novej verzie
Zvýšiť verziu v `GuildSR.toc` a `Core.lua`, dopísať `## vX.Y.Z` do `CHANGELOG.md` a poslať do `main`. Potom na GitHube **Releases → Draft a new release → tag `vX.Y.Z`** → Publish. GitHub Actions zabalí zip, nahrá ho na CurseForge a priloží k releasu.

## Knižnice tretích strán
[LibDeflate](https://github.com/SafeteeWoW/LibDeflate) (zlib License) a LibStub (public domain) – na čítanie exportov zo softres.it v PUG režime.
