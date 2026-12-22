<p align="center"><img src="Media/banner.png" alt="GuildSR" width="760"></p>

# GuildSR – Soft Reserve, body a loot master pre WoW Forever

[English version](README.md) · Licencia: [MIT](LICENSE)

Rozhranie addonu je v angličtine (od verzie 0.2.4).

Addon pre **World of Warcraft: Forever 1.60.1** (`## Interface: 16001`).

## Inštalácia
Priečinok `GuildSR` skopíruj do `Interface\AddOns` v inštalácii WoW Forever, takže vznikne cesta `...\Interface\AddOns\GuildSR\GuildSR.toc`. V hre otvoríš okno príkazom `/gsr`.

Addon si musí nainštalovať každý člen guildy. Dáta sa medzi hráčmi synchronizujú automaticky cez guild kanál.

## Správy addonu
Správy addonu sa nepíšu do chatu, ukladajú sa do záložky **Log** (posledných 300). Dôležité správy (potvrdenie SR, chyby, odmietnuté SR, trade) navyše krátko bliknú na obrazovke. `/gsr chat` alebo tlačidlo v záložke Log zapne aj výpis do chatu. Odpovede na `/gsr` príkazy idú vždy do chatu.

Ak má hráč starú verziu addonu, pri prvej správe od novšej verzie dostane okno s upozornením, správu do chatu a v titulku okna addonu sa zobrazí červené *OUTDATED*. Upozornia sa aj hráči so staršími verziami, ktoré tento systém ešte nemajú.

## Ovládanie
- **Minimap tlačidlo:** ľavý klik otvorí/zatvorí okno, pravý klik otvorí záložku Raid, ťahaním sa posúva okolo minimapy. `/gsr minimap` ho skryje alebo zobrazí.
- **Výber raidu:** klik na názov raidu hore v okne. Otvorené raidy sú v zozname prvé. Naraz môže byť otvorených viac raidov (napr. Hyjal a UBRS v jednom týždni). Pri lootovaní addon sám vyberie otvorený raid pre inštanciu, v ktorej práve si.
- **Officer nastaví SR hráčovi:** záložka Raid → *Edit SR* pri hráčovi, alebo v záložke My SR tlačidlo *SR for: ...* vľavo dole. Officer môže meniť SR aj po zamknutí.
- **Upozornenia:** officer dostane do chatu správu, keď niekto odošle SR. Vypnúť/zapnúť: `/gsr notify`.

## SR cez šepot (pre hráčov bez addonu)
Hráč pošle šepot **ktorémukoľvek officerovi, ktorý má addon a je online**. Addon odpovie šepotom.

| Šepot | Čo spraví |
|---|---|
| `!sr Felstriker` | pridá item do SR (stačí časť mena, nezáleží na veľkých písmenách) |
| `!sr [item]` | pridá item podľa linku (shift-klik) |
| `!sr Felstriker, Eye of Rend` | viac itemov naraz |
| `!sr ubrs Felstriker` | keď je otvorených viac raidov: hyjal / barrow / ony / ubrs |
| `!sr remove Felstriker` | odoberie item |
| `!sr clear` | zmaže všetky SR |
| `!sr list` | pošle späť aktuálne SR a body |
| `!sr help` | nápoveda |

Platia rovnaké pravidlá ako v addone (počet SR, zámok, item musí byť v inštancii). Šepkať môžu iba členovia guildy alebo hráči v officerovej skupine. Officer môže návod jedným klikom poslať do raidu tlačidlom *Announce SR (/rw)* v záložke Raid (alebo `/gsr announce`). Officer si to môže vypnúť cez `/gsr whisper` a skryť tieto šepoty v chate cez `/gsr hidewhispers`.

