-- GuildSR Czech tooltips. Keys are the English texts.
local _, ns = ...
ns.LOCALE = ns.LOCALE or {}
ns.LOCALE.cs = {
  ["Hides the raid cooldowns window. Turn it on again in Settings or with the button on the raid control panel."] =
    "Skryje okno raid cooldownů. Znovu ho zapneš v Settings nebo tlačítkem na raid control panelu.",
  ["Choose which cooldowns this window shows. Turned-off ones (and the whole window turned off in Settings) ignore the messages from the others."] =
    "Vyber, které cooldowny okno ukazuje. Vypnuté (i celé okno vypnuté v Settings) ignorují zprávy od ostatních.",
  ["No GuildSR on this player (or no report yet), so the cooldown can't be seen. The game doesn't let addons read the combat log."] =
    "Tento hráč nemá GuildSR (nebo ještě neposlal stav), takže cooldown není vidět. Hra addonům nedovolí číst combat log.",
  ["The spell is not learned yet."] =
    "Kouzlo se ještě nenaučil.",
  ["Melee with the tanks and a paladin (Devotion / Retribution Aura), casters and hunters with a shaman (Mana Spring) and the shadow priest (Dark Inspiration), healers together with a shaman and a paladin (Mana Spring, Mana Tide, Concentration Aura). Battle Shout, Trueshot, Leader of the Pack / Moonkin, Strength of Earth, Grace of Air and Windfury reach the whole raid, so they don't decide the groups."] =
    "Melee s tanky a paladinem (Devotion / Retribution Aura), casteři a hunteři se shamanem (Mana Spring) a shadow priestem (Dark Inspiration), healeři spolu se shamanem a paladinem (Mana Spring, Mana Tide, Concentration Aura). Battle Shout, Trueshot, Leader of the Pack / Moonkin, Strength of Earth, Grace of Air a Windfury platí pro celý raid, takže o skupinách nerozhodují.",
  ["One healer in each group (Tranquility and healing totems reach only the group), tanks spread over the first groups, then melee and ranged evenly. Good default for most raids."] =
    "Jeden healer v každé skupině (Tranquility a léčivé totemy působí jen na skupinu), tanky rozdělené do prvních skupin, potom rovnoměrně melee a ranged. Dobrá volba pro většinu raidů.",
  ["Group 1: tanks with a paladin healer (Devotion Aura). Then melee groups with a paladin (Retribution Aura) and caster / hunter groups with a shaman healer (Mana Spring). Every group gets one healer - like the example layouts in the WoW Forever guides."] =
    "Skupina 1: tanky s paladin healerem (Devotion Aura). Potom melee skupiny s paladinem (Retribution Aura) a caster / hunter skupiny se shaman healerem (Mana Spring). Každá skupina dostane jednoho healera - jako vzorové sestavy v návodech pro WoW Forever.",
  ["Group 1 gets the tanks and up to two healers (a paladin and a priest or druid if possible) so party heals land on the tanks. The other healers and the damage dealers are spread evenly. Good for bosses with heavy tank damage."] =
    "Skupina 1 dostane tanky a až dva healery (podle možnosti paladina a priesta nebo druida), aby skupinové heal-y padaly na tanky. Ostatní healeři a damage dealeři se rozdělí rovnoměrně. Vhodné na bosse, kteří silně bijí tanky.",
  ["Healer and elemental shaman totems for this group only (Mana Tide: restoration). Also Tremor, Grounding, Stoneskin / Windwall, Poison / Disease Cleansing."] =
    "Totemy healer a elemental shamana jen pro tuto skupinu (Mana Tide: restoration). Také Tremor, Grounding, Stoneskin / Windwall, Poison / Disease Cleansing.",
  ["Devotion (tanks, melee), Retribution (melee) or Concentration (casters, healers) - one aura per paladin, this group only."] =
    "Devotion (tanky, melee), Retribution (melee) nebo Concentration (casteři, healeři) - jedna aura na paladina, jen pro tuto skupinu.",
  ["Shadow priest: more Spirit (mana) and healing for this group."] =
    "Shadow priest: víc Spirit (mana) a léčení pro tuto skupinu.",
  ["Warlock imp: Stamina for this group."] =
    "Warlockův imp: Stamina pro tuto skupinu.",
  ["Tranquility (druid) heals only this group. Prayer of Healing heals the group of the priest's target, so priests can heal any group."] =
    "Tranquility (druid) léčí jen tuto skupinu. Prayer of Healing léčí skupinu priestova cíle, takže priesti můžou léčit jakoukoli skupinu.",
  ["Enhancement shaman totems for the whole raid. Windfury and Grace of Air are both Air totems: one shaman puts down only one of them."] =
    "Totemy enhancement shamana pro celý raid. Windfury a Grace of Air jsou oba Air totemy: jeden shaman položí jen jeden z nich.",
  ["Attack power (Marksmanship)."] =
    "Attack power (Marksmanship).",
  ["Priest buffs for the whole raid."] =
    "Priest buffy pro celý raid.",
  ["Druid buff for the whole raid."] =
    "Druid buff pro celý raid.",
  ["One Blessing per paladin on each player - more paladins, more Blessings."] =
    "Jeden Blessing od každého paladina na každého hráče - víc paladinů, víc Blessingů.",
  ["Mage buff for the whole raid."] =
    "Mage buff pro celý raid.",
  ["Major armor reduction on the boss (warrior Sunder Armor or rogue Expose Armor - they don't stack)."] =
    "Velké snížení brnění bosse (warrior Sunder Armor nebo rogue Expose Armor - nesčítají se).",
  ["Armor reduction on the boss (druid)."] =
    "Snížení brnění bosse (druid).",
  ["One warlock keeps up one curse - more warlocks, more curses."] =
    "Jeden warlock udrží jednu curse - víc warlocků, víc cursů.",
  ["Less boss damage: attack power and attack speed reduction (warrior; also bear druid and retribution paladin)."] =
    "Méně damage od bosse: snížení attack poweru a rychlosti útoku (warrior; také bear druid a retribution paladin).",
  ["Judgement of Wisdom, Light or the Crusader (paladin)."] =
    "Judgement of Wisdom, Light nebo the Crusader (paladin).",
  ["Mortal Strike (arms warrior) or Wound Poison (rogue)."] =
    "Mortal Strike (arms warrior) nebo Wound Poison (rogue).",
  ["Drag: move around the minimap"] =
    "Tažením: posuneš kolem minimapy",
  ["Click: open / hide.  Right-click: turn off.  To move it open the game's Edit Mode: drag it to any edge (at the top or bottom the icons are side by side). Each Edit Mode layout keeps its own position."] =
    "Klik: otevřít / skrýt.  Pravý klik: vypnout.  Přesouvá se v Edit Mode hry: přetáhni ho k jakémukoli okraji (nahoře nebo dole jsou ikonky vedle sebe). Každý layout v Edit Mode si pamatuje vlastní polohu.",
  ["Move it in the game's Edit Mode. The leader can change or cancel it with the Break button."] =
    "Přesouvá se v Edit Mode hry. Leader ho změní nebo zruší tlačítkem Break.",
  ["Drag to a group, or click and then click a group. Right-click: back to the list."] =
    "Přetáhni do skupiny, nebo klikni a pak klikni na skupinu. Pravý klik: zpět do seznamu.",
  ["Splits everyone automatically by the buffs that reach only the party: tanks and melee with a paladin (Devotion / Retribution), casters with a shaman (Mana Spring) and the shadow priest, healers together with a shaman and a paladin. Bench and Tentative go last."] =
    "Rozdělí všechny automaticky podle buffů, které působí jen na skupinu: tanky a melee s paladinem (Devotion / Retribution), castery se shamanem (Mana Spring) a shadow priestem, healery spolu se shamanem a paladinem. Bench a Tentative jdou poslední.",
  ["Ready-made ways to build the groups, with a short explanation of each."] =
    "Hotové způsoby, jak sestavit skupiny, s krátkým vysvětlením každého.",
  ["Takes the groups everyone is in right now in the game raid."] =
    "Vezme skupiny, ve kterých jsou všichni právě teď v herním raidu.",
  ["Saves the plan for this raid and sends it to the guild. Every player sees their group in this tab and gets a message."] =
    "Uloží plán pro tento raid a pošle ho guildě. Každý hráč uvidí svou skupinu v této záložce a dostane zprávu.",
  ["Drag into a group to plan a slot for this spec before everyone signs up (click: add it to the list). Right-click a slot in the list to remove it, right-click here to remove all slots."] =
    "Přetáhni do skupiny a naplánuješ místo pro tento spec ještě předtím, než se všichni přihlásí (klik: přidat do seznamu). Pravý klik na místo v seznamu ho odstraní, pravý klik sem odstraní všechna.",
  ["On (lit): everyone who joins the raid - for example after Invite signups - goes straight into their planned group - the plan you see here (saved or not), otherwise the saved plan of the nearest open raid. Players already in the raid are not moved; if the group is full or the player isn't in the plan, chat says so. During combat it waits until the fight ends.\n\nOff: players join the group the game puts them in; use Apply to raid to move everyone."] =
    "Zapnuto (svítí): každý, kdo se přidá do raidu - například po Invite signups - jde rovnou do své naplánované skupiny - podle plánu, který vidíš tady (uloženého i neuloženého), jinak podle uloženého plánu nejbližšího otevřeného raidu. Hráče, kteří už v raidu jsou, nepřesouvá; když je skupina plná nebo hráč není v plánu, napíše to do chatu. Během boje počká, až boj skončí.\n\nVypnuto: hráči se přidají do skupiny, kam je dá hra; na přesun všech použij Apply to raid.",
  ["Moves the players in your game raid into their planned groups (raid leader or assistant, not in combat). Players who are not in the raid are skipped."] =
    "Přesune hráče ve tvém herním raidu do naplánovaných skupin (raid leader nebo assistant, ne v boji). Hráče, kteří v raidu nejsou, přeskočí.",
  ["How many seconds players have to /roll after the raid lead starts a roll. Everyone with GuildSR gets the roll window with a countdown."] =
    "Kolik sekund mají hráči na /roll, když raid lead spustí roll. Každý s GuildSR dostane roll okno s odpočítáváním.",
  ["The player who collects all loot (epic+ by default). Raiders with GuildSR auto-pass on group loot rolls in this raid, the collector rolls need/greed."] =
    "Hráč, který sbírá veškerý loot (výchozí epic a lepší). Raideři s GuildSR v tomto raidu automaticky passují group loot rolly, collector rolluje need/greed.",
  ["Awarded items are handed over by trade - GuildSR puts them into the trade window."] =
    "Přidělené předměty se předávají tradem - GuildSR je sám vloží do trade okna.",
  ["Try the roll window without anything real happening: nothing is posted to raid chat, nothing is awarded and no points change."] =
    "Vyzkoušej roll okno bez skutečných následků: nic se nepošle do raid chatu, nic se nepřidělí a body se nezmění.",
  ["Group members with GuildSR see it too, marked TEST. Use 'Add fake rolls' to test alone and 'Player view' to see what raiders see."] =
    "Členové skupiny s GuildSR ho vidí také, označené TEST. 'Add fake rolls' na testování o samotě a 'Player view' pro zobrazení, co vidí raideři.",
  ["Opens a short guide for raiders, officers, rolls, PUG and the raid tools."] =
    "Otevře krátký návod pro raidery, officery, rolly, PUG a raid nástroje.",
  ["Click, then press the key (with Shift / Ctrl / Alt if you like). Also in Esc -> Key Bindings -> AddOns -> GuildSR."] =
    "Klikni a pak stiskni klávesu (podle chuti se Shift / Ctrl / Alt). Najdeš ji také v Esc -> Key Bindings -> AddOns -> GuildSR.",
  ["A player who already won an item with a main spec roll in this raid rolls after everyone else on the next main spec rolls (still before off spec and gold).\n\nGuild rule = the rule from Point rules. On / Off = only for this raid. You can change it later by clicking the raid under Planned raids."] =
    "Hráč, který už v tomto raidu vyhrál předmět main spec rollem, rolluje u dalších main spec rollů až po všech ostatních (stále před off spec a gold).\n\nGuild rule = pravidlo z Point rules. On / Off = jen pro tento raid. Později to změníš kliknutím na raid v Planned raids.",
  ["Plans the raid from a Raid-Helper event (Discord bot): instance, date and time, and everyone who signed up with role, class and spec. Data owner only."] =
    "Naplánuje raid z Raid-Helper eventu (Discord bot): instance, datum a čas a všichni přihlášení s rolí, classou a specem. Jen data owner.",
  ["The instance of the raid you plan. It also picks the loot table for Add / Remove item."] =
    "Instance raidu, který plánuješ. Podle ní se vybírá i loot table pro Add / Remove item.",
  ["Day of the raid as dd.mm., e.g. 24.12. Empty = today. A raid can't be planned in the past."] =
    "Den raidu jako dd.mm., např. 24.12. Prázdné = dnes. Raid nejde naplánovat do minulosti.",
  ["Start time as hh:mm in YOUR computer's time, e.g. 20:00. Empty = the current time. A raid can't be planned in the past.\n\nEveryone sees the raid in their own time: planned for 20:00 in the UK, players in Slovakia see 21:00. The server time is shown below for comparison."] =
    "Čas začátku jako hh:mm v čase TVÉHO počítače, např. 20:00. Prázdné = aktuální čas. Raid nejde naplánovat do minulosti.\n\nKaždý vidí raid ve svém čase: naplánovaný na 20:00 v UK, hráči v Česku vidí 21:00. Níže je pro srovnání čas serveru.",
  ["How many items each player can soft-reserve in this raid, 1 to 20. Empty = the value of 'SR per raid' in the point rules (default 2)."] =
    "Kolik předmětů si každý hráč může soft-reserve v tomto raidu, 1 až 20. Prázdné = hodnota 'SR per raid' z point rules (výchozí 2).",
  ["Puts this day into Date (and 20:00 into Time if it is empty)."] =
    "Vloží tento den do Date (a 20:00 do Time, pokud je prázdný).",
  ["Creates the raid for the whole guild. Players can then sign up (Signups tab) and set their SRs (My SR tab)."] =
    "Vytvoří raid pro celou guildu. Hráči se pak můžou přihlásit (záložka Signups) a nastavit SR (záložka My SR).",
  ["Saves the point rules for the whole guild. They apply to raids closed from now on."] =
    "Uloží point rules pro celou guildu. Platí pro raidy uzavřené od teď.",
  ["An ItemID, a part of the item name, or shift-click an item to paste its link."] =
    "ItemID, část názvu předmětu, nebo Shift-klik na předmět vloží jeho link.",
  ["Which boss drops the item - only used to group the items in the lists."] =
    "Který boss předmět dropuje - jen pro seskupení předmětů v seznamech.",
  ["Adds the item to the loot table of the instance picked under Plan a raid, for the whole guild. Items from boss loot windows are added automatically."] =
    "Přidá předmět do loot table instance vybrané v Plan a raid, pro celou guildu. Předměty z loot oken bossů se přidávají samy.",
  ["Removes the item from that loot table for the whole guild (e.g. Forever changed the loot). Points stay. If it drops again, it is added back automatically."] =
    "Odstraní předmět z loot table pro celou guildu (např. Forever změnil loot). Body zůstanou. Když znovu padne, přidá se sám.",
  ["REQUEST DATA (officers): asks the data owner for fresh data. The data owner collects SRs and signups from everyone online (like Sync SRs), waits a moment and sends you the result. Only when both of you are online, at most every 3 minutes for the whole guild, and not during combat or a roll.\n\nSEND DATA (data owner): Sends YOUR data to everyone online and REPLACES theirs completely: raids (also closed), SRs, signups, attendance, awards, everyone's points, loot table changes and point rules (officer rank only from the GM). Your data also counts as the newest, so an officer with older data cannot overwrite it later.\n\nNot changed: personal settings, PUG sessions and PUG history, backups, the log (only added to). Unconfirmed SRs of players are re-sent, so they are not lost.\n\nNot needed normally - sync runs by itself. Use it after restoring a backup (/gsr restore) or to fix wrong data for everyone at once. Only the data owner can do it (the GM when no data owner is set)."] =
    "REQUEST DATA (officeři): požádá data ownera o čerstvá data. Data owner posbírá SR a přihlášky od všech online (jako Sync SRs), chvíli počká a pošle ti výsledek. Jen když jste online oba, nejvýš jednou za 3 minuty pro celou guildu a ne během boje nebo rollu.\n\nSEND DATA (data owner): Pošle TVOJE data všem online a jejich data ÚPLNĚ NAHRADÍ: raidy (i uzavřené), SR, přihlášky, docházku, výhry, body všech, změny loot table a point rules (officer rank jen od GM). Tvoje data se zároveň berou jako nejnovější, takže officer se staršími daty je později nepřepíše.\n\nNezmění se: osobní nastavení, PUG sessions a PUG historie, zálohy, log (jen se doplní). Nepotvrzené SR hráčů se pošlou znovu, takže se neztratí.\n\nBěžně netřeba - synchronizace běží sama. Použij to po obnově zálohy (/gsr restore) nebo pro opravu špatných dat u všech najednou. Může to jen data owner (GM, pokud data owner není nastaven).",
  ["Set by the GM. The data owner is the one officer who owns the guild's data: plans raids, closes them (points) and sends the data to everyone. Players send their SRs and signups to the data owner (Sync SRs in the Raid tab before the raid). Each raid can still be run by another officer (Raid lead in the Raid tab), but the data owner closes it. Without a data owner, all officers can change data.\n\nTo change the data owner, the current and the new one must both be online: the data is handed over first, and only when the new one has all of it does the role change."] =
    "Nastavuje GM. Data owner je jeden officer, který spravuje data guildy: plánuje raidy, uzavírá je (body) a posílá data všem. Hráči posílají SR a přihlášky data ownerovi (Sync SRs v záložce Raid před raidem). Každý raid může vést i jiný officer (Raid lead v záložce Raid), ale uzavírá ho data owner. Bez data ownera můžou data měnit všichni officeři.\n\nPro změnu data ownera musí být online současný i nový: nejdřív se předají data a role se změní, až když je nový má všechna.",
  ["Shows in the Log which GuildSR version the online guild members use."] =
    "Ukáže v Logu, jakou verzi GuildSR používají členové guildy online.",
  ["All data as JSON text to copy (for a spreadsheet or a future Discord bot)."] =
    "Všechna data jako JSON text ke zkopírování (do tabulky nebo pro budoucího Discord bota).",
  ["Only the data owner makes and restores backups: one every day by itself, before a guild reset, before a restore, or by hand (the last 5 are kept, plus the one before the last reset). Restore one, then use Send data to share it.\n\nOfficers and the GM can request a copy of the data owner's data when both are online. The copy is the data at that moment; it can be restored only by whoever is the data owner."] =
    "Zálohy dělá a obnovuje jen data owner: jednu každý den sám, před resetem guildy, před obnovou nebo ručně (drží se posledních 5 plus ta před posledním resetem). Obnov jednu a pak ji sdílej přes Send data.\n\nOfficeři a GM můžou požádat o kopii dat data ownera, když jsou online oba. Kopie jsou data v tu chvíli; obnovit ji může jen ten, kdo je data owner.",
  ["Deletes the data of the whole guild: all raids, SRs, signups, attendance, loot history, everyone's points and the log. Settings (rules, loot tables, officer rank) and the data owner stay.\n\nOnly the data owner can do it, with the reset password the GM sets here, by typing DELETE and confirming. The data owner's addon saves a backup first, which the data owner can restore in Backups and send with Send data. Players who are offline now are reset when they log in."] =
    "Smaže data celé guildy: všechny raidy, SR, přihlášky, docházku, historii lootu, body všech a log. Nastavení (pravidla, loot tables, officer rank) a data owner zůstanou.\n\nMůže to jen data owner, s reset heslem, které tady nastaví GM, napsáním DELETE a potvrzením. Addon data ownera nejdřív uloží zálohu, kterou může obnovit v Backups a poslat přes Send data. Hráči, kteří jsou teď offline, se resetují při přihlášení.",
  ["Deletes this raid for the whole guild, with its SRs and signups."] =
    "Smaže tento raid pro celou guildu i s jeho SR a přihláškami.",
  ["Change SR per player or the +1 main spec rule for this raid, or open it in My SR."] =
    "Změň SR na hráče nebo +1 main spec pravidlo pro tento raid, nebo ho otevři v My SR.",
  ["With 3 SR a player can put all 3 on one item. Every SR on the item = one more /roll, the highest roll counts."] =
    "Se 3 SR může hráč dát všechny 3 na jeden předmět. Každé SR na předmětu = jeden /roll navíc, platí nejvyšší hod.",
  ["Paste the softres.it export: the session starts by itself with the raid, SR count and all reserves from softres.it."] =
    "Vlož export ze softres.it: session se spustí sama s raidem, počtem SR a všemi rezervacemi ze softres.it.",
  ["Only COLLECTS, nothing is overwritten: asks all online players to send their SRs and signups again (also the ones they set while you were offline) gets the data of raids run by a substitute, and reads the in-game calendar replies for the next raid.\n\nUse it a few minutes before the raid, then Lock SR."] =
    "Jen SBÍRÁ, nic se nepřepíše: požádá všechny hráče online, aby znovu poslali svoje SR a přihlášky (i ty, které nastavili, když jsi byl offline), získá data raidů, které vedl zástupce, a načte odpovědi z herního kalendáře pro nejbližší raid.\n\nPoužij to pár minut před raidem a pak Lock SR.",
  ["Everyone who is in your party / raid group right now (and online) gets Present. Players who already have a status keep it."] =
    "Každý, kdo je právě teď ve tvé partě / raidu (a online), dostane Present. Hráči, kteří už mají status, si ho nechají.",
  ["Locked SRs can't be changed by players (officers can still edit them).\n\nAuto lock: with the rule \"Auto lock SR\" on (Officer tab), the data owner's addon locks the SRs by itself 2 minutes after the raid start time (at least 30 minutes after the raid was planned). A raid that was locked once is not locked again - if you unlock it here, it stays open."] =
    "Zamčené SR hráči nemůžou měnit (officeři je upravit můžou).\n\nAuto lock: se zapnutým pravidlem \"Auto lock SR\" (záložka Officer) addon data ownera zamkne SR sám 2 minuty po začátku raidu (nejdřív 30 minut po naplánování raidu). Raid, který se jednou zamkl, se znovu nezamyká - když ho tady odemkneš, zůstane otevřený.",
  ["Writes the answers from the Signups tab into the attendance, only for players who have NO status yet:\n- Can't come -> Excused (no penalty, no absence)\n- Bench OK -> Bench (+bench bonus if they have an SR)\nSign up and Tentative stay without status. Players who already have a status are not changed.\n\nUse it after Group = Present, so the players who are not in the group are sorted out. Then check the rest and mark real no-shows as No-show. (At Close raid, signed-up players without a status get Bench anyway.)"] =
    "Zapíše odpovědi ze záložky Signups do docházky, jen hráčům, kteří ještě NEMAJÍ status:\n- Can't come -> Excused (bez trestu, nepočítá se jako absence)\n- Bench OK -> Bench (+bench bonus, pokud mají SR)\nSign up a Tentative zůstanou bez statusu. Hráčům, kteří už status mají, se nezmění.\n\nPoužij to po Group = Present, aby se oddělili hráči, kteří ve skupině nejsou. Pak zkontroluj zbytek a skutečné neúčasti označ jako No-show. (Při Close raid dostanou přihlášení hráči bez statusu stejně Bench.)",
  ["The officer who runs this raid in the addon: attendance, lock, rolls and awarding loot. Normally the data owner (Officer tab); if they cannot come, another officer takes over. The data owner closes the raid. This is not the person who picks up the loot - that is the Collector (Loot tab)."] =
    "Officer, který vede tento raid v addonu: docházka, zámek, rolly a přidělování lootu. Normálně data owner (záložka Officer); pokud nemůže přijít, převezme to jiný officer. Raid uzavírá data owner. Není to ten, kdo sbírá loot - to je Collector (záložka Loot).",
  ["Moves the raid to another day or time (for example not enough players today). Signups and SRs stay; locked SRs open again (if the raid hasn't started yet) and lock at the new time. You can announce the new date in guild chat."] =
    "Přesune raid na jiný den nebo čas (například dnes není dost hráčů). Přihlášky a SR zůstanou; zamčené SR se znovu otevřou (pokud raid ještě nezačal) a zamknou se v novém čase. Nové datum můžeš oznámit v guild chatu.",
  ["Starts a ready check (group leader or assistant). You get an overview of buffs and consumables: flask, elixirs, food, weapon oil / stone (players with GuildSR), world buffs and missing class buffs. Players see in chat what they are missing."] =
    "Spustí ready check (leader skupiny nebo assistant). Dostaneš přehled buffů a consumables: flask, elixíry, jídlo, olej / brousek na zbraň (hráči s GuildSR), world buffy a chybějící class buffy. Hráči uvidí v chatu, co jim chybí.",
  ["Opens / closes the overview of buffs and consumables in your group (raid leader and assistants). It also opens by itself on a ready check - you can turn that off in Settings."] =
    "Otevře / zavře přehled buffů a consumables ve tvé skupině (raid leader a assistanti). Otevře se i sám při ready checku - to jde vypnout v Settings.",
  ["Roll for the item to sell it or vendor it. Lowest priority: you get it only if nobody rolled SR, main spec or off spec. Without the addon: /roll 98."] =
    "Roll na předmět, který chceš prodat nebo dát vendorovi. Nejnižší priorita: dostaneš ho, jen když nikdo nerolloval SR, main spec ani off spec. Bez addonu: /roll 98.",
  ["1. SR players: roll + bonus\n2. Main spec: /roll 100\n3. Off spec: /roll 99\n4. Gold (to sell): /roll 98"] =
    "1. SR hráči: roll + bonus\n2. Main spec: /roll 100\n3. Off spec: /roll 99\n4. Gold (na prodej): /roll 98",
  ["Only the highest group in which someone rolled can win."] =
    "Vyhrát může jen nejvyšší skupina, ve které někdo rolloval.",
  ["Pick any player in the group, ignoring the roll result."] =
    "Vyber jakéhokoli hráče ve skupině bez ohledu na výsledek rollu.",
  ["Click to show or hide the items you reserved for this raid."] =
    "Klikni a zobrazíš nebo skryješ předměty, které máš rezervované v tomto raidu.",
  ["PUG: every SR on the same item gives you one more /roll. Your highest roll counts."] =
    "PUG: každé SR na stejný předmět ti dá jeden /roll navíc. Platí tvůj nejvyšší hod.",
  ["Reserve this item to start (or keep) building your bonus."] =
    "Rezervuj tento předmět a začneš (nebo budeš dál) sbírat bonus.",
  ["Pair Discord names from Raid-Helper with characters in the guild. GuildSR remembers it for every next import."] =
    "Spáruj Discord jména z Raid-Helperu s postavami v guildě. GuildSR si to zapamatuje pro každý další import.",
  ["Imports the signups of a Raid-Helper event (Discord bot). Finds the raid with the same instance and time, or plans it. Players keep their Raid-Helper order; Tentative, Bench, Late and Absence are converted. Data owner only."] =
    "Naimportuje přihlášky z Raid-Helper eventu (Discord bot). Najde raid se stejnou instancí a časem, nebo ho naplánuje. Hráči si nechají pořadí z Raid-Helperu; Tentative, Bench, Late a Absence se převedou. Jen data owner.",
  ["Invites everyone who signed up for this raid and is online in the guild. Players who are offline or already in your group are skipped (you see who in the log). A party becomes a raid by itself when the first player joins."] =
    "Pozve všechny, kteří se přihlásili na tento raid a jsou online v guildě. Hráče offline nebo už ve tvé skupině přeskočí (kdo, uvidíš v logu). Parta se sama změní na raid, když se přidá první hráč.",
  ["Opens the signup list of this raid as text, ready to copy (Ctrl+C) and paste into Discord."] =
    "Otevře seznam přihlášek tohoto raidu jako text, připravený ke zkopírování (Ctrl+C) a vložení do Discordu.",
  ["Creates a guild sign-up event for this raid in the in-game calendar. The whole guild sees it, and players without GuildSR can sign up there. Their replies come into this list with Sync calendar."] =
    "Vytvoří guild sign-up event pro tento raid v herním kalendáři. Vidí ho celá guilda a hráči bez GuildSR se můžou přihlásit tam. Jejich odpovědi se do tohoto seznamu dostanou přes Sync calendar.",
  ["Reads the replies from the in-game calendar event of this raid and adds players who signed up there (Signed up / Confirmed = Sign up, Tentative, Standby = Bench OK, Declined = Can't come), and writes GuildSR signups into the event where the game allows it. Nothing is deleted.\n\nFor the next raid it also runs by itself for the data owner: after login, every 15 minutes, when the Signups tab is opened and with Sync SRs. Players who signed up in GuildSR are added to the event automatically (each one is invited only once per raid) and their status is kept in sync."] =
    "Načte odpovědi z eventu tohoto raidu v herním kalendáři a přidá hráče, kteří se přihlásili tam (Signed up / Confirmed = Sign up, Tentative, Standby = Bench OK, Declined = Can't come), a zapíše GuildSR přihlášky do eventu, kde to hra dovolí. Nic se nemaže.\n\nPro nejbližší raid běží u data ownera i sama: po přihlášení, každých 15 minut, při otevření záložky Signups a se Sync SRs. Hráči přihlášení v GuildSR se do eventu přidají sami (každý je pozván jen jednou na raid) a jejich status se udržuje synchronizovaný.",
  ["Sign up a player for them (for example someone who told you in Discord). Type the name, then pick the role or status."] =
    "Přihlas hráče za něj (například někoho, kdo ti to řekl na Discordu). Napiš jméno a pak vyber roli nebo status.",
  ["The same as Apply signups in the Raid tab: players with NO status yet get Excused (Can't come) or Bench (Bench OK) in the raid attendance. Sign up and Tentative stay without status. Players who already have a status are not changed."] =
    "Totéž jako Apply signups v záložce Raid: hráči, kteří ještě NEMAJÍ status, dostanou v docházce Excused (Can't come) nebo Bench (Bench OK). Sign up a Tentative zůstanou bez statusu. Hráčům, kteří už status mají, se nezmění.",
  ["Nobody in the group has a tracked cooldown."] =
    "Nikdo ve skupině nemá sledovaný cooldown.",
  ["Number = minutes left. Empty = missing. Weapon oil / stone only from players with GuildSR (? = no addon)."] =
    "Číslo = zbývající minuty. Prázdné = chybí. Olej / brousek na zbraň jen od hráčů s GuildSR (? = bez addonu).",
  ["Starts a ready check and shows the buffs and consumables of your group."] =
    "Spustí ready check a ukáže buffy a consumables tvé skupiny.",
  ["10 second pull timer for the whole group (/countdown 10)."] =
    "10sekundový pull timer pro celou skupinu (/countdown 10).",
  ["5 second pull timer for the whole group."] =
    "5sekundový pull timer pro celou skupinu.",
  ["Asks everyone in the group to pick their role (tank / healer / damage)."] =
    "Požádá všechny ve skupině, aby si vybrali roli (tank / healer / damage).",
  ["Shows the battle res (Rebirth), Ankh, Soulstone and Divine Intervention cooldowns of the group. Players need GuildSR to report theirs."] =
    "Ukáže cooldowny battle resu (Rebirth), Ankhu, Soulstonu a Divine Intervention ve skupině. Hráči potřebují GuildSR, aby poslali svoje.",
  ["Starts a break: you pick how many minutes and everyone with GuildSR sees a countdown bar. Click again to change or cancel it (0)."] =
    "Spustí přestávku: vybereš počet minut a každý s GuildSR uvidí odpočítávací lištu. Dalším klikem ji změníš nebo zrušíš (0).",
  ["Click to show / hide marks for your target."] =
    "Klikni a zobrazíš / skryješ značky na cíl.",
  ["Click to show / hide marks you place on the ground."] =
    "Klikni a zobrazíš / skryješ značky, které dáváš na zem.",
  ["Click, then click on the ground to place it."] =
    "Klikni a pak klikni na zem, kam ji chceš položit.",
  ["Alt+click an item (bags, loot window, chat) to roll it.  Trade the winner and GuildSR fills the trade window."] =
    "Alt+klik na předmět (taška, loot okno, chat) ho dá do rollu.  Otevři trade s výhercem a GuildSR vyplní trade okno.",
  ["Default number of items each player can soft-reserve in a new raid (1 to 20). You can change it for one raid under Plan a raid (SR per player)."] =
    "Výchozí počet předmětů, které si každý hráč může soft-reserve v novém raidu (1 až 20). Pro jeden raid to změníš v Plan a raid (SR per player).",
  ["Points a player gains on each reserved item for every raid they attend (Present) with the same SR. The points are added to their /roll for that item."] =
    "Body, které hráč získá na každém rezervovaném předmětu za každý raid, na kterém byl (Present) se stejným SR. Body se přičtou k jeho /roll na ten předmět.",
  ["Points for a player on the bench (online and on time) who has an SR. Players who signed up but have no status when the raid is closed also get Bench."] =
    "Body pro hráče na benchi (online a včas), který má SR. Bench dostanou i hráči, kteří se přihlásili, ale při uzavření raidu nemají status.",
  ["Subtracted from the raid bonus when a player comes late (default +100 - 50 = +50)."] =
    "Odečte se z raid bonusu, když hráč přijde pozdě (výchozí +100 - 50 = +50).",
  ["Subtracted from the points of each reserved item when a player had an SR, did not sign up and did not come. It also counts as an absence."] =
    "Odečte se z bodů každého rezervovaného předmětu, když měl hráč SR, nepřihlásil se a nepřišel. Počítá se to i jako absence.",
  ["After this many absences in a row (No-show) all of the player's points in that instance are reset to 0. Excused does not count."] =
    "Po tolika absencích za sebou (No-show) se všechny body hráče v té instanci vynulují. Excused se nepočítá.",
  ["How many seconds players have to /roll. The raid lead can change it for one raid in the Loot tab."] =
    "Kolik sekund mají hráči na /roll. Raid lead to pro jeden raid změní v záložce Loot.",
  ["Lowest item quality shown in the loot panel and recorded as a drop: 2 = green, 3 = blue, 4 = epic, 5 = legendary."] =
    "Nejnižší kvalita předmětu v loot panelu a zapsaná jako drop: 2 = zelená, 3 = modrá, 4 = epic, 5 = legendary.",
  ["On = officers in the raid also see the buffs and consumables overview when a ready check starts. Off = only the one who started the ready check (the raid lead) sees it. Players always see in chat what they are missing."] =
    "On = officeři v raidu při ready checku také uvidí přehled buffů a consumables. Off = uvidí ho jen ten, kdo ready check spustil (raid lead). Hráči vždy uvidí v chatu, co jim chybí.",
  ["On = a player who already won an item with a main spec roll in this raid rolls after everyone else on the next main spec rolls (still before off spec and gold). SR rolls are not affected and SR wins don't count.\n\nExample: Anna won boots with MS 95. On the next item Anna rolls MS 99 and Bob MS 40 - Bob wins, because Anna has +1. If only Anna rolls main spec, she still wins (before off spec).\n\nOff (default): the highest main spec roll always wins.\n\nFor one raid you can turn it on or off under Plan a raid (+1 MS button) or by clicking the raid under Planned raids."] =
    "On = hráč, který už v tomto raidu vyhrál předmět main spec rollem, rolluje u dalších main spec rollů až po všech ostatních (stále před off spec a gold). SR rollů se to netýká a SR výhry se nepočítají.\n\nPříklad: Anna vyhrála boty s MS 95. U dalšího předmětu Anna hodí MS 99 a Bob MS 40 - vyhraje Bob, protože Anna má +1. Když main spec rolluje jen Anna, stejně vyhraje (před off spec).\n\nOff (výchozí): vždy vyhraje nejvyšší main spec roll.\n\nPro jeden raid to zapneš nebo vypneš v Plan a raid (tlačítko +1 MS) nebo kliknutím na raid v Planned raids.",
  ["On = SRs lock by themselves 2 minutes after the raid start time, so nobody changes them during the raid. The data owner's addon does it (also when they log in later, up to 12 hours after the start). A raid planned at the last minute stays open at least 30 minutes for SRs.\n\nA raid that was already locked once (by hand or automatically) is not locked again: Unlock SR in the Raid tab opens it and it stays open.\n\nOff: lock the SRs yourself with Lock SR."] =
    "On = SR se zamknou samy 2 minuty po začátku raidu, takže je během raidu nikdo nemění. Dělá to addon data ownera (i když se přihlásí později, do 12 hodin od začátku). Raid naplánovaný na poslední chvíli zůstane otevřený pro SR aspoň 30 minut.\n\nRaid, který se už jednou zamkl (ručně nebo automaticky), se znovu nezamyká: Unlock SR v záložce Raid ho otevře a zůstane otevřený.\n\nOff: SR zamkneš sám přes Lock SR.",
  ["Which guild ranks count as officers in GuildSR, by rank number in the guild (0 = GM, 1 = the rank below, ...). Every rank up to this number is an officer: 0 = only the GM, 1 = GM and rank 1, 2 = GM, rank 1 and rank 2. Officers can plan raids and use the officer tools (with a data owner set, only the data owner changes data). Only the GM can change this."] =
    "Které guild ranky se v GuildSR počítají jako officeři, podle čísla ranku v guildě (0 = GM, 1 = rank pod ním, ...). Každý rank až po toto číslo je officer: 0 = jen GM, 1 = GM a rank 1, 2 = GM, rank 1 a rank 2. Officeři můžou plánovat raidy a používat officer nástroje (s nastaveným data ownerem mění data jen data owner). Změnit to může jen GM.",
  ["For groups from the world. SRs come by whisper (!sr [item]), from a softres.it import, or you add them. Nothing is sent to your guild and guild points do not change."] =
    "Pro skupiny ze světa. SR přicházejí šeptem (!sr [předmět]), z importu ze softres.it, nebo je přidáš ty. Nic se neposílá tvé guildě a guild body se nemění.",
  ["Only the PUG leader can change the session. You can also whisper the leader: !sr [item]."] =
    "Session může měnit jen PUG leader. Leaderovi můžeš i pošeptat: !sr [předmět].",
  ["Players add their own SR by whisper or in My SR."] =
    "Hráči si přidávají SR sami šeptem nebo v My SR.",
  ["On softres.it open your raid, click 'Gargul Export' (or CSV), copy everything and paste it here (Ctrl+V)."] =
    "Na softres.it otevři svůj raid, klikni na 'Gargul Export' (nebo CSV), zkopíruj všechno a vlož to sem (Ctrl+V).",
  ["Soft reserve: roll + bonus. SR rolls win before everyone else."] =
    "Soft reserve: roll + bonus. SR rolly vyhrávají před všemi ostatními.",
  ["Off spec (/roll 99). Wins only if nobody rolled SR or main spec."] =
    "Off spec (/roll 99). Vyhraje, jen když nikdo nerolloval SR ani main spec.",
  ["Gold (/roll 98) - only wants to sell the item. Lowest priority."] =
    "Gold (/roll 98) - chce předmět jen prodat. Nejnižší priorita.",
  ["Has an SR on this item but has not rolled yet."] =
    "Má SR na tento předmět, ale ještě nerolloval.",
  ["Language of the tooltips and the Help guide. Button names and words like SR, data owner or officer stay in English."] =
    "Jazyk tooltipů a návodu Help. Názvy tlačítek a slova jako SR, data owner nebo officer zůstávají anglicky.",
  ["Who gives which buff: paladin Blessings and auras, shaman totems, curses, sunder and Fortitude / Mark of the Wild / Intellect by groups. Auto fills it in, Announce posts it to raid chat."] =
    "Kdo dává který buff: paladin Blessingy a aury, shaman totemy, curse, sunder a Fortitude / Mark of the Wild / Intellect podle skupin. Auto to vyplní, Announce to pošle do raid chatu.",
  ["Fills in everything from the groups: one Blessing per paladin (Kings, Wisdom, Might, Salvation...), auras by group, Windfury / Grace of Air taken in turns, curses, sunder for the main tank and Fortitude / Mark of the Wild / Intellect split by groups. Change anything by hand afterwards."] =
    "Vyplní všechno podle skupin: jeden Blessing na paladina (Kings, Wisdom, Might, Salvation...), aury podle skupiny, Windfury / Grace of Air se střídají, curse, sunder pro main tanka a Fortitude / Mark of the Wild / Intellect rozdělené podle skupin. Pak můžeš cokoli změnit ručně.",
  ["Posts the assignments to raid chat (party chat in a party), so players without GuildSR see them too."] =
    "Pošle přiřazení do raid chatu (v partě do party chatu), takže je vidí i hráči bez GuildSR.",
  ["Removes the assignments of the players listed here."] =
    "Smaže přiřazení hráčů v tomto seznamu.",
  ["Totems reach the shaman's group. Windfury, Grace of Air and Strength of Earth reach the whole raid on WoW Forever, so one shaman per totem is enough."] =
    "Totemy působí na skupinu shamana. Windfury, Grace of Air a Strength of Earth působí ve WoW Forever na celý raid, takže na každý totem stačí jeden shaman.",
  ["Groups: which groups this player buffs (Fortitude, Mark of the Wild, Arcane Intellect...). For Innervate: who gets it (healers first)."] =
    "Groups: které skupiny tento hráč buffuje (Fortitude, Mark of the Wild, Arcane Intellect...). U Innervate: kdo ho dostane (nejdřív healeři).",
  ["Blessing: the Greater Blessing this paladin keeps on everyone. Aura: the aura in their own group. Judgement: the judgement this paladin keeps on the boss (Wisdom, Light, Crusader)."] =
    "Blessing: Greater Blessing, který tento paladin udržuje na všech. Aura: aura v jeho skupině. Judgement: judgement, který tento paladin udržuje na bossovi (Wisdom, Light, Crusader).",
  ["Who gives which buff in this raid: paladin Blessing, aura and judgement, shaman totems, curses, sunder and Fortitude / Mark of the Wild / Intellect by groups. The raid lead fills it in, everyone can look."] =
    "Kdo dává který buff v tomto raidu: paladin Blessing, aura a judgement, shaman totemy, curse, sunder a Fortitude / Mark of the Wild / Intellect podle skupin. Raid lead to vyplní, podívat se může každý.",
  ["Saves the assignments with this raid and sends them to the guild. Everyone sees them here (Buffs button in the Groups tab), and each paladin, shaman and buffer gets a message with their own buffs."] =
    "Uloží přiřazení k tomuto raidu a pošle je guildě. Každý je vidí tady (tlačítko Buffs v záložce Groups) a každý paladin, shaman a buffer dostane zprávu se svými buffy.",
  ["Throws away your unsaved changes."] =
    "Zahodí tvoje neuložené změny.",
  ["Raid: the assignments are saved with the planned raid and everyone sees them (Save & share).\n\nCurrent group: for the raid or party you are in right now, with no planned raid. The assignments stay only on this computer - use Announce so the group knows."] =
    "Raid: přiřazení se uloží k naplánovanému raidu a vidí je každý (Save & share).\n\nCurrent group: pro raid nebo partu, ve které jsi právě teď, bez naplánovaného raidu. Přiřazení zůstanou jen na tomto počítači - skupině je pošli přes Announce.",
  ["Change the time, prize or event points, cancel or delete the event."] =
    "Změň čas, výhru nebo event body, zruš nebo smaž event.",
  ["Closes the question, posts the right answer and the fastest player to guild chat, and counts the points."] =
    "Uzavře otázku, pošle správnou odpověď a nejrychlejšího hráče do guild chatu a spočítá body.",
  ["Draws the bracket from everyone who signed up (random order, byes if needed). The host's addon then reads each duel result by itself when the host is nearby; or set it with a click."] =
    "Sestaví pavouka ze všech přihlášených (náhodné pořadí, volné postupy podle potřeby). Addon hosta pak sám čte výsledek každého duelu, když je host poblíž; nebo ho nastav kliknutím.",
  ["Event points of everyone in this season, and the prize gold hosts still owe. Event points never change SR points."] =
    "Event body všech v této sezóně a výherní zlato, které hosté ještě dluží. Event body nikdy nemění SR body.",
  ["Give a player tickets by hand, with a reason (e.g. a gift to the guild bank). Everyone sees the reason."] =
    "Dej hráči tikety ručně, s důvodem (např. dar do guild banky). Důvod vidí všichni.",
  ["Name and dates of the season (officers). The ladder counts finished events between these dates."] =
    "Název a data sezóny (officeři). Žebříček počítá skončené eventy mezi těmito daty.",
  ["Plan a guild event from a template. Officers and Event hosts (a list of names kept by officers) can do this."] =
    "Naplánuj guild event ze šablony. Můžou to officeři a Event hosts (seznam jmen, který spravují officeři).",
  ["Players trade the gold to the host. The host's addon counts every trade by itself - nobody types anything."] =
    "Hráči pošlou zlato hostovi tradem. Addon hosta započítá každý trade sám - nikdo nic nepíše.",
  ["Players who may create and run events without being officers. They can't touch SR points, raids or loot."] =
    "Hráči, kteří můžou vytvářet a vést eventy, aniž by byli officeři. Nemůžou měnit SR body, raidy ani loot.",
  ["Posts the event to guild chat (one line): what, when, host and prize."] =
    "Pošle event do guild chatu (jeden řádek): co, kdy, host a výhra.",
  ["Posts the next question to guild chat and opens the answers for the set time."] =
    "Pošle další otázku do guild chatu a otevře odpovědi na nastavený čas.",
  ["Posts the top 10 of the season to guild chat (two lines)."] =
    "Pošle top 10 sezóny do guild chatu (dva řádky).",
  ["Season points for everyone who joined, extra for the winner and 2nd place. They never change SR points."] =
    "Sezónní body pro každého, kdo se zúčastnil, navíc pro vítěze a 2. místo. Nikdy nemění SR body.",
  ["Shuffles everyone who signed up (and paid the buy-in) into tables of 4-5 and posts them to the raid. Then the first player at each table types /roll 1000."] =
    "Náhodně rozdělí všechny přihlášené (kteří zaplatili vklad) do stolů po 4-5 a pošle je do raidu. Pak první hráč u každého stolu napíše /roll 1000.",
  ["The player on turn didn't roll in time - put them out."] =
    "Hráč na tahu nehodil včas - vyřaď ho.",
  ["Trades are counted by themselves. Use this only for gold paid another way (mail, or before you had GuildSR)."] =
    "Trady se započítají samy. Tohle použij jen pro zlato zaplacené jinak (poštou, nebo předtím, než jsi měl GuildSR).",
  ["Writes down the level of everyone who signed up (from the guild roster) and starts the race."] =
    "Zapíše level každého přihlášeného (z guild rosteru) a spustí závod.",
  ["Your addon types /roll 1-N for you. The server's roll picks the ticket, everyone sees it in chat, and the winner is posted to guild chat."] =
    "Tvůj addon za tebe napíše /roll 1-N. Hod serveru vybere tiket, všichni ho vidí v chatu a vítěz se pošle do guild chatu.",
}
