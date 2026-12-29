-- GuildSR Slovak tooltips. Keys are the English texts.
local _, ns = ...
ns.LOCALE = ns.LOCALE or {}
ns.LOCALE.sk = {
  ["Hides the raid cooldowns window. Turn it on again in Settings or with the button on the raid control panel."] =
    "Skryje okno raid cooldownov. Znova ho zapneš v Settings alebo tlačidlom na raid control paneli.",
  ["Choose which cooldowns this window shows. Turned-off ones (and the whole window turned off in Settings) ignore the messages from the others."] =
    "Vyber, ktoré cooldowny okno ukazuje. Vypnuté (aj celé okno vypnuté v Settings) ignorujú správy od ostatných.",
  ["No GuildSR on this player (or no report yet), so the cooldown can't be seen. The game doesn't let addons read the combat log."] =
    "Tento hráč nemá GuildSR (alebo ešte neposlal stav), takže cooldown nevidno. Hra addonom nedovolí čítať combat log.",
  ["The spell is not learned yet."] =
    "Kúzlo sa ešte nenaučil.",
  ["Melee with the tanks and a paladin (Devotion / Retribution Aura), casters and hunters with a shaman (Mana Spring) and the shadow priest (Dark Inspiration), healers together with a shaman and a paladin (Mana Spring, Mana Tide, Concentration Aura). Battle Shout, Trueshot, Leader of the Pack / Moonkin, Strength of Earth, Grace of Air and Windfury reach the whole raid, so they don't decide the groups."] =
    "Melee s tankami a paladinom (Devotion / Retribution Aura), casteri a hunteri so shamanom (Mana Spring) a shadow priestom (Dark Inspiration), healeri spolu so shamanom a paladinom (Mana Spring, Mana Tide, Concentration Aura). Battle Shout, Trueshot, Leader of the Pack / Moonkin, Strength of Earth, Grace of Air a Windfury platia pre celý raid, takže o skupinách nerozhodujú.",
  ["One healer in each group (Tranquility and healing totems reach only the group), tanks spread over the first groups, then melee and ranged evenly. Good default for most raids."] =
    "Jeden healer v každej skupine (Tranquility a liečivé totemy pôsobia len na skupinu), tanky rozdelené do prvých skupín, potom rovnomerne melee a ranged. Dobrá voľba pre väčšinu raidov.",
  ["Group 1: tanks with a paladin healer (Devotion Aura). Then melee groups with a paladin (Retribution Aura) and caster / hunter groups with a shaman healer (Mana Spring). Every group gets one healer - like the example layouts in the WoW Forever guides."] =
    "Skupina 1: tanky s paladin healerom (Devotion Aura). Potom melee skupiny s paladinom (Retribution Aura) a caster / hunter skupiny so shaman healerom (Mana Spring). Každá skupina dostane jedného healera - ako vzorové zostavy v návodoch pre WoW Forever.",
  ["Group 1 gets the tanks and up to two healers (a paladin and a priest or druid if possible) so party heals land on the tanks. The other healers and the damage dealers are spread evenly. Good for bosses with heavy tank damage."] =
    "Skupina 1 dostane tanky a až dvoch healerov (podľa možnosti paladina a priesta alebo druida), aby skupinové heal-y padali na tanky. Ostatní healeri a damage dealeri sa rozdelia rovnomerne. Vhodné na bossov, ktorí silno bijú tanky.",
  ["Healer and elemental shaman totems for this group only (Mana Tide: restoration). Also Tremor, Grounding, Stoneskin / Windwall, Poison / Disease Cleansing."] =
    "Totemy healer a elemental shamana iba pre túto skupinu (Mana Tide: restoration). Aj Tremor, Grounding, Stoneskin / Windwall, Poison / Disease Cleansing.",
  ["Devotion (tanks, melee), Retribution (melee) or Concentration (casters, healers) - one aura per paladin, this group only."] =
    "Devotion (tanky, melee), Retribution (melee) alebo Concentration (casteri, healeri) - jedna aura na paladina, iba pre túto skupinu.",
  ["Shadow priest: more Spirit (mana) and healing for this group."] =
    "Shadow priest: viac Spirit (mana) a liečenia pre túto skupinu.",
  ["Warlock imp: Stamina for this group."] =
    "Warlockov imp: Stamina pre túto skupinu.",
  ["Tranquility (druid) heals only this group. Prayer of Healing heals the group of the priest's target, so priests can heal any group."] =
    "Tranquility (druid) lieči iba túto skupinu. Prayer of Healing lieči skupinu priestovho cieľa, takže priesti môžu liečiť hocijakú skupinu.",
  ["Enhancement shaman totems for the whole raid. Windfury and Grace of Air are both Air totems: one shaman puts down only one of them."] =
    "Totemy enhancement shamana pre celý raid. Windfury a Grace of Air sú oba Air totemy: jeden shaman položí iba jeden z nich.",
  ["Attack power (Marksmanship)."] =
    "Attack power (Marksmanship).",
  ["Priest buffs for the whole raid."] =
    "Priest buffy pre celý raid.",
  ["Druid buff for the whole raid."] =
    "Druid buff pre celý raid.",
  ["One Blessing per paladin on each player - more paladins, more Blessings."] =
    "Jeden Blessing od každého paladina na každého hráča - viac paladinov, viac Blessingov.",
  ["Mage buff for the whole raid."] =
    "Mage buff pre celý raid.",
  ["Major armor reduction on the boss (warrior Sunder Armor or rogue Expose Armor - they don't stack)."] =
    "Veľké zníženie brnenia bossa (warrior Sunder Armor alebo rogue Expose Armor - nesčítajú sa).",
  ["Armor reduction on the boss (druid)."] =
    "Zníženie brnenia bossa (druid).",
  ["One warlock keeps up one curse - more warlocks, more curses."] =
    "Jeden warlock udrží jednu curse - viac warlockov, viac cursov.",
  ["Less boss damage: attack power and attack speed reduction (warrior; also bear druid and retribution paladin)."] =
    "Menej damage od bossa: zníženie attack poweru a rýchlosti útoku (warrior; aj bear druid a retribution paladin).",
  ["Judgement of Wisdom, Light or the Crusader (paladin)."] =
    "Judgement of Wisdom, Light alebo the Crusader (paladin).",
  ["Mortal Strike (arms warrior) or Wound Poison (rogue)."] =
    "Mortal Strike (arms warrior) alebo Wound Poison (rogue).",
  ["Drag: move around the minimap"] =
    "Ťahaním: posunieš okolo minimapy",
  ["Click: open / hide.  Right-click: turn off.  To move it open the game's Edit Mode: drag it to any edge (at the top or bottom the icons are side by side). Each Edit Mode layout keeps its own position."] =
    "Klik: otvoriť / skryť.  Pravý klik: vypnúť.  Presúva sa v Edit Mode hry: potiahni ho k hocijakému okraju (hore alebo dole sú ikonky vedľa seba). Každý layout v Edit Mode si pamätá vlastnú polohu.",
  ["Move it in the game's Edit Mode. The leader can change or cancel it with the Break button."] =
    "Presúva sa v Edit Mode hry. Leader ho zmení alebo zruší tlačidlom Break.",
  ["Drag to a group, or click and then click a group. Right-click: back to the list."] =
    "Potiahni do skupiny, alebo klikni a potom klikni na skupinu. Pravý klik: späť do zoznamu.",
  ["Splits everyone automatically by the buffs that reach only the party: tanks and melee with a paladin (Devotion / Retribution), casters with a shaman (Mana Spring) and the shadow priest, healers together with a shaman and a paladin. Bench and Tentative go last."] =
    "Rozdelí všetkých automaticky podľa buffov, ktoré pôsobia len na skupinu: tanky a melee s paladinom (Devotion / Retribution), casterov so shamanom (Mana Spring) a shadow priestom, healerov spolu so shamanom a paladinom. Bench a Tentative idú posledné.",
  ["Ready-made ways to build the groups, with a short explanation of each."] =
    "Hotové spôsoby, ako zostaviť skupiny, s krátkym vysvetlením každého.",
  ["Takes the groups everyone is in right now in the game raid."] =
    "Zoberie skupiny, v ktorých sú všetci práve teraz v hernom raide.",
  ["Saves the plan for this raid and sends it to the guild. Every player sees their group in this tab and gets a message."] =
    "Uloží plán pre tento raid a pošle ho guilde. Každý hráč uvidí svoju skupinu v tejto záložke a dostane správu.",
  ["Drag into a group to plan a slot for this spec before everyone signs up (click: add it to the list). Right-click a slot in the list to remove it, right-click here to remove all slots."] =
    "Potiahni do skupiny a naplánuješ miesto pre tento spec ešte predtým, ako sa všetci prihlásia (klik: pridať do zoznamu). Pravý klik na miesto v zozname ho odstráni, pravý klik sem odstráni všetky.",
  ["On (lit): everyone who joins the raid - for example after Invite signups - goes straight into their planned group - the plan you see here (saved or not), otherwise the saved plan of the nearest open raid. Players already in the raid are not moved; if the group is full or the player isn't in the plan, chat says so. During combat it waits until the fight ends.\n\nOff: players join the group the game puts them in; use Apply to raid to move everyone."] =
    "Zapnuté (svieti): každý, kto sa pridá do raidu - napríklad po Invite signups - ide rovno do svojej naplánovanej skupiny - podľa plánu, ktorý vidíš tu (uloženého aj neuloženého), inak podľa uloženého plánu najbližšieho otvoreného raidu. Hráčov, ktorí už v raide sú, nepresúva; ak je skupina plná alebo hráč nie je v pláne, napíše to do chatu. Počas boja počká, kým boj skončí.\n\nVypnuté: hráči sa pridajú do skupiny, kam ich dá hra; na presun všetkých použi Apply to raid.",
  ["Moves the players in your game raid into their planned groups (raid leader or assistant, not in combat). Players who are not in the raid are skipped."] =
    "Presunie hráčov v tvojom hernom raide do naplánovaných skupín (raid leader alebo assistant, nie v boji). Hráčov, ktorí v raide nie sú, preskočí.",
  ["How many seconds players have to /roll after the raid lead starts a roll. Everyone with GuildSR gets the roll window with a countdown."] =
    "Koľko sekúnd majú hráči na /roll, keď raid lead spustí roll. Každý s GuildSR dostane roll okno s odpočítavaním.",
  ["The player who collects all loot (epic+ by default). Raiders with GuildSR auto-pass on group loot rolls in this raid, the collector rolls need/greed."] =
    "Hráč, ktorý zbiera všetok loot (predvolene epic a lepší). Raideri s GuildSR v tomto raide automaticky passujú group loot rolly, collector rolluje need/greed.",
  ["Awarded items are handed over by trade - GuildSR puts them into the trade window."] =
    "Pridelené predmety sa odovzdávajú trade-om - GuildSR ich sám vloží do trade okna.",
  ["Try the roll window without anything real happening: nothing is posted to raid chat, nothing is awarded and no points change."] =
    "Vyskúšaj roll okno bez skutočných následkov: nič sa nepošle do raid chatu, nič sa nepridelí a body sa nezmenia.",
  ["Group members with GuildSR see it too, marked TEST. Use 'Add fake rolls' to test alone and 'Player view' to see what raiders see."] =
    "Členovia skupiny s GuildSR ho vidia tiež, označené TEST. 'Add fake rolls' na testovanie samého a 'Player view' na zobrazenie, čo vidia raideri.",
  ["Opens a short guide for raiders, officers, rolls, PUG and the raid tools."] =
    "Otvorí krátky návod pre raiderov, officerov, rolly, PUG a raid nástroje.",
  ["Click, then press the key (with Shift / Ctrl / Alt if you like). Also in Esc -> Key Bindings -> AddOns -> GuildSR."] =
    "Klikni a potom stlač kláves (podľa chuti so Shift / Ctrl / Alt). Nájdeš ho aj v Esc -> Key Bindings -> AddOns -> GuildSR.",
  ["A player who already won an item with a main spec roll in this raid rolls after everyone else on the next main spec rolls (still before off spec and gold).\n\nGuild rule = the rule from Point rules. On / Off = only for this raid. You can change it later by clicking the raid under Planned raids."] =
    "Hráč, ktorý už v tomto raide vyhral predmet main spec rollom, rolluje pri ďalších main spec rolloch až po všetkých ostatných (stále pred off spec a gold).\n\nGuild rule = pravidlo z Point rules. On / Off = iba pre tento raid. Neskôr to zmeníš kliknutím na raid v Planned raids.",
  ["Plans the raid from a Raid-Helper event (Discord bot): instance, date and time, and everyone who signed up with role, class and spec. Data owner only."] =
    "Naplánuje raid z Raid-Helper eventu (Discord bot): inštancia, dátum a čas a všetci prihlásení s rolou, classou a specom. Iba data owner.",
  ["The instance of the raid you plan. It also picks the loot table for Add / Remove item."] =
    "Inštancia raidu, ktorý plánuješ. Podľa nej sa vyberá aj loot table pre Add / Remove item.",
  ["Day of the raid as dd.mm., e.g. 24.12. Empty = today. A raid can't be planned in the past."] =
    "Deň raidu ako dd.mm., napr. 24.12. Prázdne = dnes. Raid sa nedá naplánovať do minulosti.",
  ["Start time as hh:mm in YOUR computer's time, e.g. 20:00. Empty = the current time. A raid can't be planned in the past.\n\nEveryone sees the raid in their own time: planned for 20:00 in the UK, players in Slovakia see 21:00. The server time is shown below for comparison."] =
    "Čas začiatku ako hh:mm v čase TVOJHO počítača, napr. 20:00. Prázdne = aktuálny čas. Raid sa nedá naplánovať do minulosti.\n\nKaždý vidí raid vo svojom čase: naplánovaný na 20:00 v UK, hráči na Slovensku vidia 21:00. Nižšie je pre porovnanie čas servera.",
  ["How many items each player can soft-reserve in this raid, 1 to 20. Empty = the value of 'SR per raid' in the point rules (default 2)."] =
    "Koľko predmetov si každý hráč môže soft-reserve v tomto raide, 1 až 20. Prázdne = hodnota 'SR per raid' z point rules (predvolene 2).",
  ["Puts this day into Date (and 20:00 into Time if it is empty)."] =
    "Vloží tento deň do Date (a 20:00 do Time, ak je prázdny).",
  ["Creates the raid for the whole guild. Players can then sign up (Signups tab) and set their SRs (My SR tab)."] =
    "Vytvorí raid pre celú guildu. Hráči sa potom môžu prihlásiť (záložka Signups) a nastaviť SR (záložka My SR).",
  ["Saves the point rules for the whole guild. They apply to raids closed from now on."] =
    "Uloží point rules pre celú guildu. Platia pre raidy zatvorené odteraz.",
  ["An ItemID, a part of the item name, or shift-click an item to paste its link."] =
    "ItemID, časť názvu predmetu, alebo Shift-klik na predmet vloží jeho link.",
  ["Which boss drops the item - only used to group the items in the lists."] =
    "Ktorý boss predmet dropuje - iba na zoskupenie predmetov v zoznamoch.",
  ["Adds the item to the loot table of the instance picked under Plan a raid, for the whole guild. Items from boss loot windows are added automatically."] =
    "Pridá predmet do loot table inštancie vybranej v Plan a raid, pre celú guildu. Predmety z loot okien bossov sa pridávajú samy.",
  ["Removes the item from that loot table for the whole guild (e.g. Forever changed the loot). Points stay. If it drops again, it is added back automatically."] =
    "Odstráni predmet z loot table pre celú guildu (napr. Forever zmenil loot). Body zostanú. Keď znova padne, pridá sa sám.",
  ["REQUEST DATA (officers): asks the data owner for fresh data. The data owner collects SRs and signups from everyone online (like Sync SRs), waits a moment and sends you the result. Only when both of you are online, at most every 3 minutes for the whole guild, and not during combat or a roll.\n\nSEND DATA (data owner): Sends YOUR data to everyone online and REPLACES theirs completely: raids (also closed), SRs, signups, attendance, awards, everyone's points, loot table changes and point rules (officer rank only from the GM). Your data also counts as the newest, so an officer with older data cannot overwrite it later.\n\nNot changed: personal settings, PUG sessions and PUG history, backups, the log (only added to). Unconfirmed SRs of players are re-sent, so they are not lost.\n\nNot needed normally - sync runs by itself. Use it after restoring a backup (/gsr restore) or to fix wrong data for everyone at once. Only the data owner can do it (the GM when no data owner is set)."] =
    "REQUEST DATA (officeri): požiada data ownera o čerstvé dáta. Data owner zozbiera SR a prihlášky od všetkých online (ako Sync SRs), chvíľu počká a pošle ti výsledok. Iba keď ste online obaja, najviac raz za 3 minúty pre celú guildu a nie počas boja alebo rollu.\n\nSEND DATA (data owner): Pošle TVOJE dáta všetkým online a ich dáta ÚPLNE NAHRADÍ: raidy (aj zatvorené), SR, prihlášky, dochádzku, výhry, body všetkých, zmeny loot table a point rules (officer rank iba od GM). Tvoje dáta sa zároveň berú ako najnovšie, takže officer so staršími dátami ich neskôr neprepíše.\n\nNezmení sa: osobné nastavenia, PUG sessions a PUG história, zálohy, log (iba sa doplní). Nepotvrdené SR hráčov sa pošlú znova, takže sa nestratia.\n\nBežne netreba - synchronizácia beží sama. Použi to po obnove zálohy (/gsr restore) alebo na opravu zlých dát u všetkých naraz. Môže to iba data owner (GM, ak data owner nie je nastavený).",
  ["Set by the GM. The data owner is the one officer who owns the guild's data: plans raids, closes them (points) and sends the data to everyone. Players send their SRs and signups to the data owner (Sync SRs in the Raid tab before the raid). Each raid can still be run by another officer (Raid lead in the Raid tab), but the data owner closes it. Without a data owner, all officers can change data.\n\nTo change the data owner, the current and the new one must both be online: the data is handed over first, and only when the new one has all of it does the role change."] =
    "Nastavuje GM. Data owner je jeden officer, ktorý spravuje dáta guildy: plánuje raidy, zatvára ich (body) a posiela dáta všetkým. Hráči posielajú SR a prihlášky data ownerovi (Sync SRs v záložke Raid pred raidom). Každý raid môže viesť aj iný officer (Raid lead v záložke Raid), ale zatvára ho data owner. Bez data ownera môžu dáta meniť všetci officeri.\n\nNa zmenu data ownera musia byť online súčasný aj nový: najprv sa odovzdajú dáta a rola sa zmení, až keď ich nový má všetky.",
  ["Shows in the Log which GuildSR version the online guild members use."] =
    "Ukáže v Logu, akú verziu GuildSR používajú členovia guildy online.",
  ["All data as JSON text to copy (for a spreadsheet or a future Discord bot)."] =
    "Všetky dáta ako JSON text na skopírovanie (do tabuľky alebo pre budúceho Discord bota).",
  ["Only the data owner makes and restores backups: one every day by itself, before a guild reset, before a restore, or by hand (the last 5 are kept, plus the one before the last reset). Restore one, then use Send data to share it.\n\nOfficers and the GM can request a copy of the data owner's data when both are online. The copy is the data at that moment; it can be restored only by whoever is the data owner."] =
    "Zálohy robí a obnovuje iba data owner: jednu každý deň sám, pred resetom guildy, pred obnovou alebo ručne (drží sa posledných 5 plus tá pred posledným resetom). Obnov jednu a potom ju zdieľaj cez Send data.\n\nOfficeri a GM môžu požiadať o kópiu dát data ownera, keď sú online obaja. Kópia sú dáta v tej chvíli; obnoviť ju môže iba ten, kto je data owner.",
  ["Deletes the data of the whole guild: all raids, SRs, signups, attendance, loot history, everyone's points and the log. Settings (rules, loot tables, officer rank) and the data owner stay.\n\nOnly the data owner can do it, with the reset password the GM sets here, by typing DELETE and confirming. The data owner's addon saves a backup first, which the data owner can restore in Backups and send with Send data. Players who are offline now are reset when they log in."] =
    "Zmaže dáta celej guildy: všetky raidy, SR, prihlášky, dochádzku, históriu lootu, body všetkých a log. Nastavenia (pravidlá, loot tables, officer rank) a data owner zostanú.\n\nMôže to iba data owner, s reset heslom, ktoré tu nastaví GM, napísaním DELETE a potvrdením. Addon data ownera najprv uloží zálohu, ktorú môže obnoviť v Backups a poslať cez Send data. Hráči, ktorí sú teraz offline, sa resetujú pri prihlásení.",
  ["Deletes this raid for the whole guild, with its SRs and signups."] =
    "Zmaže tento raid pre celú guildu aj s jeho SR a prihláškami.",
  ["Change SR per player or the +1 main spec rule for this raid, or open it in My SR."] =
    "Zmeň SR na hráča alebo +1 main spec pravidlo pre tento raid, alebo ho otvor v My SR.",
  ["With 3 SR a player can put all 3 on one item. Every SR on the item = one more /roll, the highest roll counts."] =
    "S 3 SR môže hráč dať všetky 3 na jeden predmet. Každé SR na predmete = jeden /roll navyše, platí najvyšší hod.",
  ["Paste the softres.it export: the session starts by itself with the raid, SR count and all reserves from softres.it."] =
    "Vlož export zo softres.it: session sa spustí sama s raidom, počtom SR a všetkými rezerváciami zo softres.it.",
  ["Only COLLECTS, nothing is overwritten: asks all online players to send their SRs and signups again (also the ones they set while you were offline) gets the data of raids run by a substitute, and reads the in-game calendar replies for the next raid.\n\nUse it a few minutes before the raid, then Lock SR."] =
    "Iba ZBIERA, nič sa neprepíše: požiada všetkých hráčov online, aby znova poslali svoje SR a prihlášky (aj tie, ktoré nastavili, keď si bol offline), získa dáta raidov, ktoré viedol zástupca, a načíta odpovede z herného kalendára pre najbližší raid.\n\nPouži to pár minút pred raidom a potom Lock SR.",
  ["Everyone who is in your party / raid group right now (and online) gets Present. Players who already have a status keep it."] =
    "Každý, kto je práve teraz v tvojej partii / raide (a online), dostane Present. Hráči, ktorí už majú status, si ho nechajú.",
  ["Locked SRs can't be changed by players (officers can still edit them).\n\nAuto lock: with the rule \"Auto lock SR\" on (Officer tab), the data owner's addon locks the SRs by itself 2 minutes after the raid start time (at least 30 minutes after the raid was planned). A raid that was locked once is not locked again - if you unlock it here, it stays open."] =
    "Zamknuté SR hráči nemôžu meniť (officeri ich upraviť môžu).\n\nAuto lock: so zapnutým pravidlom \"Auto lock SR\" (záložka Officer) addon data ownera zamkne SR sám 2 minúty po začiatku raidu (najskôr 30 minút po naplánovaní raidu). Raid, ktorý sa raz zamkol, sa znova nezamyká - ak ho tu odomkneš, zostane otvorený.",
  ["Writes the answers from the Signups tab into the attendance, only for players who have NO status yet:\n- Can't come -> Excused (no penalty, no absence)\n- Bench OK -> Bench (+bench bonus if they have an SR)\nSign up and Tentative stay without status. Players who already have a status are not changed.\n\nUse it after Group = Present, so the players who are not in the group are sorted out. Then check the rest and mark real no-shows as No-show. (At Close raid, signed-up players without a status get Bench anyway.)"] =
    "Zapíše odpovede zo záložky Signups do dochádzky, iba hráčom, ktorí ešte NEMAJÚ status:\n- Can't come -> Excused (bez trestu, nepočíta sa ako absencia)\n- Bench OK -> Bench (+bench bonus, ak majú SR)\nSign up a Tentative zostanú bez statusu. Hráčom, ktorí už status majú, sa nezmení.\n\nPouži to po Group = Present, aby sa oddelili hráči, ktorí v skupine nie sú. Potom skontroluj zvyšok a skutočné neúčasti označ ako No-show. (Pri Close raid dostanú prihlásení hráči bez statusu aj tak Bench.)",
  ["The officer who runs this raid in the addon: attendance, lock, rolls and awarding loot. Normally the data owner (Officer tab); if they cannot come, another officer takes over. The data owner closes the raid. This is not the person who picks up the loot - that is the Collector (Loot tab)."] =
    "Officer, ktorý vedie tento raid v addone: dochádzka, zámok, rolly a prideľovanie lootu. Normálne data owner (záložka Officer); ak nemôže prísť, prevezme to iný officer. Raid zatvára data owner. Nie je to ten, kto zbiera loot - to je Collector (záložka Loot).",
  ["Moves the raid to another day or time (for example not enough players today). Signups and SRs stay; locked SRs open again (if the raid hasn't started yet) and lock at the new time. You can announce the new date in guild chat."] =
    "Presunie raid na iný deň alebo čas (napríklad dnes nie je dosť hráčov). Prihlášky a SR zostanú; zamknuté SR sa znova otvoria (ak raid ešte nezačal) a zamknú sa v novom čase. Nový dátum môžeš oznámiť v guild chate.",
  ["Starts a ready check (group leader or assistant). You get an overview of buffs and consumables: flask, elixirs, food, weapon oil / stone (players with GuildSR), world buffs and missing class buffs. Players see in chat what they are missing."] =
    "Spustí ready check (leader skupiny alebo assistant). Dostaneš prehľad buffov a consumables: flask, elixíry, jedlo, olej / brúsny kameň na zbraň (hráči s GuildSR), world buffy a chýbajúce class buffy. Hráči uvidia v chate, čo im chýba.",
  ["Opens / closes the overview of buffs and consumables in your group (raid leader and assistants). It also opens by itself on a ready check - you can turn that off in Settings."] =
    "Otvorí / zavrie prehľad buffov a consumables v tvojej skupine (raid leader a assistanti). Otvorí sa aj sám pri ready checku - to sa dá vypnúť v Settings.",
  ["Roll for the item to sell it or vendor it. Lowest priority: you get it only if nobody rolled SR, main spec or off spec. Without the addon: /roll 98."] =
    "Roll na predmet, ktorý chceš predať alebo dať vendorovi. Najnižšia priorita: dostaneš ho, iba ak nikto nerolloval SR, main spec ani off spec. Bez addonu: /roll 98.",
  ["1. SR players: roll + bonus\n2. Main spec: /roll 100\n3. Off spec: /roll 99\n4. Gold (to sell): /roll 98"] =
    "1. SR hráči: roll + bonus\n2. Main spec: /roll 100\n3. Off spec: /roll 99\n4. Gold (na predaj): /roll 98",
  ["Only the highest group in which someone rolled can win."] =
    "Vyhrať môže iba najvyššia skupina, v ktorej niekto rolloval.",
  ["Pick any player in the group, ignoring the roll result."] =
    "Vyber hocijakého hráča v skupine bez ohľadu na výsledok rollu.",
  ["Click to show or hide the items you reserved for this raid."] =
    "Klikni a zobrazíš alebo skryješ predmety, ktoré máš rezervované v tomto raide.",
  ["PUG: every SR on the same item gives you one more /roll. Your highest roll counts."] =
    "PUG: každé SR na rovnaký predmet ti dá jeden /roll navyše. Platí tvoj najvyšší hod.",
  ["Reserve this item to start (or keep) building your bonus."] =
    "Rezervuj tento predmet a začneš (alebo budeš ďalej) zbierať bonus.",
  ["Pair Discord names from Raid-Helper with characters in the guild. GuildSR remembers it for every next import."] =
    "Spáruj Discord mená z Raid-Helpera s postavami v guilde. GuildSR si to zapamätá pre každý ďalší import.",
  ["Imports the signups of a Raid-Helper event (Discord bot). Finds the raid with the same instance and time, or plans it. Players keep their Raid-Helper order; Tentative, Bench, Late and Absence are converted. Data owner only."] =
    "Naimportuje prihlášky z Raid-Helper eventu (Discord bot). Nájde raid s rovnakou inštanciou a časom, alebo ho naplánuje. Hráči si nechajú poradie z Raid-Helpera; Tentative, Bench, Late a Absence sa prevedú. Iba data owner.",
  ["Invites everyone who signed up for this raid and is online in the guild. Players who are offline or already in your group are skipped (you see who in the log). A party becomes a raid by itself when the first player joins."] =
    "Pozve všetkých, ktorí sa prihlásili na tento raid a sú online v guilde. Hráčov offline alebo už v tvojej skupine preskočí (kto, uvidíš v logu). Partia sa sama zmení na raid, keď sa pridá prvý hráč.",
  ["Opens the signup list of this raid as text, ready to copy (Ctrl+C) and paste into Discord."] =
    "Otvorí zoznam prihlášok tohto raidu ako text, pripravený na skopírovanie (Ctrl+C) a vloženie do Discordu.",
  ["Creates a guild sign-up event for this raid in the in-game calendar. The whole guild sees it, and players without GuildSR can sign up there. Their replies come into this list with Sync calendar."] =
    "Vytvorí guild sign-up event pre tento raid v hernom kalendári. Vidí ho celá guilda a hráči bez GuildSR sa môžu prihlásiť tam. Ich odpovede sa do tohto zoznamu dostanú cez Sync calendar.",
  ["Reads the replies from the in-game calendar event of this raid and adds players who signed up there (Signed up / Confirmed = Sign up, Tentative, Standby = Bench OK, Declined = Can't come), and writes GuildSR signups into the event where the game allows it. Nothing is deleted.\n\nFor the next raid it also runs by itself for the data owner: after login, every 15 minutes, when the Signups tab is opened and with Sync SRs. Players who signed up in GuildSR are added to the event automatically (each one is invited only once per raid) and their status is kept in sync."] =
    "Načíta odpovede z eventu tohto raidu v hernom kalendári a pridá hráčov, ktorí sa prihlásili tam (Signed up / Confirmed = Sign up, Tentative, Standby = Bench OK, Declined = Can't come), a zapíše GuildSR prihlášky do eventu, kde to hra dovolí. Nič sa nemaže.\n\nPre najbližší raid beží u data ownera aj sama: po prihlásení, každých 15 minút, pri otvorení záložky Signups a so Sync SRs. Hráči prihlásení v GuildSR sa do eventu pridajú sami (každý je pozvaný iba raz na raid) a ich status sa udržiava zosynchronizovaný.",
  ["Sign up a player for them (for example someone who told you in Discord). Type the name, then pick the role or status."] =
    "Prihlás hráča za neho (napríklad niekoho, kto ti to povedal na Discorde). Napíš meno a potom vyber rolu alebo status.",
  ["The same as Apply signups in the Raid tab: players with NO status yet get Excused (Can't come) or Bench (Bench OK) in the raid attendance. Sign up and Tentative stay without status. Players who already have a status are not changed."] =
    "To isté ako Apply signups v záložke Raid: hráči, ktorí ešte NEMAJÚ status, dostanú v dochádzke Excused (Can't come) alebo Bench (Bench OK). Sign up a Tentative zostanú bez statusu. Hráčom, ktorí už status majú, sa nezmení.",
  ["Nobody in the group has a tracked cooldown."] =
    "Nikto v skupine nemá sledovaný cooldown.",
  ["Number = minutes left. Empty = missing. Weapon oil / stone only from players with GuildSR (? = no addon)."] =
    "Číslo = zostávajúce minúty. Prázdne = chýba. Olej / brúsny kameň na zbraň iba od hráčov s GuildSR (? = bez addonu).",
  ["Starts a ready check and shows the buffs and consumables of your group."] =
    "Spustí ready check a ukáže buffy a consumables tvojej skupiny.",
  ["10 second pull timer for the whole group (/countdown 10)."] =
    "10-sekundový pull timer pre celú skupinu (/countdown 10).",
  ["5 second pull timer for the whole group."] =
    "5-sekundový pull timer pre celú skupinu.",
  ["Asks everyone in the group to pick their role (tank / healer / damage)."] =
    "Požiada všetkých v skupine, aby si vybrali rolu (tank / healer / damage).",
  ["Shows the battle res (Rebirth), Ankh, Soulstone and Divine Intervention cooldowns of the group. Players need GuildSR to report theirs."] =
    "Ukáže cooldowny battle resu (Rebirth), Ankhu, Soulstonu a Divine Intervention v skupine. Hráči potrebujú GuildSR, aby poslali svoje.",
  ["Starts a break: you pick how many minutes and everyone with GuildSR sees a countdown bar. Click again to change or cancel it (0)."] =
    "Spustí prestávku: vyberieš počet minút a každý s GuildSR uvidí odpočítavaciu lištu. Ďalším klikom ju zmeníš alebo zrušíš (0).",
  ["Click to show / hide marks for your target."] =
    "Klikni a zobrazíš / skryješ značky na cieľ.",
  ["Click to show / hide marks you place on the ground."] =
    "Klikni a zobrazíš / skryješ značky, ktoré dávaš na zem.",
  ["Click, then click on the ground to place it."] =
    "Klikni a potom klikni na zem, kam ju chceš položiť.",
  ["Alt+click an item (bags, loot window, chat) to roll it.  Trade the winner and GuildSR fills the trade window."] =
    "Alt+klik na predmet (taška, loot okno, chat) ho dá do rollu.  Otvor trade s výhercom a GuildSR vyplní trade okno.",
  ["Default number of items each player can soft-reserve in a new raid (1 to 20). You can change it for one raid under Plan a raid (SR per player)."] =
    "Predvolený počet predmetov, ktoré si každý hráč môže soft-reserve v novom raide (1 až 20). Pre jeden raid to zmeníš v Plan a raid (SR per player).",
  ["Points a player gains on each reserved item for every raid they attend (Present) with the same SR. The points are added to their /roll for that item."] =
    "Body, ktoré hráč získa na každom rezervovanom predmete za každý raid, na ktorom bol (Present) s rovnakým SR. Body sa pripočítajú k jeho /roll na ten predmet.",
  ["Points for a player on the bench (online and on time) who has an SR. Players who signed up but have no status when the raid is closed also get Bench."] =
    "Body pre hráča na benchi (online a načas), ktorý má SR. Bench dostanú aj hráči, ktorí sa prihlásili, ale pri zatvorení raidu nemajú status.",
  ["Subtracted from the raid bonus when a player comes late (default +100 - 50 = +50)."] =
    "Odpočíta sa z raid bonusu, keď hráč príde neskoro (predvolene +100 - 50 = +50).",
  ["Subtracted from the points of each reserved item when a player had an SR, did not sign up and did not come. It also counts as an absence."] =
    "Odpočíta sa z bodov každého rezervovaného predmetu, keď mal hráč SR, neprihlásil sa a neprišiel. Počíta sa to aj ako absencia.",
  ["After this many absences in a row (No-show) all of the player's points in that instance are reset to 0. Excused does not count."] =
    "Po toľkých absenciách za sebou (No-show) sa všetky body hráča v tej inštancii vynulujú. Excused sa nepočíta.",
  ["How many seconds players have to /roll. The raid lead can change it for one raid in the Loot tab."] =
    "Koľko sekúnd majú hráči na /roll. Raid lead to pre jeden raid zmení v záložke Loot.",
  ["Lowest item quality shown in the loot panel and recorded as a drop: 2 = green, 3 = blue, 4 = epic, 5 = legendary."] =
    "Najnižšia kvalita predmetu v loot paneli a zapísaná ako drop: 2 = zelená, 3 = modrá, 4 = epic, 5 = legendary.",
  ["On = officers in the raid also see the buffs and consumables overview when a ready check starts. Off = only the one who started the ready check (the raid lead) sees it. Players always see in chat what they are missing."] =
    "On = officeri v raide pri ready checku tiež uvidia prehľad buffov a consumables. Off = uvidí ho iba ten, kto ready check spustil (raid lead). Hráči vždy uvidia v chate, čo im chýba.",
  ["On = a player who already won an item with a main spec roll in this raid rolls after everyone else on the next main spec rolls (still before off spec and gold). SR rolls are not affected and SR wins don't count.\n\nExample: Anna won boots with MS 95. On the next item Anna rolls MS 99 and Bob MS 40 - Bob wins, because Anna has +1. If only Anna rolls main spec, she still wins (before off spec).\n\nOff (default): the highest main spec roll always wins.\n\nFor one raid you can turn it on or off under Plan a raid (+1 MS button) or by clicking the raid under Planned raids."] =
    "On = hráč, ktorý už v tomto raide vyhral predmet main spec rollom, rolluje pri ďalších main spec rolloch až po všetkých ostatných (stále pred off spec a gold). SR rolly sa to netýka a SR výhry sa nepočítajú.\n\nPríklad: Anna vyhrala topánky s MS 95. Pri ďalšom predmete Anna hodí MS 99 a Bob MS 40 - vyhrá Bob, lebo Anna má +1. Ak main spec rolluje iba Anna, aj tak vyhrá (pred off spec).\n\nOff (predvolene): vždy vyhrá najvyšší main spec roll.\n\nPre jeden raid to zapneš alebo vypneš v Plan a raid (tlačidlo +1 MS) alebo kliknutím na raid v Planned raids.",
  ["On = SRs lock by themselves 2 minutes after the raid start time, so nobody changes them during the raid. The data owner's addon does it (also when they log in later, up to 12 hours after the start). A raid planned at the last minute stays open at least 30 minutes for SRs.\n\nA raid that was already locked once (by hand or automatically) is not locked again: Unlock SR in the Raid tab opens it and it stays open.\n\nOff: lock the SRs yourself with Lock SR."] =
    "On = SR sa zamknú samy 2 minúty po začiatku raidu, takže ich počas raidu nikto nemení. Robí to addon data ownera (aj keď sa prihlási neskôr, do 12 hodín od začiatku). Raid naplánovaný na poslednú chvíľu zostane otvorený pre SR aspoň 30 minút.\n\nRaid, ktorý sa už raz zamkol (ručne alebo automaticky), sa znova nezamyká: Unlock SR v záložke Raid ho otvorí a zostane otvorený.\n\nOff: SR zamkneš sám cez Lock SR.",
  ["Which guild ranks count as officers in GuildSR, by rank number in the guild (0 = GM, 1 = the rank below, ...). Every rank up to this number is an officer: 0 = only the GM, 1 = GM and rank 1, 2 = GM, rank 1 and rank 2. Officers can plan raids and use the officer tools (with a data owner set, only the data owner changes data). Only the GM can change this."] =
    "Ktoré guild ranky sa v GuildSR počítajú ako officeri, podľa čísla ranku v guilde (0 = GM, 1 = rank pod ním, ...). Každý rank až po toto číslo je officer: 0 = iba GM, 1 = GM a rank 1, 2 = GM, rank 1 a rank 2. Officeri môžu plánovať raidy a používať officer nástroje (s nastaveným data ownerom mení dáta iba data owner). Zmeniť to môže iba GM.",
  ["For groups from the world. SRs come by whisper (!sr [item]), from a softres.it import, or you add them. Nothing is sent to your guild and guild points do not change."] =
    "Pre skupiny zo sveta. SR prichádzajú šepotom (!sr [predmet]), z importu zo softres.it, alebo ich pridáš ty. Nič sa neposiela tvojej guilde a guild body sa nemenia.",
  ["Only the PUG leader can change the session. You can also whisper the leader: !sr [item]."] =
    "Session môže meniť iba PUG leader. Leaderovi môžeš aj pošepkať: !sr [predmet].",
  ["Players add their own SR by whisper or in My SR."] =
    "Hráči si pridávajú SR sami šepotom alebo v My SR.",
  ["On softres.it open your raid, click 'Gargul Export' (or CSV), copy everything and paste it here (Ctrl+V)."] =
    "Na softres.it otvor svoj raid, klikni na 'Gargul Export' (alebo CSV), skopíruj všetko a vlož to sem (Ctrl+V).",
  ["Soft reserve: roll + bonus. SR rolls win before everyone else."] =
    "Soft reserve: roll + bonus. SR rolly vyhrávajú pred všetkými ostatnými.",
  ["Off spec (/roll 99). Wins only if nobody rolled SR or main spec."] =
    "Off spec (/roll 99). Vyhrá, iba ak nikto nerolloval SR ani main spec.",
  ["Gold (/roll 98) - only wants to sell the item. Lowest priority."] =
    "Gold (/roll 98) - chce predmet iba predať. Najnižšia priorita.",
  ["Has an SR on this item but has not rolled yet."] =
    "Má SR na tento predmet, ale ešte nerolloval.",
  ["Language of the tooltips and the Help guide. Button names and words like SR, data owner or officer stay in English."] =
    "Jazyk tooltipov a návodu Help. Názvy tlačidiel a slová ako SR, data owner alebo officer zostávajú anglicky.",
  ["Who gives which buff: paladin Blessings and auras, shaman totems, curses, sunder and Fortitude / Mark of the Wild / Intellect by groups. Auto fills it in, Announce posts it to raid chat."] =
    "Kto dáva ktorý buff: paladin Blessingy a aury, shaman totemy, curse, sunder a Fortitude / Mark of the Wild / Intellect po skupinách. Auto to vyplní, Announce to pošle do raid chatu.",
  ["Fills in everything from the groups: one Blessing per paladin (Kings, Wisdom, Might, Salvation...), auras by group, Windfury / Grace of Air taken in turns, curses, sunder for the main tank and Fortitude / Mark of the Wild / Intellect split by groups. Change anything by hand afterwards."] =
    "Vyplní všetko podľa skupín: jeden Blessing na paladina (Kings, Wisdom, Might, Salvation...), aury podľa skupiny, Windfury / Grace of Air sa striedajú, curse, sunder pre main tanka a Fortitude / Mark of the Wild / Intellect rozdelené po skupinách. Potom môžeš hocičo zmeniť ručne.",
  ["Posts the assignments to raid chat (party chat in a party), so players without GuildSR see them too."] =
    "Pošle priradenia do raid chatu (v partii do party chatu), takže ich vidia aj hráči bez GuildSR.",
  ["Removes the assignments of the players listed here."] =
    "Zmaže priradenia hráčov v tomto zozname.",
  ["Totems reach the shaman's group. Windfury, Grace of Air and Strength of Earth reach the whole raid on WoW Forever, so one shaman per totem is enough."] =
    "Totemy pôsobia na skupinu shamana. Windfury, Grace of Air a Strength of Earth pôsobia vo WoW Forever na celý raid, takže na každý totem stačí jeden shaman.",
  ["Groups: which groups this player buffs (Fortitude, Mark of the Wild, Arcane Intellect...). For Innervate: who gets it (healers first)."] =
    "Groups: ktoré skupiny tento hráč buffuje (Fortitude, Mark of the Wild, Arcane Intellect...). Pri Innervate: kto ho dostane (najprv healeri).",
  ["Blessing: the Greater Blessing this paladin keeps on everyone. Aura: the aura in their own group. Judgement: the judgement this paladin keeps on the boss (Wisdom, Light, Crusader)."] =
    "Blessing: Greater Blessing, ktorý tento paladin udržiava na všetkých. Aura: aura v jeho skupine. Judgement: judgement, ktorý tento paladin udržiava na bossovi (Wisdom, Light, Crusader).",
  ["Who gives which buff in this raid: paladin Blessing, aura and judgement, shaman totems, curses, sunder and Fortitude / Mark of the Wild / Intellect by groups. The raid lead fills it in, everyone can look."] =
    "Kto dáva ktorý buff v tomto raide: paladin Blessing, aura a judgement, shaman totemy, curse, sunder a Fortitude / Mark of the Wild / Intellect po skupinách. Raid lead to vyplní, pozrieť sa môže každý.",
  ["Saves the assignments with this raid and sends them to the guild. Everyone sees them here (Buffs button in the Groups tab), and each paladin, shaman and buffer gets a message with their own buffs."] =
    "Uloží priradenia k tomuto raidu a pošle ich guilde. Každý ich vidí tu (tlačidlo Buffs v záložke Groups) a každý paladin, shaman a buffer dostane správu so svojimi buffmi.",
  ["Throws away your unsaved changes."] =
    "Zahodí tvoje neuložené zmeny.",
  ["Raid: the assignments are saved with the planned raid and everyone sees them (Save & share).\n\nCurrent group: for the raid or party you are in right now, with no planned raid. The assignments stay only on this computer - use Announce so the group knows."] =
    "Raid: priradenia sa uložia k naplánovanému raidu a vidí ich každý (Save & share).\n\nCurrent group: pre raid alebo partiu, v ktorej si práve teraz, bez naplánovaného raidu. Priradenia ostanú len na tomto počítači - skupine ich pošli cez Announce.",
  ["Change the time, prize or event points, cancel or delete the event."] =
    "Zmeň čas, výhru alebo event body, zruš alebo zmaž event.",
  ["Closes the question, posts the right answer and the fastest player to guild chat, and counts the points."] =
    "Uzavrie otázku, pošle správnu odpoveď a najrýchlejšieho hráča do guild chatu a zráta body.",
  ["Draws the bracket from everyone who signed up (random order, byes if needed). The host's addon then reads each duel result by itself when the host is nearby; or set it with a click."] =
    "Zostaví pavúk zo všetkých prihlásených (náhodné poradie, voľné postupy podľa potreby). Addon hosta potom sám číta výsledok každého duelu, keď je host nablízku; alebo ho nastav kliknutím.",
  ["Event points of everyone in this season, and the prize gold hosts still owe. Event points never change SR points."] =
    "Event body všetkých v tejto sezóne a výherné zlato, ktoré hostia ešte dlžia. Event body nikdy nemenia SR body.",
  ["Give a player tickets by hand, with a reason (e.g. a gift to the guild bank). Everyone sees the reason."] =
    "Daj hráčovi tikety ručne, s dôvodom (napr. dar do guild banky). Dôvod vidia všetci.",
  ["Name and dates of the season (officers). The ladder counts finished events between these dates."] =
    "Názov a dátumy sezóny (officeri). Rebríček počíta skončené eventy medzi týmito dátumami.",
  ["Plan a guild event from a template. Officers and Event hosts (a list of names kept by officers) can do this."] =
    "Naplánuj guild event zo šablóny. Môžu to officeri a Event hosts (zoznam mien, ktorý spravujú officeri).",
  ["Players trade the gold to the host. The host's addon counts every trade by itself - nobody types anything."] =
    "Hráči pošlú zlato hostovi tradom. Addon hosta zaráta každý trade sám - nikto nič nepíše.",
  ["Players who may create and run events without being officers. They can't touch SR points, raids or loot."] =
    "Hráči, ktorí môžu vytvárať a viesť eventy bez toho, aby boli officeri. Nemôžu meniť SR body, raidy ani loot.",
  ["Posts the event to guild chat (one line): what, when, host and prize."] =
    "Pošle event do guild chatu (jeden riadok): čo, kedy, host a výhra.",
  ["Posts the next question to guild chat and opens the answers for the set time."] =
    "Pošle ďalšiu otázku do guild chatu a otvorí odpovede na nastavený čas.",
  ["Posts the top 10 of the season to guild chat (two lines)."] =
    "Pošle top 10 sezóny do guild chatu (dva riadky).",
  ["Season points for everyone who joined, extra for the winner and 2nd place. They never change SR points."] =
    "Sezónne body pre každého, kto sa zúčastnil, navyše pre víťaza a 2. miesto. Nikdy nemenia SR body.",
  ["Shuffles everyone who signed up (and paid the buy-in) into tables of 4-5 and posts them to the raid. Then the first player at each table types /roll 1000."] =
    "Náhodne rozdelí všetkých prihlásených (ktorí zaplatili vklad) do stolov po 4-5 a pošle ich do raidu. Potom prvý hráč pri každom stole napíše /roll 1000.",
  ["The player on turn didn't roll in time - put them out."] =
    "Hráč na ťahu nehodil včas - vyraď ho.",
  ["Trades are counted by themselves. Use this only for gold paid another way (mail, or before you had GuildSR)."] =
    "Trady sa zarátajú samy. Toto použi len pre zlato zaplatené inak (poštou, alebo predtým, ako si mal GuildSR).",
  ["Writes down the level of everyone who signed up (from the guild roster) and starts the race."] =
    "Zapíše level každého prihláseného (z guild rosteru) a spustí preteky.",
  ["Your addon types /roll 1-N for you. The server's roll picks the ticket, everyone sees it in chat, and the winner is posted to guild chat."] =
    "Tvoj addon za teba napíše /roll 1-N. Hod servera vyberie tiket, všetci ho vidia v chate a víťaz sa pošle do guild chatu.",
}