## Loot master (záložka Loot)
- **Rozpoznanie lootu:** keď officer otvorí loot okno bossa, všetky itemy od nastavenej kvality (predvolene epic) sa zapíšu do záložky *Loot*. Addon číta aj správy „X receives loot: [item]“, takže vie, kto item reálne má.
- **Zberač (Collector):** officer v záložke Loot nastaví hráča, ktorý zbiera loot. Hráči s addonom potom pri group loot rolloch automaticky passnú, zberač dá need/greed. Platí iba v inštancii otvoreného raidu a iba ak je zberač v skupine. Zberač by mal byť officer, aby sa tradeovanie zapisovalo. Vypnutie pre seba: `/gsr autopass`.
- **Pridelenie:** *Roll* (so SR bonusmi), alebo *Award...* (hráč, Disenchant, Guild bank, späť na pending, odstrániť). Rýchla skratka: **Alt+klik** na item v taške, v loot okne alebo v chate spustí roll (`/gsr altclick` vypne).
- **Odovzdanie:** ak hra dovolí master loot a loot okno je otvorené, item ide víťazovi priamo. Inak cez trade: *Trade* otvorí trade s víťazom a addon mu pridelené itemy sám vloží do trade okna (`/gsr autotrade` vypne). Po dokončení tradu sa drop označí ako hotový.

## Kto čo môže
- **Officer** je každý s guild rankom `<=` nastavenej hodnoty (predvolene 0 = GM a 1 = officer). Môže vytvoriť raid, zamknúť alebo odomknúť SR, zapisovať dochádzku, spustiť roll, prideliť item, uzavrieť raid, upraviť body a meniť pravidlá. Hodnotu officer ranku môže zmeniť iba GM.
- **Člen** si môže iba vybrať a odoslať vlastné SR, a to len kým je raid otvorený.
- Každý addon pri prijatí zmeny overí guild rank odosielateľa. Ak člen pošle zmenu, na ktorú nemá právo, ostatné addony ju odmietnu.

## Priebeh raidu
1. **Officer → Create raid** (alebo tlačidlo *Create raid* v záložke Raid) (Hyjal Summit / Barrow Deeps / Onyxia, počet SR).
2. **Hráči → My SR**: zaškrtnú itemy a dajú *Submit SR*. Pri každom iteme vidia svoj nabraný bonus.
3. **Officer → Raid → Lock SR** pred pullom.
4. **Officer → Load present** označí všetkých v skupine ako *Present*. Bench, meškanie a ospravedlnenie sa nastavia tlačidlom *Status...* (výber zo zoznamu). Funguje až po vytvorení raidu v kroku 1.
5. **Loot**: keď officer otvorí loot okno bossa, vedľa sa ukáže panel s itemmi a tlačidlom *Roll*. Roll sa dá spustiť aj príkazom `/gsr roll [shift-klik na item]`.
   - Addon v raide oznámi, kto má item v SR a s akým bonusom.
   - Hráči dajú `/roll` alebo kliknú na tlačidlo v okne. Výsledok je roll + bonus a ak má item niekto v SR, počítajú sa iba rolly SR hráčov.
   - Officer potvrdí *Award* a víťazovi sa body za ten item vynulujú.
6. **Officer → Close raid**: body sa prepočítajú a dáta sa pošlú celej guilde.

## Pravidlá bodov (ako sú naprogramované)
Všetky čísla sa dajú zmeniť v záložke Officer. Body sa vedú pre hráča + inštanciu + item.

| Situácia pri uzavretí raidu | Výsledok |
|---|---|
| Prítomný, item v SR | +100 (prvý raid 0 → 100, takže 10. raid za sebou = +900) |
| Neskoro, item v SR | +100 −50 |
| Bench (online, načas), mal SR | +100 |
| Bench bez SR | nič nezíska, nič nestratí |
| Prítomný/bench, ale SR na iný item | body za pôvodný item prepadnú |
| Ospravedlnený | nič sa nemení |
| Mal SR a neprišiel bez ospravedlnenia | −100 na SR itemoch, +1 absencia |
| Nemal SR a nebol prítomný, ale má body | +1 absencia (bez mínusu) |
| 2 absencie po sebe | všetky body v inštancii sa zmažú |
| Získal item | body za ten item sa zmažú |

Body nikdy neklesnú pod 0. Hráč so SR, ktorému officer nenastaví stav, sa pri uzavretí berie ako *Neprišiel*. Addon na to pred uzavretím upozorní.

