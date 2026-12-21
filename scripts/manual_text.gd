class_name ManualText
## Spillets egen manual, skrevet med vores egne ord ud fra de regler, spillet bruger.
## Format: "# Emne" starter et emne, "## Afsnit" en underoverskrift, "- " en punktliste.
## Pladsholdere på deres egen linje erstattes med tabeller fra spillerens egne Mordor-data:
## {RACES}, {RACE_RES}, {GUILDS}, {GUILD_STATS}, {SPELLS} og {GUILD_SPELLS} (se ManualDialog).

const DA := """
# Kom i gang
Mordor er et rollespil, hvor du bygger karakterer op i byen og sender dem ned i et labyrintisk dyb med 15 niveauer. Jo dybere du kommer, jo farligere bliver monstrene, og jo bedre bliver skattene.

## Din første karakter
- Vælg Create a Character i hovedmenuen.
- Vælg race, køn og alignment (Good, Neutral eller Evil).
- Vælg et portræt: klik på billedet eller All for at se dem alle på én gang, eller bladr med pilene.
- Fordel dine stat points. Auto-knappen ved et gilde fordeler dem, så du opfylder gildets krav.
- Giv karakteren et navn og eventuelt en kode.

## Den første tur
- Gå til Guilds i byen og meld dig ind i et gilde. Uden gilde er du Nomad.
- Køb udstyr i General Store, og tag det på under fanebladet Items.
- Gå til Dungeon. Du starter på trappen på niveau 1 og kigger mod nord.
- Hold dig tæt på trappen i starten, og gå op igen, når dine hits er lave.
- Hvil i byen: når du kommer op fra dybet, bliver du helet, men du ældes lidt, jo mere såret du var.

## Gode råd
- Sæt guld i banken, før du går ned. Guld, du bærer, kan gå tabt.
- Identificér ting i butikken, før du bruger dem. En forbandet ting kan ikke tages af igen uden hjælp.
- Spil gerne flere karakterer sammen i en gruppe på op til fire. Alle deler det samme automap.
- Se også emnet Hints og spørgsmål.

# Historien
Under byen Rohin lå engang dværgenes miner i Dejenol. Dværgene gravede dybere og dybere, indtil gulvet i den nederste skakt en dag gav efter. Nedefra kom væsner, ingen havde set før, og minerne blev forseglet for at holde dem nede.

Senere stjal en troldmand den store dør, der lukkede minerne. Det kostede et par års krig, og bagefter gik stedet i glemmebogen i mere end tusind år.

Til sidst fandt en mand ved navn Marlith indgangen igen. Byen dannede gilderne for at oplære eventyrere, der kunne udforske dybet, og nu går de derned efter guld, ære og sjældne ting. Det fortælles, at en djævlefyrste venter i det allerdybeste.

# Skærmen
I byen og i dybet er skærmen delt i vinduer: karaktervinduet, vinduet med ting og besværgelser, beskederne, gruppen og knapperne. Træk i et vindues titellinje for at flytte det, og i kanten for at ændre størrelsen.

## Karaktervinduet
Fanebladene øverst viser forskellige sider af den valgte karakter:
- Look: karakterens billede og navn.
- Buffers: karakterens ti genveje (Shift+1-0). Højreklik på en besværgelse i Spells eller en eliksir/ting i tasken og vælg Set Buffer for at lægge den på et tal. ✕ tømmer en buffer.
- Misc: oplysninger om den ting eller besværgelse, du sidst bad om Info på.
- Klik på portrættet på Stats-siden for at vælge et andet blandt alle portrætterne.
- Stats: de seks stats, hits, mana, alder, Att/Def, guld, erfaring og status.
- Resist.: karakterens modstand mod de elleve slags angreb og magi.
- Char: race, alignment, dage spillet, drab og dødsfald, og den aktuelle quest.
- Guild: dine gilder og niveauer samt gildeevnerne (Thieving, Fighting, Perception og så videre).

## Ting, besværgelser og ledsagere
- Items: det, du har på, og det, du bærer. Equip, Use, Drop og Info virker på den valgte ting.
- Dobbeltklik på noget, du har på, for at tage det af. Dobbeltklik på en ting i tasken bruger den.
- Højreklik på en ting for de samme valg og Give to, der giver tingen til en anden i gruppen. Give to findes også som knap under Info.
- Træk en ting fra tasken over på en anden karakters navn i Party Information for at give den væk, eller over på General Store for at vælge den i Identify, Realign & Sell-boksen. Derefter trykker du selv Sell, ID eller Realign. En forbandet ting, du har på, kan trækkes over i Uncurse Items-boksen. Under kamp kan man ikke give ting væk.
- Træk en karakters navn i Party Information op eller ned på en andens plads for at ændre gruppens rækkefølge. Den forreste er gruppens fører. Det kan ikke gøres under kamp.
- Spells: dine besværgelser. Cast kaster den valgte, og Info viser detaljer. Højreklik (eller knappen Buffer) lægger den på en buffer; tallet i [ ] viser, hvilken.
- Companions: dine ledsagere, deres hits og hvor stærkt de er bundet.

## Beskeder
Alt, hvad der sker i kampe, i butikker og i dybet, skrives i beskedvinduet. Rul op for at læse ældre beskeder.

## Gruppen
Viser alle i gruppen med navn, hits, mana, status og deres valg i kamp. Switch To skifter til næste karakter, Leave forlader gruppen, og Options sætter, hvad karakteren gør, når en kamp begynder.

## Knapperne
- I byen: Help, Manual, Exp (hvor meget erfaring du mangler), Join (inviter en karakter i gruppen), Save og Game Options.
- I dybet: den valgte karakters buffers (Shift+1-0), Map, Pickup, Fight, Spell, Open, Stairs, Join, Exit, Game Options og Manual.

# Hovedmenuen
- Create a Character: lav en ny karakter.
- Load Character: indlæs en karakter. Når en karakter er indlæst, skifter menuen.
- Run: start spillet med den indlæste karakter.
- Unload Character: læg karakteren væk igen.
- Exchange Items: flyt ting mellem karakteren og en anden af dine karakterer, også en død en.
- Change Password: skift karakterens kode.
- Delete Character: slet karakteren for altid.
- Character List: alle dine karakterer.
- Hall of Records: rekorderne, fx den mest erfarne, den rigeste og den stærkeste, og hvem der er bedst til kamp, magi og tyveri.
- Manual: denne manual.
- HelpLesson: en kort introduktion.
- Options: lyd, musik, skærm og sprog (se Indstillinger).
- About: om spillet. Exit: afslut.

# Indstillinger
Options i hovedmenuen og Game Options i byen og dybet åbner samme vindue. Det har faner: Sound, Display, Gameplay, Original Bugs og Other (i hovedmenuen også Mordor Data). Klik på en fane, eller skift med Ctrl+Tab og Ctrl+Shift+Tab.

## Lyd og musik
- No Music, No Sound FX, No Message Sound og No HELP Sound slår lydtyper fra.
- Music Vol. og FX Vol. styrer lydstyrken.

## Skærm
- Opløsning og Fullscreen.
- Own Pictures (not Mordor II): brug moddens egne portrætter og genstandsikoner i stedet for Mordor II's. Har du ikke Mordor II, bruges de egne billeder altid.
- Modern UI: pergamentvinduer og træknapper, egne billeder af byens bygninger, egne dungeon-teksturer (et nyt tema for hver tredje dybde) og egne monsterbilleder, og monstrene står som animerede figurer i 3D-billedet under kamp. Slå fra for originalens udseende. Slået til som standard.
- Chests in 3D View: kister vises også som kasser på gulvet i dybet. Slået fra som standard; kisten ses altid i kistevinduet.
- Huller i gulvet: gruber og skakter ses som huller i 3D-billedet, når du har gået på feltet eller opdaget dem med perception (det samme som på automappet).
- Touch Controls: store pile- og Fight-knapper i dybet til telefon og tablet. Virker fra næste gang, du går ned.

## Spillet
- Tavern (Mordor II): tænd eller sluk for tavernaen med dusører.
- Final Boss (Lord of the Deep): tænd eller sluk for slutbossen på nederste niveau. Slået fra spiller du som i originalen, uden slutboss.
- Equipment Counts for Item Stats: bonusser fra båret udstyr tæller med, når en ting kræver bestemte evner (fx en tomes Int og Wis 10). I originalen tæller kun dine naturlige evner. Fra som standard.
- Original Bugs: rettelser af fejl i selve originalen. Hver rettelse er en indstilling, og alle er slået fra som standard, så spillet opfører sig som originalen. Hold musen over en indstilling for at se, hvad den ændrer.
  - Fix: Monster Defense: i originalen tæller monstrenes forsvar ikke, når du rammer dem. Slå det til for sværere kampe.
  - Fix: Chest Trap Resistance: originalens giftgas- og sporefælde virker bagvendt, så høj modstand gør det mere sandsynligt at blive ramt.
  - Fix: Monster Spell Damage: når flere monstre angriber, og et af dem kaster en besværgelse, smider originalen skaden fra slagene før besværgelsen væk.
  - Fix: Thief's Reach: i originalen kan en tyv aldrig tage tingen på den første plads i tasken.
  - Fix: Companion Spells: i originalen prøves en ledsagers besværgelse mod ledsagerens egen immunitet over for magi i stedet for monstrets.
  - Fix: Companion Stoning: når en ledsager prøver at forstene et monster, bruger originalen ledsagerens egen Constitution i stedet for monstrets.
  - Fix: Monster Class Odds: når originalen vælger, hvilken slags monster et rum får, tæller den første slags dobbelt, og resten får chancen fra slagsen før.
  - Fix: Forfeit Quest Hit Points: en opgivet quest tager i originalen to hits for lidt tilbage af den tilfældige del for hvert tabt niveau.
- Language / Sprog: dansk eller engelsk.
- Reset Windows: sætter vinduerne i byen og dybet tilbage, hvis du har flyttet dem. Klassisk og Modern UI husker hver sine vinduespositioner, og Reset Windows nulstiller kun det udseende, du bruger nu.

## Data
I hovedmenuens Options vælger du, hvor dine Mordor 1.1-data ligger (spillet kræver dem), og om du vil hente billeder fra Mordor II. Uden Mordor II får du moddens egne portrætter og ikoner.

# Karakterer
## Stats
Hver karakter har seks stats. Racen bestemmer, hvor lav og hvor høj hver stat kan være, og gilderne kræver visse stats for at lade dig blive medlem.
- Strength: hvor tit du rammer, og hvor hårdt.
- Intelligence: at ramme, din mana, og at genkende ting og monstre.
- Wisdom: at ramme, din mana, at finde fælder, at genkende ting og monstre, og at slippe uskadt væk fra en kamp.
- Constitution: hits pr. niveau, chancen for at blive genoplivet, og modstand mod gift, sygdom, forstening, ældning, lammelse, ånde og besværgelser.
- Charisma: om monstre vil slutte sig til dig, hvor længe ledsagere bliver, og hvor fjendtlige monstre er.
- Dexterity: at ramme, at desarmere fælder, hvor hurtigt du åbner en kiste i kamp, at undgå tyveri, at slippe uskadt væk, og at overraske monstre.

## Naturlige stats
Ting og besværgelser kan hæve dine stats midlertidigt. Det er dine naturlige stats, altså uden den slags hjælp, som gilderne og udstyret kræver, og som bestemmer din største mana.

## Stat points ved oprettelse
Alle stats starter fem over racens minimum. Du får racens bonuspoint at fordele oven i, og du kan også flytte point fra en stat til en anden, så længe ingen stat går under minimum eller over maksimum.

## Hits
Hvert gilde giver et antal hits pr. niveau op til et bestemt niveau, og derefter et mindre, fast antal. En Constitution over 16 giver ekstra. Du får kun hits, når du stiger i det gilde, hvor dit niveau er højest. Se gildetabellen under Gilder.

## Att/Def
Attack og Defense står i procent. Attack øger din chance for at ramme, og Defense mindsker monstrenes. Gildeniveau og udstyr hæver dem.

## Alignment
Good, Neutral og Evil. Nogle racer og gilder tillader kun bestemte alignments. Gode og onde karakterer kan ikke være i samme gruppe. Udstyr har også en alignment (se Udstyr).

## Alder
Karakterer ældes, når de hviler, bliver genoplivet, rammes af visse fælder og bruger visse ting. Et år er 365 dage. Når en karakter nærmer sig racens maksimale alder, kan den dø af alderdom nede i dybet.

## Racer
{RACES}

## Racernes modstand og erfaring
Exp er racens erfaringsfaktor: jo højere, jo mere erfaring skal racen bruge pr. niveau. Resten er modstand i procent mod Fire, Cold, Electrical, Mind, Disease, Poison, Magic, Stone, Paralysis, Drain og Acid.
{RACE_RES}

# Gilder
Et gilde giver dig hits, evner og besværgelser. Du kan være medlem af flere gilder og skifte mellem dem i Guilds. Dit niveau i hvert gilde bliver gemt.

## At stige i niveau
- Når du har nok erfaring, trykker du Make Level i dit gilde.
- Gildet tager et gebyr i guld. Mangler du guld på dig, tages resten fra banken.
- Du får kun nye hits, hvis gildet er dit højeste.
- Exp. Info viser, hvad du mangler.

## Pinned
Har du erfaring nok til to niveauer, er du pinned: du får ingen erfaring, før du har steget et niveau.

## Quests
Fra niveau 5 kan gildet give dig en quest: dræb et bestemt monster eller hent en bestemt ting. Du kan ikke stige igen, før questen er klaret. Du kan kun opgive en quest med Forfeit Quest, når du er pinned, og det koster niveauer i gildet.

## GuildMaster
Den karakter, der har det højeste niveau i et gilde, er gildets GuildMaster og får gildets mærke. Når en anden kommer højere op, overtager den titlen.

## Gildernes krav
{GUILDS}

## Hits, erfaring og evner
AH er hits pr. niveau op til niveau ML, og MH er hits pr. niveau derefter. Exp er gildets erfaringsfaktor, og Quest er, hvor ofte gildet giver quests. De sidste seks kolonner viser, hvor godt gildet lærer hver evne: Thieving, Backstabbing, Critical Hit, Multiple Swings, Fighting og Perception. Tallene er gildets egne vægte; et højere tal betyder, at evnen vokser hurtigere.
{GUILD_STATS}

## Evnerne
- Thieving: at desarmere fælder og at undgå at blive bestjålet.
- Backstabbing: at stikke et monster i ryggen for ekstra skade.
- Critical Hit: et slag, der dræber med det samme.
- Multiple Swings: flere slag pr. runde.
- Fighting: at ramme i nærkamp.
- Perception: at opdage særlige felter, hemmelige døre og fælder.

# Gruppe
Op til fire karakterer kan gå sammen i en gruppe. Gruppen deler automap, og alle går ned i dybet sammen.
- Join inviterer en anden af dine karakterer. Du skal kende dens kode.
- En død karakter, der venter på at blive genoplivet, kan også komme med.
- Gode og onde karakterer kan ikke være i samme gruppe.
- Alt+1-4 vælger en karakter, og N går til den næste. Switch To gør det samme.
- Leave forlader gruppen.
- Options sætter, hvad hver karakter gør, når en kamp begynder.
- Erfaring går til den, der gør skaden og dræber. Guld deles ligeligt mellem de levende.
- Når én i gruppen klarer en quest-opgave, tæller det for alle, der har den samme quest.
- Dør den aktive karakter, overtager den næste.

# Byen
Byen har de samme bygninger som originalen. Alt+det understregede bogstav åbner en bygning.

## General Store
- BUY: køb udstyr. Varer, andre har solgt, kommer på hylden. Tallene som 0 1 1 0 viser, hvor mange butikken har af hver alignment.
- Sell: sælg ting fra din taske. Prisen falder, jo flere butikken har i forvejen. Drikke og skriftruller med flere ladninger end en fuld ting sælges en hel tings ladninger ad gangen.
- ID: betal for at identificere en ting et trin mere.
- Uncurse: fjern en forbandet ting, du har på.
- Realign: skift en tings alignment. Tingen skal være helt identificeret.
- Combine: læg ladningerne fra flere ens ting sammen.

## Morgue
- Raise: genopliv en død karakter. Din egen krop koster mindre og har bedre chance. For en anden karakter venter genoplivningen, til den døde siger ja næste gang, den logges ind.
- Hire Rescuers: send folk ned efter en navngiven karakter. Du skal gætte niveauet præcist og koordinaterne inden for 8 felter. Under niveau 25 kommer redningsfolkene ikke altid tilbage.
- Grab Body: tag et lig med fra morguen, fx for at genoplive det med en besværgelse.

## Guilds
Meld dig ind, stig i niveau, skift aktivt gilde og læs gildets log. Her ligger også The Library.

## The Library
Gildernes fælles opslagsbog over monstre og ting, delt af alle dine karakterer. Den findes under knappen Library i Guilds.
- Et monster kommer ind, når I ser en gruppe for hvad den er (usynlige kun for den, der kan se usynlige). Jo bedre jeres identifikationsevne, jo mere står der: først kun størrelsen, så typen, så stats, og til sidst evner, angreb, besværgelser og modstand.
- Får du et monster som ledsager, kommer det ind med det, du ved om ledsageren. Identificér den helt i Confinement, så bliver monstret helt kendt.
- En ting kommer ind, når den er næsten eller helt identificeret. Helt kendt viser også forbandelse, besværgelse og evner.
- Biblioteket husker, hvor mange der er set eller fundet, hvem der skrev det ind først, hvor og hvornår det sidst blev set, og hvor mange eventyrere et monster har dræbt.

## Confinement
Køb, sælg, identificér og bind ledsagere. Hver slags væsen og alignment har sin egen hylde. Du kan også ændre en ledsagers alignment, men det er risikabelt. Mangler du guld på dig, tages resten fra banken.

## Seer
Seeren finder monstre, genstande og personer i dybet mod betaling. Han når kun ned til niveau 12, og jo dybere, jo oftere tager han fejl.

## Bank
Sæt guld og genstande i sikkerhed. Det, der står i banken, kan ikke gå tabt i dybet.

## Tavern
Tavernaen kommer fra Mordor II. Her kan du tage dusører (bounties): dræb et monster eller fang det som ledsager og aflever det. Den kan slås fra under Game Options.

# Dybet
## At bevæge sig
- Pil op eller W: gå frem. Pil ned eller S: gå tilbage.
- Pil venstre/højre eller A/D: drej.
- Q og E: gå til siden.
- Mellemrum, Enter eller T: brug trappen eller tag en faldskakt. Under kamp virker T og Stairs-knappen stadig: monstrene får ét angreb, når I går.
- O: åbn kisten foran dig.

## Automap
Automappet er fælles for alle dine karakterer. Det viser de felter, du har gået på, og dets vægge og døre. Af særlige felter viser det kun pit, trapper, vand, kviksand, tåge og faldskakt. Resten skal perception regne ud. Dobbeltklik på det lille kort for at åbne det store.

Hold musen over et felt for at se, hvad du ved om det (fx hul, antimagi eller trappe). Klik på et felt på det store kort for at gå derhen ad en kendt, sikker vej (Gå hertil) eller skrive en note på feltet. Et tryk på en tast stopper turen, og den stopper også, hvis der kommer monstre. Giver Seeren et bestemt sted, vises det som en grøn ring på kortet. Ringen forsvinder, når du kommer derhen, eller når du højreklikker på den.

## Særlige felter
- Pit: du falder og tager skade. Tungt udstyr gør faldet værre.
- Faldskakt (chute): du falder et eller flere niveauer ned. Svævende karakterer kan blive oppe.
- Vand og kviksand: bliver du stående, kan du drukne eller blive suget ned. Tungt udstyr gør det værre. Svæv over dem med magi.
- Tåge: du kan ikke se noget, og kun de vægge, du går ind i, kommer på kortet.
- Teleporter: flytter dig et andet sted hen.
- Drejefelt (rotator): drejer dig, så du ikke ved, hvilken vej du vender.
- Anti-magi: ingen besværgelser virker.
- Extinguish: alle aktive besværgelseseffekter forsvinder.
- Stud: et sted, hvor stærkere monstre kan dukke op.
- Klippe (rock): bliver du teleporteret ind i klippe, dør du og sidder fast i den.

## Perception
Den bedste i gruppen holder øje. Står du foran et særligt felt, kan du opdage det, og står du på et, kan du regne ud, hvad det er. Hemmelige døre kan findes, når du står ved siden af dem. Perception afhænger af gilde, niveau og Wisdom.

## At fare vild
Visse felter og fælder kan få dig til at miste fornemmelsen af, hvor du er, hvilket niveau du er på, eller hvilken vej du vender. Så længe du er faret vild, tegner automappet ikke.

## Rum og monstre
Dybet er delt i rum. Mange rum har monstre, og nogle er huler med et fast monster. Et ryddet rum fyldes igen efter et stykke tid. Jo flere rum du har tømt på et niveau, jo hurtigere fyldes de igen.

# Kamp
Kampen kører i realtid. En runde varer omkring to sekunder, og når timeren løber ud, begynder en ny runde, også selvom du ikke gør noget.

## Dine valg
- Fight (F): angrib den valgte monstergruppe.
- Defend (D): forsvar dig. Det giver 50 % mere forsvar.
- Spell: kast en besværgelse.
- Item: brug en ting.
- Mellemrum: stop med at kæmpe.
- 1-4, eller klik på et monster (eller gruppens linje): vælg monstergruppe.
- Gå væk med piletasterne for at forsøge at flygte. Wisdom og Dexterity hjælper dig væk uden at blive ramt.
- Pause: stopper kampen, til du trykker Fortsæt.

## Combat Setting
Under Party Options i byen kan du vælge, hvad hver karakter gør fra start: Nothing, Fight, Defend eller en besværgelse, der kastes hver runde.

## Slag og ekstra slag
Nogle våben og gilder giver flere slag pr. runde. Et ekstra slag rammer kun videre, hvis det forrige dræbte sit mål.

## Fredelige monstre
Nogle monstre er venlige. Du kan gå videre eller angribe dem med F. Store kampbesværgelser over niveau 7 tager for lang tid at kaste mod fredelige monstre. Med J kan du lade et monster, der tilbyder det, slutte sig til dig.

## Erfaring og guld
Erfaring går til den, der gør skaden og dræber. Guldet fra en kamp deles ligeligt mellem alle i gruppen.

# Monstre
Dybets monstre bliver stærkere, jo dybere du går. Hvert monster hører til en type, fx dyr, udøde, dæmoner, drager eller mennesker, og typen betyder noget for, hvilke besværgelser der virker på det.
- Monstre kommer i grupper, og en kamp kan have op til fire grupper.
- Huler (lairs) har et fast monster, bedre skatte og nogle gange et enestående monster.
- Mange monstre er usynlige. De er omtrent dobbelt så svære at ramme.
- Monstre kan tåle bestemte slags magi og være helt immune over for noget.
- Indtil et monster er identificeret, kan det have et andet navn. Navnet kan skifte, når du lærer det bedre at kende.
- Charisma påvirker, hvor fjendtlige monstrene er.

## Monstrenes angreb
- Gift og sygdom: tærer på dig, til de bliver kureret.
- Forstening: du bliver til sten. Når du bliver kureret, mister du et point Constitution.
- Ældning: gør dig op til fem år ældre.
- Lammelse: du kan ikke handle.
- Elektrisk stød, ild, kulde og syre: ekstra skade af den slags.
- Dræn: tager niveauer eller erfaring.
- Ånde: rammer hele gruppen.
- Besværgelser: monstre kan kaste magi ligesom du.
- Kritisk slag og rygstik: dræber eller giver ekstra skade.
- Ødelæg ting: ødelægger noget, du har.
- Stjæl ting: tager kun noget fra det, du bærer, ikke det, du har på.
- Stjæl guld: tager guld fra dig.
Chancen for at blive bestjålet afhænger af din Dexterity og din Thieving-evne.

# Magi
Besværgelser kommer fra dine gilder. Hver besværgelse koster mana, og nye besværgelser låses op, efterhånden som du stiger i niveau. Kampbesværgelser rammer en eller flere monstergrupper. Andre helbreder, genopliver, beskytter eller hjælper uden for kamp.
- Din styrke med en besværgelse afhænger af dit niveau i det gilde, du lærte den i.
- Monstrenes modstand mod en type magi gør skaden mindre.
- Nogle besværgelser virker kun på én slags væsen.
- Charm gør et monster til din ledsager, hvis besværgelsen ville have dræbt det.
- Intelligence og Wisdom bestemmer, hvor meget mana du har.

## Skolerne
Besværgelserne er delt i 18 skoler: Fire, Cold, Electrical, Mind, Damage, Element, Kill, Charm, Bind, Heal, Movement, Banish, Dispell, Resistant, Visual, Magical, Location og Protection. Hvert gilde lærer hver skole i sit eget tempo, og nogle skoler slet ikke.

## Alle besværgelser
Level er besværgelsens niveau, Mana dens grundpris, og Gilder viser, hvilke gilder der lærer den, og fra hvilket gildeniveau.
{SPELLS}

# Gildernes besværgelser
Her er hvert gildes besværgelser ordnet efter det gildeniveau, hvor de bliver tilgængelige.
{GUILD_SPELLS}

# Udstyr
## At tage ting på
Du kan kun bruge en ting, hvis den passer til alle dine gilder, dit niveau, dine naturlige stats og din race. To-håndsvåben kræver begge hænder. Mange ting er bundet til et bestemt gilde.

## Én af hver slags
Ting er delt i klasser som våben, skjold, hjelm, rustning, handsker, ring og så videre. Du kan kun have én ting af hver klasse på ad gangen.

## Alignment på ting
En ting med samme alignment som dig virker fuldt ud. Er den ét trin væk, virker den halvt. Har den den modsatte alignment, virker den imod dig, og den kan sætte sig fast som en forbandelse.

## Metaller
Våben og rustning findes i flere metaller. Fra dårligst til bedst: bronze, jern, stål, adamantit og mithril.

## Tasken og vægt
Du kan bære 39 ting i alt, og det, du har på, tæller med. Guld vejer ingenting, men tungt udstyr får dig til at drukne lettere og gør fald i pits værre.

## Identifikation
En ting kan være identificeret i fire trin, fra næsten ukendt til helt kendt. Butikken tager betaling for hvert trin. Intelligence og Wisdom hjælper dig med selv at genkende ting. Når du kender en ting helt, ved du, om den er forbandet.

## Forbandede ting
En forbandet ting kan ikke tages af. Nogle tager sig selv på, så snart du finder dem. Uncurse i butikken fjerner dem.

## Ladninger
Drikke, skriftruller, stave og lignende har ladninger. Combine i butikken lægger ladninger sammen.

# Kister og fælder
Nogle monstre efterlader en kasse eller kiste. Den bedste i gruppen til at finde fælder undersøger den med det samme.
- Fælderne er bl.a. giftgas, sygdomssporer, eksplosion, ild, slim, teleporter, blackout, frygt og visnen.
- Feltet viser den fælde, du tror det er, hvor sikker du er, og din chance for at desarmere den. N skifter til en anden karakter.
- Open åbner kisten. Er den låst med magi, kan Charm of Opening låse den op. Forlad lader den stå.
- Kister i anti-magi har ingen lås.
- Dexterity og Thieving hjælper med at desarmere, og Wisdom med at genkende fælden.
- Guld fra kisten deles ligeligt mellem alle i gruppen.
- En kiste, ingen åbner, forsvinder efter et stykke tid.

# Død og genoplivning
## Når du dør i dybet
Du kan blive genoplivet af en anden karakter, vente på redning eller spille med en anden karakter. Venter du på redning, går der dage, og karakteren ældes tilsvarende. Det går hurtigst øverst på niveau 1.

## Genoplivning
- I morguen, med en besværgelse eller med Grab Body og en besværgelse.
- Chancen afhænger af Constitution og alder.
- Genoplivning ælder karakteren, og i morguen kan den koste et point Constitution. Jo lavere Constitution, jo større risiko.

## Komplikationer
Jo ældre karakteren er i forhold til racens levetid, jo større risiko er der for komplikationer. Så mister alle stats op til fem point, karakteren bliver 15 år ældre, de maksimale hits falder, og udstyr, du ikke længere har stats til, tages af.

## Sten og klippe
- Forstenet: kun Restore Flesh hjælper, og det koster et point Constitution.
- Fanget i klippen: kun Resurrect kan hente dig ud. Morguen og redningsfolk kan ikke hjælpe.

## Den dødes ting
En død karakters ting bliver hos den. Brug Exchange Items i hovedmenuen for at flytte dem til en anden karakter.

# Ledsagere
Du kan få ledsagere ved at charme monstre, købe dem i Confinement eller lade fredelige monstre slutte sig til dig. Du kan have op til fire, der kæmper med.
- Ledsagere ånder, spytter, slår og kaster besværgelser for deres ejer.
- Kun én ledsager pr. ejer kaster en besværgelse hver runde, og den slår ikke samme runde.
- Ved et uheld kan de ramme en anden i gruppen.
- Binding: jo stærkere bundet, jo mindre chance for, at en ledsager forlader dig. Bound for Life forlader dig aldrig. Du binder dem med magi eller i Confinement.
- En ledsager, der selv har sluttet sig til dig, kan ikke bindes og angriber ikke.
- Charisma påvirker, om monstre vil slutte sig til dig, og hvor længe de bliver.
- Frygt kan få ledsagere, der ikke er bundet for livet, til at flygte.
- Kun ejeren kan helbrede sin ledsager.
- Sælg eller identificér ledsagere i Confinement.
- Hold gerne gruppen og ledsagerne på højst seks i alt, så kampene ikke bliver for uoverskuelige.

# Taster og controller
## I dybet
- Pile eller W/A/S/D: gå og drej. Q/E: gå til siden.
- F: Fight. D: Defend (i kamp). Mellemrum: stop eller trapper.
- O: åbn kiste. P/L: saml lig op og læg det fra dig.
- N: næste karakter. J: lad et monster slutte sig til dig.
- 1-4 eller klik på et monster: vælg monstergruppe i kamp. Shift+1-9/0: den valgte karakters buffers (uden for kamp også uden Shift).
- V (Modern UI): Immersive dyb til og fra. 3D-billedet fylder skærmen, og gruppen står som kort nederst. C: karakterark. B eller I: taske. X: kast / brug. M: stort kort. Shift+N: forrige karakter. Esc: luk vinduerne eller Spilindstillinger. Klik på den valgte karakters kort åbner arket. Kan også slås til i Options under Skærm.

## I byen
- Alt + det understregede bogstav: bygning eller knap.
- Alt+1-4: vælg karakter. N: næste karakter.
- F2, F3, F4, F6, F7, F9 eller Ctrl+L/S/R/C/G/B/M: faneblade.

## Controller
- D-pad eller stik: gå (i byen: vælg).
- A: Fight, åbn kiste eller trapper. B: stop eller tilbage.
- X: kast besværgelse eller brug ting. Y: Defend eller saml lig op.
- LB/RB: gå til siden. LT: næste monstergruppe. RT: næste karakter.
- Back/View: stort kort. Start: Game Options.

# Hints og spørgsmål
## Hints
- Mange spillere bliver i Nomad-gildet til omkring niveau 30, før de skifter.
- Hold Intelligence og Wisdom på mindst 10, så du kan lære besværgelser fra bøger.
- Hav svæv (levitation) på, når du udforsker. Det redder dig fra pits, vand og faldskakter.
- Sælg de første ting, du finder, og brug pengene på at identificere resten.
- Hav en ekstra karakter, der kan hente de andre, hvis gruppen dør.
- Sæt en troldmand bag krigere, der står i Defend, så monstrene har svært ved at nå den.

## Spørgsmål
- Hvorfor kan jeg ikke åbne kisten? Den er låst med magi. Brug Charm of Opening.
- Hvorfor rammer jeg så sjældent? Monstret kan være usynligt, eller dit Attack er for lavt for dybden.
- Hvorfor skiftede monstret navn? Du har lært det bedre at kende, og det første navn var et gæt.
- Hvorfor får jeg ingen erfaring? Du er pinned. Stig et niveau i dit gilde.
- Hvorfor vil gildet ikke lade mig stige? Du mangler erfaring, guld eller at klare din quest.

# Forskelle fra originalen
Denne udgave følger originalens regler så tæt som muligt, men har nogle bevidste ændringer:
- En pauseknap i kampen.
- S går baglæns, og Q/E går til siden.
- Rettelserne under Original Bugs i Options (alle fra som standard).
- Equipment Counts for Item Stats under Options (fra som standard): udstyrets bonusser tæller med i tingenes evnekrav.
- Dybets Herre: en ekstra slutboss på niveau 15. Besejrer du ham, får du en sejrsskærm. Originalen har ingen slutboss, så han kan slås fra under Game Options.
- Tavernaen fra Mordor II.
- Kister forsvinder efter et stykke tid.
- Controller-støtte og skalering til store skærme.
- Kortet: hover-info, noter, Gå hertil og Seerens markør (se Automap).
- Kampfart under Options (Normal er originalens tempo).
- Originalens kontrolpanel (F10) findes ikke. Vinduerne kan stadig flyttes og trækkes større, og Reset Windows under Game Options sætter dem tilbage.
"""