## Databáza itemov
`Data/LootTables.lua` obsahuje kompletné loot tabuľky fázy 1 (stav k 21. 12. 2026, zdroj: conquestcapped.com, ID z odkazov na Wowhead):
- **Hyjal Summit**: 13 bossov + trash, 240 itemov
- **The Barrow Deeps**: 9 bossov (vrátane Umbrinotha) + trash, 105 itemov
- **Onyxia's Lair**: 20 itemov (vrátane tokenov na tier helmu)
- **Stratholme** a **Scholomance** (5 hráčov): kompletné loot tabuľky, sledujú sa aj modré (rare) itemy. Zdroj: wowtbc.gg.
- **Upper Blackrock Spire** (10 hráčov): 10 bossov + trash, 81 itemov. Zdroj: wowtbc.gg. Táto stránka berie dropy pôvodných dungeonov z Classic tabuliek, takže niektoré itemy mohli byť vo Forever presunuté.

Každý item má ItemID a anglické meno. Podľa mena sa dá v záložke *My SR* vyhľadávať (pole vpravo hore, hľadá aj podľa bossa). Skutočný názov, ikonu a tooltip si addon berie z hry.

Ak niektorý item chýba, addon si ho zapíše sám, keď officer otvorí loot okno bossa. Officer ho môže pridať aj ručne v záložke Officer (ItemID alebo shift-klik).

## Keď sa SR od člena neukáže u officera
1. Všetci musia mať **rovnakú verziu** addonu. Officer uvidí v chate upozornenie, keď niekto má starú verziu. Tlačidlo *Versions* v záložke Officer (alebo `/gsr versions`) vypíše verzie online členov.
2. Člen po odoslaní SR dostane potvrdenie „Your SR was received by …“. Ak nepríde do 15 sekúnd, addon ho upozorní.
3. Ak officer SR odmietne, v chate uvidí červené **„Rejected SR from …“** s dôvodom.
4. *Request SRs* (záložka Officer, `/gsr requestsr`) požiada všetkých online členov, aby SR poslali znova.
5. `/gsr comm` vypisuje každú prijatú addon správu (na hľadanie chýb).

## Známe obmedzenia
- Kód je zatiaľ **netestovaný v hre**. Prvé spustenie treba skúsiť s 2–3 ľuďmi.
- Forever má Midnight obmedzenia pre addony („secret values“). Addon preto neposiela dáta počas boja a rolly vyhodnocuje až po boji.
- Ak nie je online žiadny officer, SR sa uloží u hráča a odošle sa znova, keď sa officer pripojí.
- Officer, ktorý bol offline, dostane pri prihlásení najnovšie dáta od iného officera. Ak práve nikto iný nie je online, treba použiť tlačidlo *Send data to guild*.

## Ďalšie kroky
- **Krok 3:** prihlasovanie na raidy v addone (prihlásený / ospravedlnený / bench) a automatická dochádzka.
- **Krok 4:** Discord bot. WoW addon nemá prístup na internet, takže prepojenie pôjde cez export/import textu (JSON export už je v záložke Officer) alebo cez malú desktop aplikáciu, ktorá číta súbor `WTF\Account\<účet>\SavedVariables\GuildSR.lua`.

## Vydanie novej verzie (automaticky na GitHub a CurseForge)
Jednorazové nastavenie v GitHube (*Settings → Secrets and variables → Actions*):
- **Secret** `CF_API_TOKEN`: API token z CurseForge.
- **Variable** `CF_PROJECT_ID`: číselné ID projektu na CurseForge (pravý panel na stránke projektu).
- **Variable** `CF_GAME_VERSIONS` (nepovinné): verzie hry oddelené čiarkou, predvolene `1.60.1`.

Vydanie: zvýšiť verziu v `GuildSR.toc` (`## Version:`) a v `Core.lua` (`ns.VERSION`), dopísať `## vX.Y.Z` do `CHANGELOG.md`, commitnúť a pushnúť tag `vX.Y.Z`. GitHub Actions potom skontroluje verziu, zabalí `GuildSR-vX.Y.Z.zip`, nahrá ho na CurseForge a vytvorí GitHub Release.