const EN := """
# Getting started
Mordor is a role-playing game where you build up characters in the city and send them down into a maze of 15 levels. The deeper you go, the more dangerous the monsters and the better the treasure.

## Your first character
- Choose Create a Character in the main menu.
- Pick race, sex and alignment (Good, Neutral or Evil).
- Pick a portrait: click the picture or All to see them all at once, or step through with the arrows.
- Spend your stat points. The Auto button next to a guild spends them so you meet that guild's requirements.
- Give the character a name and, if you like, a password.

## The first trip
- Go to Guilds in the city and join a guild. Without a guild you are a Nomad.
- Buy equipment in the General Store and put it on in the Items tab.
- Go to the Dungeon. You start on the stairs on level 1, facing north.
- Stay close to the stairs at first, and go back up when your hits are low.
- Rest in the city: when you come up from the dungeon you are healed, but you age a little, the more so the more hurt you were.

## Good advice
- Put your gold in the bank before you go down. Gold you carry can be lost.
- Identify items in the store before you use them. A cursed item cannot be taken off without help.
- Play several characters together in a party of up to four. They all share the same automap.
- See also the topic Hints and questions.

# The story
Under the city of Rohin lay the dwarven mines of Dejenol. The dwarves dug deeper and deeper, until one day the floor of the lowest shaft gave way. Creatures nobody had seen before came up from below, and the mines were sealed to keep them down.

Later a wizard stole the great door that closed the mines. It took a couple of years of war, and afterwards the place was forgotten for more than a thousand years.

At last a man named Marlith found the entrance again. The city formed the guilds to train adventurers to explore the depths, and now they go down for gold, glory and rare items. It is said that a prince of devils waits at the very bottom.

# The screen
In the city and in the dungeon the screen is split into windows: the character window, the window with items and spells, the messages, the party and the buttons. Drag a window's title bar to move it, and its edge to resize it.

## The character window
The tabs at the top show different sides of the selected character:
- Look: the character's picture and name.
- Buffers: the character's ten shortcuts (Shift+1-0). Right-click a spell in Spells or a potion/item in the pack and choose Set Buffer to put it on a number. ✕ clears a buffer.
- Misc: details on the item or spell you last asked for Info on.
- Click the portrait on the Stats page to pick another one from all the portraits.
- Stats: the six stats, hits, mana, age, Att/Def, gold, experience and status.
- Resist.: the character's resistance to the eleven kinds of attack and magic.
- Char: race, alignment, days played, kills and deaths, and the current quest.
- Guild: your guilds and levels plus the guild abilities (Thieving, Fighting, Perception and so on).

## Items, spells and companions
- Items: what you wear and what you carry. Equip, Use, Drop and Info act on the selected item.
- Double-click something you wear to take it off. Double-clicking an item in the pack uses it.
- Right-click an item for the same choices plus Give to, which hands it to someone else in the party. Give to is also a button below Info.
- Drag an item from the pack onto another character's name in Party Information to give it away, or onto the General Store to select it in the Identify, Realign & Sell box. Then press Sell, ID or Realign yourself. A cursed item you wear can be dragged onto the Uncurse Items box. Items cannot be handed over during combat.
- Drag a character's name in Party Information onto another's place to change the party order. The first one is the party leader. This cannot be done during combat.
- Spells: your spells. Cast casts the selected one, and Info shows details. Right-click (or the Buffer button) puts it in a buffer; the number in [ ] shows which.
- Companions: your companions, their hits and how strongly they are bound.

## Messages
Everything that happens in fights, in shops and in the dungeon is written in the message window. Scroll up to read older messages.

## The party
Shows everyone in the party with name, hits, mana, status and their combat choice. Switch To moves to the next character, Leave leaves the party, and Options sets what the character does when a fight begins.

## The buttons
- In the city: Help, Manual, Exp (how much experience you are missing), Join (invite a character into the party), Save and Game Options.
- In the dungeon: the selected character's buffers (Shift+1-0), Map, Pickup, Fight, Spell, Open, Stairs, Join, Exit, Game Options and Manual.

# The main menu
- Create a Character: make a new character.
- Load Character: load a character. Once a character is loaded, the menu changes.
- Run: start the game with the loaded character.
- Unload Character: put the character away again.
- Exchange Items: move items between the character and another of your characters, a dead one too.
- Change Password: change the character's password.
- Delete Character: delete the character for good.
- Character List: all your characters.
- Hall of Records: the records, such as the most experienced, the richest and the strongest, and who is best at fighting, magic and thieving.
- Manual: this manual.
- HelpLesson: a short introduction.
- Options: sound, music, display and language (see Settings).
- About: about the game. Exit: quit.

# Settings
Options in the main menu and Game Options in the city and the dungeon open the same window. It has tabs: Sound, Display, Gameplay, Original Bugs and Other (in the main menu also Mordor Data). Click a tab, or switch with Ctrl+Tab and Ctrl+Shift+Tab.

## Sound and music
- No Music, No Sound FX, No Message Sound and No HELP Sound turn kinds of sound off.
- Music Vol. and FX Vol. set the volume.

## Display
- Resolution and Fullscreen.
- Own Pictures (not Mordor II): use the mod's own portraits and item icons instead of the Mordor II ones. Without Mordor II the own pictures are always used.
- Modern UI: parchment windows and wooden buttons, our own pictures of the town buildings, our own dungeon textures (a new theme every third depth) and monster pictures, and the monsters stand as animated figures in the 3D view during combat. Turn off for the original look. On by default.
- Chests in 3D View: chests are also shown as boxes on the dungeon floor. Off by default; the chest is always shown in the chest window.
- Holes in the floor: pits and chutes appear as holes in the 3D view once you have stepped on the square or spotted them with perception (the same as on the automap).
- Touch Controls: large arrow and Fight buttons in the dungeon for phones and tablets. Takes effect the next time you go down.

## The game
- Tavern (Mordor II): turn the tavern with bounties on or off.
- Final Boss (Lord of the Deep): turn the final boss on the deepest level on or off. Turned off, you play as in the original, with no final boss.
- Equipment Counts for Item Stats: bonuses from worn equipment count when an item needs certain stats (such as a tome's Int and Wis 10). In the original only your natural stats count. Off by default.
- Original Bugs: fixes for bugs in the original itself. Each fix is a setting, and all are off by default, so the game plays as the original. Point at a setting to see what it changes.
  - Fix: Monster Defense: in the original a monster's defense does not count when you hit it. Turn this on for harder fights.
  - Fix: Chest Trap Resistance: the original's poison gas and disease spore traps work backwards, so high resistance makes it more likely that you are hit.
  - Fix: Monster Spell Damage: when several monsters attack and one of them casts a spell, the original throws away the damage of the blows before the spell.
  - Fix: Thief's Reach: in the original a thief can never take the item in the first slot of your pack.
  - Fix: Companion Spells: in the original a companion's spell tests the companion's own immunity to magic instead of the monster's.
  - Fix: Companion Stoning: when a companion tries to turn a monster to stone, the original uses the companion's own Constitution instead of the monster's.
  - Fix: Monster Class Odds: when the original picks the kind of monster for a room, the first kind counts twice and the rest get the odds of the kind before them.
  - Fix: Forfeit Quest Hit Points: giving up a quest takes back two hit points too few of the random part for each lost level in the original.
- Language / Sprog: Danish or English.
- Reset Windows: puts the windows in the city and the dungeon back if you have moved them. The classic and the modern look each remember their own window positions, and Reset Windows only resets the look you are using.

## Data
In the main menu's Options you choose where your Mordor 1.1 data is (the game requires it), and whether to fetch pictures from Mordor II. Without Mordor II you get the mod's own portraits and icons.

# Characters
## Stats
Every character has six stats. The race decides how low and how high each stat can be, and the guilds require certain stats before they let you join.
- Strength: how often you hit, and how hard.
- Intelligence: hitting, your mana, and recognising items and monsters.
- Wisdom: hitting, your mana, finding traps, recognising items and monsters, and getting away from a fight unhurt.
- Constitution: hits per level, the chance of being raised, and resisting poison, disease, stoning, aging, paralysis, breath and spells.
- Charisma: whether monsters will join you, how long companions stay, and how hostile monsters are.
- Dexterity: hitting, disarming traps, how fast you open a chest in combat, avoiding theft, getting away unhurt, and surprising monsters.

## Natural stats
Items and spells can raise your stats for a while. Your natural stats, without that kind of help, are what guilds and equipment require, and they decide your largest mana.

## Stat points at creation
Every stat starts five above the race minimum. You get the race's bonus points on top, and you can move points from one stat to another as long as no stat goes below its minimum or above its maximum.

## Hits
Each guild gives a number of hits per level up to a certain level, and a smaller fixed number after that. Constitution above 16 gives extra. You only gain hits when you make a level in the guild where your level is highest. See the guild table under Guilds.

## Att/Def
Attack and Defense are shown in percent. Attack raises your chance to hit, and Defense lowers the monsters' chance. Guild level and equipment raise them.

## Alignment
Good, Neutral and Evil. Some races and guilds only allow certain alignments. Good and evil characters cannot be in the same party. Items have an alignment too (see Equipment).

## Age
Characters age when they rest, are raised, are hit by certain traps and use certain items. A year is 365 days. When a character gets close to the race's maximum age, it can die of old age down in the dungeon.

## Races
{RACES}

## Race resistances and experience
Exp is the race's experience factor: the higher it is, the more experience the race needs per level. The rest is resistance in percent to Fire, Cold, Electrical, Mind, Disease, Poison, Magic, Stone, Paralysis, Drain and Acid.
{RACE_RES}

# Guilds
A guild gives you hits, abilities and spells. You can belong to several guilds and switch between them in Guilds. Your level in each guild is kept.

## Making a level
- When you have enough experience, press Make Level in your guild.
- The guild charges a fee in gold. If you are short on hand, the rest is taken from the bank.
- You only gain new hits if the guild is your highest.
- Exp. Info shows what you are missing.

## Pinned
When you have enough experience for two levels you are pinned: you gain no experience until you make a level.

## Quests
From level 5 the guild may give you a quest: kill a certain monster or bring back a certain item. You cannot make another level until the quest is done. You can only give up a quest with Forfeit Quest when you are pinned, and it costs levels in the guild.

## GuildMaster
The character with the highest level in a guild is its GuildMaster and receives the guild crest. When someone else gets higher, they take over the title.

## Guild requirements
{GUILDS}

## Hits, experience and abilities
AH is hits per level up to level ML, and MH is hits per level after that. Exp is the guild's experience factor, and Quest is how often the guild hands out quests. The last six columns show how well the guild teaches each ability: Thieving, Backstabbing, Critical Hit, Multiple Swings, Fighting and Perception. The numbers are the guild's own weights; a higher number means the ability grows faster.
{GUILD_STATS}

## The abilities
- Thieving: disarming traps and avoiding being robbed.
- Backstabbing: stabbing a monster in the back for extra damage.
- Critical Hit: a blow that kills at once.
- Multiple Swings: more blows per round.
- Fighting: hitting in melee.
- Perception: noticing special squares, secret doors and traps.

# Party
Up to four characters can team up in a party. The party shares the automap, and everyone goes down into the dungeon together.
- Join invites another of your characters. You need to know its password.
- A dead character waiting to be raised can come along too.
- Good and evil characters cannot be in the same party.
- Alt+1-4 picks a character, and N goes to the next one. Switch To does the same.
- Leave leaves the party.
- Options sets what each character does when a fight begins.
- Experience goes to whoever does the damage and makes the kill. Gold is shared evenly among the living.
- When someone in the party completes a quest task, it counts for everyone with the same quest.
- If the active character dies, the next one takes over.

# The City
The city has the same buildings as the original. Alt + the underlined letter opens a building.

## General Store
- BUY: buy equipment. Items others have sold go on the shelf. Numbers like 0 1 1 0 show how many the store has of each alignment.
- Sell: sell items from your pack. The price drops the more the store already has. Potions and scrolls with more charges than a full item are bought a full item's charges at a time.
- ID: pay to identify an item one step further.
- Uncurse: remove a cursed item you are wearing.
- Realign: change an item's alignment. The item must be fully identified.
- Combine: pour the charges of several identical items together.

## Morgue
- Raise: raise a dead character. Your own body costs less and has a better chance. For another character the raise waits until the dead character says yes the next time it is loaded.
- Hire Rescuers: send people down after a named character. You must guess the level exactly and the coordinates within 8 squares. Below level 25 the rescuers do not always come back.
- Grab Body: take a body from the morgue, for example to raise it with a spell.

## Guilds
Join, make levels, switch your active guild and read the guild log. The Library is here too.

## The Library
The guilds' shared reference book on monsters and items, shared by all your characters. You find it under the Library button in Guilds.
- A monster is added when you see a group for what it is (invisible ones only by someone who can see invisible). The better your identifying skill, the more it says: first only the size, then the type, then the stats, and at last abilities, attacks, spells and resistances.
- When you get a monster as a companion, it is added with what you know about the companion. Identify it completely in Confinement and the monster becomes completely known.
- An item is added when it is mostly or completely identified. Completely known also shows curse, spell and abilities.
- The Library remembers how many have been seen or found, who recorded it first, where and when it was last seen, and how many explorers a monster has killed.

## Confinement
Buy, sell, identify and bind companions. Every kind of creature and alignment has its own shelf. You can also change a companion's alignment, but it is risky. If you are short of gold on hand, the rest is taken from the bank.

## Seer
The Seer finds monsters, items and people in the dungeon for a fee. He only reaches down to level 12, and the deeper you ask, the more often he is wrong.

## Bank
Keep gold and items safe. What is in the bank cannot be lost in the dungeon.

## Tavern
The tavern comes from Mordor II. Here you can take bounties: kill a monster, or capture it as a companion and hand it in. It can be turned off under Game Options.

# The Dungeon
## Moving
- Up arrow or W: step forward. Down arrow or S: step back.
- Left/right arrow or A/D: turn.
- Q and E: step sideways.
- Space, Enter or T: use the stairs or take a chute. In combat, T and the Stairs button still work: the monsters get one attack as you leave.
- O: open the chest in front of you.

## Automap
The automap is shared by all your characters. It shows the squares you have walked on and their walls and doors. Of the special squares it only shows pits, stairs, water, quicksand, fog and chutes. The rest has to be worked out by perception. Double-click the small map to open the large one.

Hover the mouse over a square to see what you know about it (for example a pit, anti-magic or stairs). Click a square on the large map to walk there along a known, safe way (Walk here) or to write a note on it. Any key stops the walk, and so do monsters. When the Seer names a place, it is shown as a green ring on the map. The ring goes away when you get there or right-click it.

## Special squares
- Pit: you fall and take damage. Heavy equipment makes the fall worse.
- Chute: you fall one or more levels. Levitating characters may stay up.
- Water and quicksand: if you stay in them you can drown or be sucked under. Heavy equipment makes it worse. Levitate over them with magic.
- Fog: you cannot see, and only the walls you walk into go on the map.
- Teleporter: moves you somewhere else.
- Rotator: turns you so you no longer know which way you face.
- Anti-magic: no spells work.
- Extinguish: all active spell effects vanish.
- Stud: a place where stronger monsters can appear.
- Rock: if you are teleported into rock, you die and are stuck in it.

## Perception
The best in the party keeps watch. Facing a special square you may notice it, and standing on one you may work out what it is. Secret doors can be found when you stand next to them. Perception depends on guild, level and Wisdom.

## Getting lost
Some squares and traps can make you lose track of where you are, which level you are on or which way you face. While you are lost, the automap does not draw.

## Rooms and monsters
The dungeon is divided into rooms. Many rooms have monsters, and some are lairs with a fixed monster. A cleared room fills up again after a while. The more rooms you have emptied on a level, the faster they refill.

# Combat
Combat runs in real time. A round lasts about two seconds, and when the timer runs out a new round starts, even if you do nothing.

## Your choices
- Fight (F): attack the selected monster group.
- Defend (D): defend yourself. It gives 50% more defense.
- Spell: cast a spell.
- Item: use an item.
- Space: stop fighting.
- 1-4, or click a monster (or its group's line): pick a monster group.
- Walk away with the arrow keys to try to flee. Wisdom and Dexterity help you get away without being hit.
- Pause: stops the combat until you press Continue.

## Combat Setting
Under Party Options in the city you can choose what each character does from the start: Nothing, Fight, Defend or a spell that is cast every round.

## Swings and extra swings
Some weapons and guilds give more blows per round. An extra swing only carries on if the previous one killed its target.

## Peaceful monsters
Some monsters are friendly. You can walk on or attack them with F. Big combat spells above level 7 take too long to cast at peaceful monsters. With J you can let a monster that offers to join do so.

## Experience and gold
Experience goes to whoever does the damage and makes the kill. Gold from a fight is shared evenly by everyone in the party.

# Monsters
The dungeon's monsters get stronger the deeper you go. Every monster belongs to a type, such as animals, undead, demons, dragons or humans, and the type matters for which spells work on it.
- Monsters come in groups, and a fight can have up to four groups.
- Lairs have a fixed monster, better treasure and sometimes a unique monster.
- Many monsters are invisible. They are roughly twice as hard to hit.
- Monsters can resist certain kinds of magic and be completely immune to some.
- Until a monster is identified it may go by another name. The name can change as you get to know it better.
- Charisma affects how hostile the monsters are.

## Monster attacks
- Poison and disease: wear you down until they are cured.
- Stoning: you turn to stone. When you are cured, you lose a point of Constitution.
- Aging: makes you up to five years older.
- Paralysis: you cannot act.
- Electric shock, fire, cold and acid: extra damage of that kind.
- Drain: takes levels or experience.
- Breath: hits the whole party.
- Spells: monsters can cast magic just like you.
- Critical hit and backstab: kill outright or deal extra damage.
- Destroy item: destroys something you have.
- Steal item: only takes from what you carry, not what you wear.
- Steal gold: takes gold from you.
Your chance of being robbed depends on your Dexterity and your Thieving ability.

# Magic
Spells come from your guilds. Each spell costs mana, and new spells open up as you make levels. Combat spells hit one or more monster groups. Others heal, raise, protect or help outside combat.
- Your power with a spell depends on your level in the guild you learned it in.
- A monster's resistance to a kind of magic lowers the damage.
- Some spells only work on one kind of creature.
- Charm makes a monster your companion if the spell would have killed it.
- Intelligence and Wisdom decide how much mana you have.

## The schools
Spells are divided into 18 schools: Fire, Cold, Electrical, Mind, Damage, Element, Kill, Charm, Bind, Heal, Movement, Banish, Dispell, Resistant, Visual, Magical, Location and Protection. Each guild learns each school at its own pace, and some schools not at all.

## All spells
Level is the spell's level, Mana its base cost, and Guilds shows which guilds learn it and from which guild level.
{SPELLS}

# Guild spells
Here are each guild's spells, ordered by the guild level at which they become available.
{GUILD_SPELLS}

# Equipment
## Putting items on
You can only use an item if it suits all your guilds, your level, your natural stats and your race. Two-handed weapons need both hands. Many items are bound to one guild.

## One of each kind
Items are divided into classes such as weapon, shield, helmet, armour, gloves, ring and so on. You can only wear one item of each class at a time.

## Item alignment
An item with the same alignment as you works fully. One step away, it works at half strength. With the opposite alignment it works against you, and it can stick like a curse.

## Metals
Weapons and armour come in several metals. From worst to best: bronze, iron, steel, adamantite and mithril.

## The pack and weight
You can carry 39 items in all, and what you wear counts. Gold weighs nothing, but heavy equipment makes you drown more easily and makes falls into pits worse.

## Identification
An item can be identified in four steps, from barely known to completely known. The store charges for each step. Intelligence and Wisdom help you recognise items yourself. Once you know an item completely, you know whether it is cursed.

## Cursed items
A cursed item cannot be taken off. Some put themselves on as soon as you find them. Uncurse in the store removes them.

## Charges
Potions, scrolls, staves and the like have charges. Combine in the store adds charges together.

# Chests and traps
Some monsters leave a box or chest behind. The best trap-finder in the party examines it straight away.
- The traps include poison gas, disease spores, explosions, fire, slime, teleporters, blackout, fear and withering.
- The box shows the trap you think it is, how sure you are and your chance of disarming it. N switches to another character.
- Open opens the chest. If it is magically locked, Charm of Opening can unlock it. Leave leaves it be.
- Chests in anti-magic have no lock.
- Dexterity and Thieving help you disarm, and Wisdom helps you recognise the trap.
- Gold from a chest is shared evenly by everyone in the party.
- A chest nobody opens disappears after a while.

# Death and raising
## When you die in the dungeon
You can be raised by another character, wait for rescue or play another character. Waiting for rescue takes days, and the character ages accordingly. It is quickest near the top of level 1.

## Raising
- In the morgue, with a spell, or with Grab Body and a spell.
- The chance depends on Constitution and age.
- Being raised ages the character, and in the morgue it can cost a point of Constitution. The lower your Constitution, the bigger the risk.

## Complications
The older the character is compared with the race's lifespan, the bigger the risk of complications. Then every stat loses up to five points, the character becomes 15 years older, maximum hits drop, and equipment you no longer have the stats for is taken off.

## Stone and rock
- Turned to stone: only Restore Flesh helps, and it costs a point of Constitution.
- Trapped in rock: only Resurrect can get you out. The morgue and rescuers cannot help.

## The dead character's items
A dead character keeps its items. Use Exchange Items in the main menu to move them to another character.

# Companions
You get companions by charming monsters, buying them in Confinement or letting peaceful monsters join you. Up to four fight alongside you.
- Companions breathe, spit, strike and cast spells for their owner.
- Only one companion per owner casts a spell each round, and it does not strike that round.
- By accident they can hit someone else in the party.
- Binding: the stronger the binding, the smaller the chance a companion leaves you. Bound for Life never leaves. You bind them with magic or in Confinement.
- A companion that joined you of its own free will cannot be bound and will not attack.
- Charisma affects whether monsters will join you and how long they stay.
- Fear can make companions who are not bound for life run away.
- Only the owner can heal their companion.
- Sell or identify companions in Confinement.
- Try to keep the party and companions at six or fewer in all, so fights stay manageable.

# Keys and controller
## In the dungeon
- Arrows or W/A/S/D: move and turn. Q/E: step sideways.
- F: Fight. D: Defend (in combat). Space: stop or stairs.
- O: open chest. P/L: pick up and put down a body.
- N: next character. J: let a monster join you.
- 1-4 or click a monster: pick a monster group in combat. Shift+1-9/0: the selected character's buffers (outside combat also without Shift).
- V (Modern UI): Immersive Dungeon on and off. The 3D view fills the screen and the party stands as cards at the bottom. C: character sheet. B or I: bag. X: Cast / Use. M: big map. Shift+N: previous character. Esc: close the windows or Game Options. Click the selected character's card to open the sheet. Can also be turned on in Options under Display.

## In the city
- Alt + the underlined letter: building or button.
- Alt+1-4: pick character. N: next character.
- F2, F3, F4, F6, F7, F9 or Ctrl+L/S/R/C/G/B/M: tabs.

## Controller
- D-pad or stick: move (in the city: select).
- A: Fight, open chest or stairs. B: stop or back.
- X: cast a spell or use an item. Y: Defend or pick up a body.
- LB/RB: step sideways. LT: next monster group. RT: next character.
- Back/View: large map. Start: Game Options.

# Hints and questions
## Hints
- Many players stay in the Nomad guild until around level 30 before switching.
- Keep Intelligence and Wisdom at 10 or more, so you can learn spells from books.
- Keep levitation up while you explore. It saves you from pits, water and chutes.
- Sell the first items you find, and spend the money identifying the rest.
- Keep a spare character who can fetch the others if the party dies.
- Put a wizard behind fighters who stand in Defend, so the monsters have a hard time reaching it.

## Questions
- Why can't I open the chest? It is magically locked. Use Charm of Opening.
- Why do I hit so rarely? The monster may be invisible, or your Attack is too low for the depth.
- Why did the monster change its name? You got to know it better, and the first name was a guess.
- Why do I get no experience? You are pinned. Make a level in your guild.
- Why won't the guild let me make a level? You lack experience, gold or a finished quest.

# Differences from the original
This version follows the original's rules as closely as possible, but has a few deliberate changes:
- A pause button in combat.
- S steps back, and Q/E step sideways.
- The fixes under Original Bugs in Options (all off by default).
- Equipment Counts for Item Stats under Options (off by default): worn equipment's bonuses count toward items' stat requirements.
- The Lord of the Deep: an extra final boss on level 15. Defeat him and you get a victory screen. The original has no final boss, so he can be turned off under Game Options.
- The tavern from Mordor II.
- Chests disappear after a while.
- Controller support and scaling for large screens.
- The map: hover info, notes, Walk here and the Seer's mark (see Automap).
- Combat Speed under Options (Normal is the original pace).
- The original's control panel (F10) does not exist. The windows can still be moved and resized, and Reset Windows under Game Options puts them back.
"""
