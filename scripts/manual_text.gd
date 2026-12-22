class_name ManualText
## The game's own manual, written in our own words from the rules the game uses.
## Format: "# Topic" starts a topic, "## Section" a subheading, "- " a bullet list.
## Placeholders on their own line are replaced with tables from the player's own Mordor data:
## {RACES}, {RACE_RES}, {GUILDS}, {GUILD_STATS}, {SPELLS} and {GUILD_SPELLS} (see ManualDialog).
## Lines starting with "@key " are only shown with mouse and keyboard, and lines starting with
## "@pad " only in the controller layout (see source()).


## The manual in the current language, with the controls of the current layout.
static func source() -> String:
	return for_layout(DA if Lang.lang() == "da" else EN, UI.pad_ui)


static func for_layout(src: String, pad: bool) -> String:
	var mine := "@pad" if pad else "@key"
	var other := "@key" if pad else "@pad"
	var out := PackedStringArray()
	for ln in src.split("\n"):
		if ln.begins_with(other):
			continue
		out.append(ln.trim_prefix(mine).trim_prefix(" ") if ln.begins_with(mine) else ln)
	return "\n".join(out)


const DA := """
# Kom i gang
Mordor er et rollespil, hvor du bygger karakterer op i byen og sender dem ned i et labyrintisk dyb med 15 niveauer. Jo dybere du kommer, jo farligere bliver monstrene, og jo bedre bliver skattene.

## Din første karakter
- Vælg Opret en karakter i hovedmenuen.
- Vælg race, køn og livssyn (God, Neutral eller Ond).
@key - Vælg et portræt: klik på billedet eller Alle for at se dem alle på én gang, eller bladr med pilene.
@pad - Vælg et portræt med ◀▶ på D-pad.
@key - Fordel dine evnepoint. Auto-knappen ved et laug fordeler dem, så du opfylder laugets krav.
@pad - Fordel dine evnepoint med ◀▶. Vælger du et laug på fanen med laug og trykker A (Auto), fordeles de, så du opfylder laugets krav.
- Giv karakteren et navn og eventuelt en adgangskode.

## Den første tur
- Gå til Laug i byen og meld dig ind i et laug. Uden laug er du Nomade.
@key - Køb udstyr i Butikken, og tag det på under fanebladet Ting.
@pad - Køb udstyr i Butikken, og tag det på under fanen Taske (X i byen).
- Gå til Dybet. Du starter på trappen på niveau 1 og kigger mod nord.
- Hold dig tæt på trappen i starten, og gå op igen, når dine liv er lave.
- Hvil i byen: når du kommer op fra dybet, bliver du helet, men du ældes lidt, jo mere såret du var.

## Gode råd
- Sæt guld i banken, før du går ned. Guld, du bærer, kan gå tabt.
- Identificér ting i butikken, før du bruger dem. En forbandet ting kan ikke tages af igen uden hjælp.
- Spil gerne flere karakterer sammen i en gruppe på op til fire. Alle deler det samme automap.
- Se også emnet Hints og spørgsmål.

# Historien
Under byen Rohin lå engang dværgenes miner i Dejenol. Dværgene gravede dybere og dybere, indtil gulvet i den nederste skakt en dag gav efter. Nedefra kom væsner, ingen havde set før, og minerne blev forseglet for at holde dem nede.

Senere stjal en troldmand den store dør, der lukkede minerne. Det kostede et par års krig, og bagefter gik stedet i glemmebogen i mere end tusind år.

Til sidst fandt en mand ved navn Marlith indgangen igen. Byen dannede laugene for at oplære eventyrere, der kunne udforske dybet, og nu går de derned efter guld, ære og sjældne ting. Det fortælles, at en djævlefyrste venter i det allerdybeste.

# Skærmen
@key I byen og i dybet er skærmen delt i vinduer: karaktervinduet, vinduet med ting og besværgelser, beskederne, gruppen og knapperne. Træk i et vindues titellinje for at flytte det, og i kanten for at ændre størrelsen.
@pad Gruppen står nederst, og knapperne, du kan bruge lige nu, står i højre side eller nederst i vinduet. X i byen og L3 i dybet åbner vinduet med karakter og taske. B lukker det igen.

## Karaktervinduet
@key Fanebladene øverst viser forskellige sider af den valgte karakter:
@pad LB og RB skifter mellem fanerne øverst, og LT og RT skifter karakter:
@key - Udseende: karakterens billede og navn.
@key - Buffere: karakterens ti genveje (Shift+1-0). Højreklik på en besværgelse i Besværgelser eller en eliksir/ting i tasken og vælg Læg på buffer for at lægge den på et tal. ✕ tømmer en buffer.
@pad - Buffere: karakterens ti genveje. Tryk X på en besværgelse under Besværgelser eller en eliksir/ting i Taske for at lægge den på en buffer. R3 tømmer en buffer.
@key - Diverse: oplysninger om den ting eller besværgelse, du sidst bad om Info på.
@key - Klik på portrættet på Evner-siden for at vælge et andet blandt alle portrætterne.
@pad - Karakter: alt om karakteren på én side: evner, Ang/For, laugets evner, modstand, erfaring, drab, opgave og tilstande. 18 (+2) betyder en naturlig evne på 18 og +2 fra det udstyr, du har på, altså 20 i alt. A vælger et andet portræt.
@key - Evner: de seks evner, liv, mana, alder, Ang/For, guld, erfaring og status. 18 (+2) betyder en naturlig evne på 18 og +2 fra det udstyr, du har på, altså 20 i alt.
@key - Modst.: karakterens modstand mod de elleve slags angreb og magi.
@key - Kar.: race, livssyn, dage spillet, drab og dødsfald, og den aktuelle opgave.
@key - Laug: dine laug og niveauer samt laugsevnerne (Tyveri, Kamp, Opfattelse og så videre).

## Ting, besværgelser og ledsagere
@key - Ting: det, du har på, og det, du bærer. Tag på, Brug, Smid og Info virker på den valgte ting.
@key - Dobbeltklik på noget, du har på, for at tage det af. Dobbeltklik på en ting i tasken bruger den.
@key - Højreklik på en ting for de samme valg og Giv til, der giver tingen til en anden i gruppen. Giv til findes også som knap under Info.
@key - Træk en ting fra tasken over på en anden karakters navn i Gruppen for at give den væk, eller over på Butikken for at vælge den i boksen Identificér, skift livssyn og sælg. Derefter trykker du selv Sælg, ID eller Skift livssyn. En forbandet ting, du har på, kan trækkes over i boksen Fjern forbandelser. Under kamp kan man ikke give ting væk.
@key - Træk en karakters navn i Gruppen op eller ned på en andens plads for at ændre gruppens rækkefølge. Den forreste er gruppens fører. Det kan ikke gøres under kamp.
@key - Besværgelser: dine besværgelser. Kast kaster den valgte, og Info viser detaljer. Højreklik (eller knappen Buffer) lægger den på en buffer; tallet i [ ] viser, hvilken.
@pad - Taske: øverst det, du har på (Båret), og derunder det, der kun ligger i tasken. Venstre og højre på D-pad springer mellem de to. A tager en ting på eller af eller bruger den, X lægger den på en buffer, og R3 smider den væk.
@pad - Y giver en ting fra tasken til en anden i gruppen. Under kamp kan man ikke give ting væk.
@pad - Besværgelser: dine besværgelser. A kaster den valgte, og X lægger den på en buffer; tallet i [ ] viser, hvilken.
- Ledsagere: dine ledsagere, deres liv og hvor stærkt de er bundet.

## Beskeder
@key Alt, hvad der sker i kampe, i butikker og i dybet, skrives i beskedvinduet. Rul op for at læse ældre beskeder.
@pad Alt, hvad der sker i kampe, i butikker og i dybet, skrives som beskeder. I dybet ruller højre pind op til de ældre beskeder.

## Gruppen
@key Viser alle i gruppen med navn, liv, mana, status og deres valg i kamp. Skift til skifter til næste karakter, Forlad forlader gruppen, og Indstillinger sætter, hvad karakteren gør, når en kamp begynder.
@pad Alle i gruppen står som kort nederst med navn, liv og mana, og i kamp med deres valg. LT og RT skifter karakter i byen og i dybet. I kamp skifter kun RT.

## Knapperne
@key - I byen: Hjælp, Manual, Erf (hvor meget erfaring du mangler), Tilslut (inviter en karakter i gruppen), Gem og Spilindstillinger.
@key - I dybet: den valgte karakters buffere (Shift+1-0), Kort, Saml op, Kæmp, Besværgelse, Åbn, Trapper, Tilslut, Afslut, Spilindstillinger og Manual.
@pad - I byen: A går ind i en bygning, X åbner karakter og taske, Y åbner Gruppen (Tilslut og Forlad), Menu åbner Spilindstillinger, og B går til hovedmenuen.
@pad - I dybet: se emnet Controller.

# Hovedmenuen
- Opret en karakter: lav en ny karakter.
- Hent karakter: indlæs en karakter. Når en karakter er indlæst, skifter menuen.
- Kør: start spillet med den indlæste karakter.
- Tag karakter ud: læg karakteren væk igen.
- Byt ting: flyt ting mellem karakteren og en anden af dine karakterer, også en død en.
- Skift adgangskode: skift karakterens adgangskode.
- Slet karakter: slet karakteren for altid.
- Karakterliste: alle dine karakterer.
- Rekordhallen: rekorderne, fx den mest erfarne, den rigeste og den stærkeste, og hvem der er bedst til kamp, magi og tyveri.
- Manual: denne manual.
- Hjælp: en kort introduktion.
- Indstillinger: lyd, musik, skærm og sprog (se Indstillinger).
- Om: om spillet. Afslut: luk spillet.

# Indstillinger
@key Indstillinger i hovedmenuen og Spilindstillinger i byen og dybet åbner samme vindue. Det har faner: Lyd, Skærm, Spil, Originalens fejl og Andet (i hovedmenuen også Mordor-data). Klik på en fane, eller skift med Ctrl+Tab og Ctrl+Shift+Tab.
@pad Indstillinger i hovedmenuen og Spilindstillinger i byen og dybet åbner samme vindue. Det har faner: Lyd, Skærm, Spil, Originalens fejl og Andet. Skift fane med LB og RB, og ret en indstilling med ◀▶ eller A.

## Lyd og musik
- Ingen musik, Ingen lydeffekter, Ingen beskedlyd og Ingen hjælpelyd slår lydtyper fra.
- Musik-lydst. og Effekt-lydst. styrer lydstyrken.

## Skærm
- Opløsning og Fuld skærm.
- Egne billeder (ikke Mordor II): brug moddens egne portrætter og ikoner til ting i stedet for Mordor II's. Har du ikke Mordor II, bruges de egne billeder altid.
- Moderne udseende: pergamentvinduer og træknapper, egne billeder af byens bygninger, egne teksturer til dybet (et nyt tema for hver tredje dybde) og egne monsterbilleder, og monstrene står som animerede figurer i 3D-billedet under kamp. Slå fra for originalens udseende. Slået til som standard.
- Kister i 3D-billedet: kister vises også som kasser på gulvet i dybet. Slået fra som standard; kisten ses altid i kistevinduet.
- Huller i gulvet: gruber og skakter ses som huller i 3D-billedet, når du har gået på feltet eller opdaget dem med opfattelse (det samme som på automappet).
- Touch-knapper: store pile- og Kæmp-knapper i dybet til telefon og tablet. Virker fra næste gang, du går ned.

## Spillet
- Kroen (Mordor II): tænd eller sluk for kroen med dusører.
- Slutboss (Dybets Herre): tænd eller sluk for slutbossen på nederste niveau. Slået fra spiller du som i originalen, uden slutboss.
- Udstyr tæller med i tingenes evnekrav: bonusser fra båret udstyr tæller med, når en ting kræver bestemte evner (fx en bogs Intelligens og Visdom 10). I originalen tæller kun dine naturlige evner. Fra som standard.
@key - Originalens fejl: rettelser af fejl i selve originalen. Hver rettelse er en indstilling, og alle er slået fra som standard, så spillet opfører sig som originalen. Hold musen over en indstilling for at se, hvad den ændrer.
@pad - Originalens fejl: rettelser af fejl i selve originalen. Hver rettelse er en indstilling, og alle er slået fra som standard, så spillet opfører sig som originalen. Teksten til højre viser, hvad den valgte rettelse ændrer.
  - Ret: monstrenes forsvar: i originalen tæller monstrenes forsvar ikke, når du rammer dem. Slå det til for sværere kampe.
  - Ret: modstand mod kistefælder: originalens giftgas- og sporefælde virker bagvendt, så høj modstand gør det mere sandsynligt at blive ramt.
  - Ret: skade fra monstres besværgelser: når flere monstre angriber, og et af dem kaster en besværgelse, smider originalen skaden fra slagene før besværgelsen væk.
  - Ret: tyvens rækkevidde: i originalen kan en tyv aldrig tage tingen på den første plads i tasken.
  - Ret: ledsageres besværgelser: i originalen prøves en ledsagers besværgelse mod ledsagerens egen immunitet over for magi i stedet for monstrets.
  - Ret: ledsageres forstening: når en ledsager prøver at forstene et monster, bruger originalen ledsagerens egen udholdenhed i stedet for monstrets.
  - Ret: monsterklassernes chancer: når originalen vælger, hvilken slags monster et rum får, tæller den første slags dobbelt, og resten får chancen fra slagsen før.
  - Ret: liv ved opgivet opgave: en opgivet opgave tager i originalen to liv for lidt tilbage af den tilfældige del for hvert tabt niveau.
- Sprog / Language: dansk eller engelsk.
- Nulstil vinduer: sætter vinduerne i byen og dybet tilbage, hvis du har flyttet dem. Klassisk og moderne udseende husker hver sine vinduespositioner, og Nulstil vinduer nulstiller kun det udseende, du bruger nu.

## Data
I hovedmenuens Indstillinger vælger du, hvor dine Mordor 1.1-data ligger (spillet kræver dem), og om du vil hente billeder fra Mordor II. Uden Mordor II får du moddens egne portrætter og ikoner.

# Karakterer
## Evner
Hver karakter har seks evner. Racen bestemmer, hvor lav og hvor høj hver evne kan være, og laugene kræver visse evner for at lade dig blive medlem.
- Styrke: hvor tit du rammer, og hvor hårdt.
- Intelligens: at ramme, din mana, og at genkende ting og monstre.
- Visdom: at ramme, din mana, at finde fælder, at genkende ting og monstre, og at slippe uskadt væk fra en kamp.
- Udholdenhed: liv pr. niveau, chancen for at blive genoplivet, og modstand mod gift, sygdom, forstening, ældning, lammelse, ånde og besværgelser.
- Karisma: om monstre vil slutte sig til dig, hvor længe ledsagere bliver, og hvor fjendtlige monstre er.
- Smidighed: at ramme, at desarmere fælder, hvor hurtigt du åbner en kiste i kamp, at undgå tyveri, at slippe uskadt væk, og at overraske monstre.

## Naturlige evner
Ting og besværgelser kan hæve dine evner midlertidigt. Det er dine naturlige evner, altså uden den slags hjælp, som laugene og udstyret kræver, og som bestemmer din største mana.

## Evnepoint ved oprettelse
Alle evner starter fem over racens minimum. Du får racens bonuspoint at fordele oven i, og du kan også flytte point fra en evne til en anden, så længe ingen evne går under minimum eller over maksimum.

## Liv
Hvert laug giver et antal liv pr. niveau op til et bestemt niveau, og derefter et mindre, fast antal. En udholdenhed over 16 giver ekstra. Du får kun liv, når du stiger i det laug, hvor dit niveau er højest. Se laugstabellen under Laug.

## Ang/For
Angreb og forsvar står i procent. Angreb øger din chance for at ramme, og forsvar mindsker monstrenes. Laugsniveau og udstyr hæver dem.

## Livssyn
God, Neutral og Ond. Nogle racer og laug tillader kun bestemte livssyn. Gode og onde karakterer kan ikke være i samme gruppe. Udstyr har også et livssyn (se Udstyr).

## Alder
Karakterer ældes, når de hviler, bliver genoplivet, rammes af visse fælder og bruger visse ting. Et år er 365 dage. Når en karakter nærmer sig racens maksimale alder, kan den dø af alderdom nede i dybet.

## Racer
{RACES}

## Racernes modstand og erfaring
Erf er racens erfaringsfaktor: jo højere, jo mere erfaring skal racen bruge pr. niveau. Resten er modstand i procent mod ild, kulde, elektricitet, sind, sygdom, gift, magi, sten, lammelse, dræn og syre.
{RACE_RES}

# Laug
Et laug giver dig liv, laugsevner og besværgelser. Du kan være medlem af flere laug og skifte mellem dem i Laug. Dit niveau i hvert laug bliver gemt.

## At stige i niveau
@key - Når du har nok erfaring, trykker du Stig et niveau i dit laug.
@pad - Når du har nok erfaring, trykker du A (Stig et niveau) i dit laug.
- Lauget tager et gebyr i guld. Mangler du guld på dig, tages resten fra banken.
- Du får kun nye liv, hvis lauget er dit højeste.
@key - Erf. info viser, hvad du mangler.
@pad - X (Erf. info) viser, hvad du mangler.

## Låst fast
Har du erfaring nok til to niveauer, er du låst fast: du får ingen erfaring, før du har steget et niveau.

## Opgaver
Fra niveau 5 kan lauget give dig en opgave: dræb et bestemt monster eller hent en bestemt ting. Du kan ikke stige igen, før opgaven er klaret. Du kan kun opgive en opgave med Opgiv opgave, når du er låst fast, og det koster niveauer i lauget.

## Laugsmester
Den karakter, der har det højeste niveau i et laug, er laugsmester og får laugets mærke. Når en anden kommer højere op, overtager den titlen.

## Laugenes krav
{GUILDS}

## Liv, erfaring og laugsevner
AH er liv pr. niveau op til niveau ML, og MH er liv pr. niveau derefter. Erf er laugets erfaringsfaktor, og Opgave er, hvor ofte lauget giver opgaver. De sidste seks kolonner viser, hvor godt lauget lærer hver laugsevne: Tyveri, Rygstik, Kritisk hug, Flere slag, Kamp og Opfattelse. Tallene er laugets egne vægte; et højere tal betyder, at evnen vokser hurtigere.
{GUILD_STATS}

## Laugsevnerne
- Tyveri: at desarmere fælder og at undgå at blive bestjålet.
- Rygstik: at stikke et monster i ryggen for ekstra skade.
- Kritisk hug: et hug, der dræber med det samme.
- Flere slag: flere slag pr. runde.
- Kamp: at ramme i nærkamp.
- Opfattelse: at opdage særlige felter, hemmelige døre og fælder.

# Gruppe
Op til fire karakterer kan gå sammen i en gruppe. Gruppen deler automap, og alle går ned i dybet sammen.
@key - Tilslut inviterer en anden af dine karakterer. Du skal kende dens adgangskode.
@pad - Tilslut (Y i byen, R3 i dybet) inviterer en anden af dine karakterer. Du skal kende dens adgangskode.
- En død karakter, der venter på at blive genoplivet, kan også komme med.
- Gode og onde karakterer kan ikke være i samme gruppe.
@key - Alt+1-4 vælger en karakter, og N går til den næste. Skift til gør det samme.
@key - Forlad forlader gruppen.
@key - Indstillinger sætter, hvad hver karakter gør, når en kamp begynder.
@pad - LT og RT skifter karakter. I kamp skifter kun RT.
@pad - Forlad (Y i byen, fanen Forlad) tager en karakter ud af gruppen.
@pad - Kampvalg (X i dybet) sætter, hvad hver karakter gør, når en kamp begynder.
- Erfaring går til den, der gør skaden og dræber. Guld deles ligeligt mellem de levende.
- Når én i gruppen klarer en opgave, tæller det for alle, der har den samme opgave.
- Dør den aktive karakter, overtager den næste.

# Byen
@key Byen har de samme bygninger som originalen. Alt+det understregede bogstav åbner en bygning.
@pad Byen har de samme bygninger som originalen. Vælg en bygning med D-pad, og gå ind med A. B går ud igen.

## Butikken
- KØB: køb udstyr. Varer, andre har solgt, kommer på hylden. Tallene som 0 1 1 0 viser, hvor mange butikken har af hvert livssyn.
@pad - Under Køb skifter LT og RT mellem alle varer, våben, rustning, smykker, eliksirer, skriftruller, bøger og andre ting. Venstre og højre springer til næste type eller bogstav, og Y skifter karakter.
- Sælg: sælg ting fra din taske. Prisen falder, jo flere butikken har i forvejen. Drikke og skriftruller med flere ladninger end en fuld ting sælges en hel tings ladninger ad gangen.
- ID: betal for at identificere en ting et trin mere.
- Fjern forbandelse: fjern en forbandet ting, du har på.
- Skift livssyn: skift en tings livssyn. Tingen skal være helt identificeret.
- Saml: læg ladningerne fra flere ens ting sammen.

## Lighuset
- Genopliv: genopliv en død karakter. Din egen krop koster mindre og har bedre chance. For en anden karakter venter genoplivningen, til den døde siger ja næste gang, den logges ind.
- Hyr redningsfolk: send folk ned efter en navngiven karakter. Du skal gætte niveauet præcist og koordinaterne inden for 8 felter. Under niveau 25 kommer redningsfolkene ikke altid tilbage.
- Tag liget: tag et lig med fra lighuset, fx for at genoplive det med en besværgelse.

## Laug
Meld dig ind, stig i niveau, skift aktivt laug og læs laugets log. Her ligger også Biblioteket.

## Biblioteket
@key Laugenes fælles opslagsbog over monstre og ting, delt af alle dine karakterer. Den findes under knappen Bibliotek i Laug.
@pad Laugenes fælles opslagsbog over monstre og ting, delt af alle dine karakterer. Tryk Y i Laug for at åbne den.
- Et monster kommer ind, når I ser en gruppe for hvad den er (usynlige kun for den, der kan se usynlige). Jo bedre jeres identifikationsevne, jo mere står der: først kun størrelsen, så typen, så evner, og til sidst evner, angreb, besværgelser og modstand.
- Får du et monster som ledsager, kommer det ind med det, du ved om ledsageren. Identificér den helt i Fangehullet, så bliver monstret helt kendt.
- En ting kommer ind, når den er næsten eller helt identificeret. Helt kendt viser også forbandelse, besværgelse og evner.
- Biblioteket husker, hvor mange der er set eller fundet, hvem der skrev det ind først, hvor og hvornår det sidst blev set, og hvor mange eventyrere et monster har dræbt.

## Fangehullet
Køb, sælg, identificér og bind ledsagere. Hver slags væsen og livssyn har sin egen hylde. Du kan også ændre en ledsagers livssyn, men det er risikabelt. Mangler du guld på dig, tages resten fra banken.

## Seeren
Seeren finder monstre, ting og personer i dybet mod betaling. Han når kun ned til niveau 12, og jo dybere, jo oftere tager han fejl.

## Bank
Sæt guld og ting i sikkerhed. Det, der står i banken, kan ikke gå tabt i dybet.

## Kroen
Kroen kommer fra Mordor II. Her kan du tage dusører: dræb et monster eller fang det som ledsager og aflever det. Den kan slås fra under Spilindstillinger.

# Dybet
## At bevæge sig
@key - Pil op eller W: gå frem. Pil ned eller S: gå tilbage.
@key - Pil venstre/højre eller A/D: drej.
@key - Q og E: gå til siden.
@key - Mellemrum, Enter eller T: brug trappen eller tag en faldskakt. Under kamp virker T og knappen Trapper stadig: monstrene får ét angreb, når I går.
@key - O: åbn kisten foran dig.
@pad - D-pad op: gå frem. D-pad ned: gå tilbage.
@pad - D-pad venstre/højre: drej.
@pad - LB og RB: gå til siden.
@pad - A: brug trappen, tag en faldskakt eller åbn kisten på feltet.

## Automap
@key Automappet er fælles for alle dine karakterer. Det viser de felter, du har gået på, og dets vægge og døre. Af særlige felter viser det kun grube, trapper, vand, kviksand, tåge og faldskakt. Resten skal opfattelsen regne ud. Dobbeltklik på det lille kort for at åbne det store.
@key
@key Hold musen over et felt for at se, hvad du ved om det (fx hul, antimagi eller trappe). Klik på et felt på det store kort for at gå derhen ad en kendt, sikker vej (Gå hertil) eller skrive en note på feltet. Et tryk på en tast stopper turen, og den stopper også, hvis der kommer monstre. Giver Seeren et bestemt sted, vises det som en grøn ring på kortet. Ringen forsvinder, når du kommer derhen, eller når du højreklikker på den.
@pad Automappet er fælles for alle dine karakterer. Det viser de felter, du har gået på, og dets vægge og døre. Af særlige felter viser det kun grube, trapper, vand, kviksand, tåge og faldskakt. Resten skal opfattelsen regne ud. View åbner og lukker det store kort.
@pad
@pad Skub højre pind til højre eller venstre for at zoome minikortet ind eller ud. Når det er zoomet ind, følger det gruppen. Spillet husker din zoom.
@pad På det store kort skifter LB og RB niveau, LT og RT zoomer, højre pind flytter kortet, venstre pind styrer et sigtekorn, der viser feltets koordinater, og hvad du ved om det (fx hul, antimagi eller trappe), og Y går tilbage til det niveau, du er på. Giver Seeren et bestemt sted, vises det som en grøn ring på kortet. Ringen forsvinder, når du kommer derhen.

## Særlige felter
- Grube: du falder og tager skade. Tungt udstyr gør faldet værre.
- Faldskakt (chute): du falder et eller flere niveauer ned. Svævende karakterer kan blive oppe.
- Vand og kviksand: bliver du stående, kan du drukne eller blive suget ned. Tungt udstyr gør det værre. Svæv over dem med magi.
- Tåge: du kan ikke se noget, og kun de vægge, du går ind i, kommer på kortet.
- Teleporter: flytter dig et andet sted hen.
- Drejeskive: drejer dig, så du ikke ved, hvilken vej du vender.
- Antimagi: ingen besværgelser virker.
- Slukkefelt: alle aktive besværgelseseffekter forsvinder.
- Stud: et sted, hvor stærkere monstre kan dukke op.
- Klippe (rock): bliver du teleporteret ind i klippe, dør du og sidder fast i den.

## Opfattelse
Den bedste i gruppen holder øje. Står du foran et særligt felt, kan du opdage det, og står du på et, kan du regne ud, hvad det er. Hemmelige døre kan findes, når du står ved siden af dem. Opfattelse afhænger af laug, niveau og visdom.

## At fare vild
Visse felter og fælder kan få dig til at miste fornemmelsen af, hvor du er, hvilket niveau du er på, eller hvilken vej du vender. Så længe du er faret vild, tegner automappet ikke.

## Rum og monstre
Dybet er delt i rum. Mange rum har monstre, og nogle er huler med et fast monster. Et ryddet rum fyldes igen efter et stykke tid. Jo flere rum du har tømt på et niveau, jo hurtigere fyldes de igen.

# Kamp
Kampen kører i realtid. En runde varer omkring to sekunder, og når timeren løber ud, begynder en ny runde, også selvom du ikke gør noget.

## Dine valg
@key - Kæmp (F): angrib den valgte monstergruppe.
@key - Forsvar (G): forsvar dig. Det giver 50 % mere forsvar.
@key - Besværgelse: kast en besværgelse.
@key - Ting: brug en ting.
@key - Mellemrum: stop med at kæmpe.
@key - 1-4, eller klik på et monster (eller gruppens linje): vælg monstergruppe.
@key - Gå væk med piletasterne for at forsøge at flygte. Visdom og smidighed hjælper dig væk uden at blive ramt.
@key - Pause: stopper kampen, til du trykker Fortsæt.
@pad - A (Kæmp): angrib den valgte monstergruppe.
@pad - Y (Forsvar): forsvar dig. Det giver 50 % mere forsvar.
@pad - X (Kast / brug): kast en besværgelse eller brug en ting.
@pad - Venstre pind: åbn hjulet med karakterens buffere, og slip pinden på den, du vil bruge.
@pad - B (Ryd ordre): stop med at kæmpe.
@pad - LT: vælg næste monstergruppe. RT: næste karakter.
@pad - Gå væk med D-pad, LB eller RB for at forsøge at flygte. Visdom og smidighed hjælper dig væk uden at blive ramt.

## Kampordre
@key Under Gruppevalg i byen kan du vælge, hvad hver karakter gør fra start: Intet, Kæmp, Forsvar eller en besværgelse, der kastes hver runde. Med controller ligger det samme under X på fanen Kampvalg (◀▶ skifter), også midt i en kamp.
@pad Tryk X i dybet, og vælg fanen Kampvalg. Der vælger du med ◀▶, hvad hver karakter gør fra start: Intet, Kæmp, Forsvar eller en besværgelse, der kastes hver runde. Det kan også ændres midt i en kamp.

## Slag og ekstra slag
Nogle våben og laug giver flere slag pr. runde. Et ekstra slag rammer kun videre, hvis det forrige dræbte sit mål.

## Fredelige monstre
@key Nogle monstre er venlige. Du kan gå videre eller angribe dem med F. Store kampbesværgelser over niveau 7 tager for lang tid at kaste mod fredelige monstre. Med J kan du lade et monster, der tilbyder det, slutte sig til dig.
@pad Nogle monstre er venlige. Du kan gå videre eller angribe dem med A. Store kampbesværgelser over niveau 7 tager for lang tid at kaste mod fredelige monstre. Med R3 kan du lade et monster, der tilbyder det, slutte sig til dig.

## Erfaring og guld
Erfaring går til den, der gør skaden og dræber. Guldet fra en kamp deles ligeligt mellem alle i gruppen.

# Monstre
Dybets monstre bliver stærkere, jo dybere du går. Hvert monster hører til en type, fx dyr, udøde, dæmoner, drager eller mennesker, og typen betyder noget for, hvilke besværgelser der virker på det.
- Monstre kommer i grupper, og en kamp kan have op til fire grupper.
- Huler (lairs) har et fast monster, bedre skatte og nogle gange et enestående monster.
- Mange monstre er usynlige. De er omtrent dobbelt så svære at ramme.
- Monstre kan tåle bestemte slags magi og være helt immune over for noget.
- Indtil et monster er identificeret, kan det have et andet navn. Navnet kan skifte, når du lærer det bedre at kende.
- Karisma påvirker, hvor fjendtlige monstrene er.

## Monstrenes angreb
- Gift og sygdom: tærer på dig, til de bliver helbredt.
- Forstening: du bliver til sten. Når du bliver helbredt, mister du et point udholdenhed.
- Ældning: gør dig op til fem år ældre.
- Lammelse: du kan ikke handle.
- Elektrisk stød, ild, kulde og syre: ekstra skade af den slags.
- Dræn: tager niveauer eller erfaring.
- Ånde: rammer hele gruppen.
- Besværgelser: monstre kan kaste magi ligesom du.
- Kritisk hug og rygstik: dræber eller giver ekstra skade.
- Ødelæg ting: ødelægger noget, du har.
- Stjæl ting: tager kun noget fra det, du bærer, ikke det, du har på.
- Stjæl guld: tager guld fra dig.
Chancen for at blive bestjålet afhænger af din smidighed og din tyveri-evne.

# Magi
Besværgelser kommer fra dine laug. Hver besværgelse koster mana, og nye besværgelser låses op, efterhånden som du stiger i niveau. Kampbesværgelser rammer en eller flere monstergrupper. Andre helbreder, genopliver, beskytter eller hjælper uden for kamp.
- Din styrke med en besværgelse afhænger af dit niveau i det laug, du lærte den i.
- Monstrenes modstand mod en type magi gør skaden mindre.
- Nogle besværgelser virker kun på én slags væsen.
- Charme-besværgelser gør et monster til din ledsager, hvis besværgelsen ville have dræbt det.
- Intelligens og visdom bestemmer, hvor meget mana du har.

## Skolerne
Besværgelserne er delt i 18 skoler: Ild, Kulde, Elektricitet, Sind, Skade, Element, Drab, Charme, Binding, Helbredelse, Bevægelse, Forvisning, Fordrivelse, Modstand, Syn, Magi, Sted og Beskyttelse. Hvert laug lærer hver skole i sit eget tempo, og nogle skoler slet ikke.

## Alle besværgelser
Niveau er besværgelsens niveau, Mana dens grundpris, og Laug viser, hvilke laug der lærer den, og fra hvilket laugsniveau.
{SPELLS}

# Laugenes besværgelser
Her er hvert laugs besværgelser ordnet efter det laugsniveau, hvor de bliver tilgængelige.
{GUILD_SPELLS}

# Udstyr
## At tage ting på
Du kan kun bruge en ting, hvis den passer til alle dine laug, dit niveau, dine naturlige evner og din race. To-håndsvåben kræver begge hænder. Mange ting er bundet til et bestemt laug.

## Én af hver slags
Ting er delt i klasser som våben, skjold, hjelm, rustning, handsker, ring og så videre. Du kan kun have én ting af hver klasse på ad gangen.

## Livssyn på ting
En ting med samme livssyn som dig virker fuldt ud. Er den ét trin væk, virker den halvt. Har den det modsatte livssyn, virker den imod dig, og den kan sætte sig fast som en forbandelse.

## Metaller
Våben og rustning findes i flere metaller. Fra dårligst til bedst: bronze, jern, stål, adamantit og mithril.

## Tasken og vægt
Du kan bære 39 ting i alt, og det, du har på, tæller med. Guld vejer ingenting, men tungt udstyr får dig til at drukne lettere og gør fald i gruber værre.

## Identifikation
En ting kan være identificeret i fire trin, fra næsten ukendt til helt kendt. Butikken tager betaling for hvert trin. Intelligens og visdom hjælper dig med selv at genkende ting. Når du kender en ting helt, ved du, om den er forbandet.

## Forbandede ting
En forbandet ting kan ikke tages af. Nogle tager sig selv på, så snart du finder dem. Fjern forbandelse i butikken fjerner dem.

## Ladninger
Drikke, skriftruller, stave og lignende har ladninger. Saml i butikken lægger ladninger sammen.

# Kister og fælder
Nogle monstre efterlader en kasse eller kiste. Den bedste i gruppen til at finde fælder undersøger den med det samme.
- Fælderne er bl.a. giftgas, sygdomssporer, eksplosion, ild, slim, teleporter, blackout, frygt og visnen.
@key - Feltet viser den fælde, du tror det er, hvor sikker du er, og din chance for at desarmere den. N skifter til en anden karakter.
@pad - Feltet viser den fælde, du tror det er, hvor sikker du er, og din chance for at desarmere den. LT og RT skifter til en anden karakter.
@key - Åbn åbner kisten. Er den låst med magi, kan Åbningsformular låse den op. Forlad lader den stå.
@pad - A åbner kisten. Er den låst med magi, kaster A Åbningsformular, hvis en i gruppen kan den. Gå videre for at lade den stå.
- Kister i antimagi har ingen lås.
- Smidighed og tyveri hjælper med at desarmere, og visdom med at genkende fælden.
- Guld fra kisten deles ligeligt mellem alle i gruppen.
- En kiste, ingen åbner, forsvinder efter et stykke tid.

# Død og genoplivning
## Når du dør i dybet
Du kan blive genoplivet af en anden karakter, vente på redning eller spille med en anden karakter. Venter du på redning, går der dage, og karakteren ældes tilsvarende. Det går hurtigst øverst på niveau 1.

## Genoplivning
- I lighuset, med en besværgelse eller med Tag liget og en besværgelse.
- Chancen afhænger af udholdenhed og alder.
- Genoplivning ælder karakteren, og i lighuset kan den koste et point udholdenhed. Jo lavere udholdenhed, jo større risiko.

## Komplikationer
Jo ældre karakteren er i forhold til racens levetid, jo større risiko er der for komplikationer. Så mister alle evner op til fem point, karakteren bliver 15 år ældre, de maksimale liv falder, og udstyr, du ikke længere har evner til, tages af.

## Sten og klippe
- Forstenet: kun Genskab kød hjælper, og det koster et point udholdenhed.
- Fanget i klippen: kun Genopstandelse kan hente dig ud. Lighuset og redningsfolk kan ikke hjælpe.

## Den dødes ting
En død karakters ting bliver hos den. Brug Byt ting i hovedmenuen for at flytte dem til en anden karakter.

# Ledsagere
Du kan få ledsagere ved at charme monstre, købe dem i Fangehullet eller lade fredelige monstre slutte sig til dig. Du kan have op til fire, der kæmper med.
- Ledsagere ånder, spytter, slår og kaster besværgelser for deres ejer.
- Kun én ledsager pr. ejer kaster en besværgelse hver runde, og den slår ikke samme runde.
- Ved et uheld kan de ramme en anden i gruppen.
- Binding: jo stærkere bundet, jo mindre chance for, at en ledsager forlader dig. En ledsager, der er bundet for livet, forlader dig aldrig. Du binder dem med magi eller i Fangehullet.
- En ledsager, der selv har sluttet sig til dig, kan ikke bindes og angriber ikke.
- Karisma påvirker, om monstre vil slutte sig til dig, og hvor længe de bliver.
- Frygt kan få ledsagere, der ikke er bundet for livet, til at flygte.
- Kun ejeren kan helbrede sin ledsager.
- Slip fri: en bundet ledsager, du slipper fri i dybet, kan vende sig mod dig i stedet for at gå. Onde gør det oftest, og en ledsager med det modsatte livssyn af dit gør det altid. I byen er der ingen risiko.
- Angrib: i dybet kan du angribe din egen ledsager. Den bliver til et fjendtligt monster. En god karakter kan ikke angribe en god ledsager, og midt i en kamp nægter ledsageren, hvis monstrene har det modsatte livssyn af den.
@key - Begge dele gøres i ledsagerens vindue: klik på ledsageren under Ledsagere.
@pad - Begge dele gøres på fanen Ledsagere i karakterarket: X angriber, og R3 slipper fri.
- Sælg eller identificér ledsagere i Fangehullet.
- Hold gerne gruppen og ledsagerne på højst seks i alt, så kampene ikke bliver for uoverskuelige.

@key # Taster og controller
@pad # Controller
@key ## I dybet
@key - Pile eller W/A/S/D: gå og drej. Q/E: gå til siden.
@key - F: Kæmp. G: Forsvar (i kamp). Mellemrum: stop eller trapper.
@key - O: åbn kiste. P/L: saml lig op og læg det fra dig.
@key - N: næste karakter. J: lad et monster slutte sig til dig.
@key - 1-4 eller klik på et monster: vælg monstergruppe i kamp. Shift+1-9/0: den valgte karakters buffere (uden for kamp også uden Shift).
@key - V (Moderne udseende): Immersive dyb til og fra. 3D-billedet fylder skærmen, og gruppen står som kort nederst. C: karakterark. B eller I: taske. X: kast / brug. M: stort kort. Shift+N: forrige karakter. Esc: luk vinduerne eller Spilindstillinger. Klik på den valgte karakters kort åbner arket. Kan også slås til i Indstillinger under Skærm.
@key
@key ## I byen
@key - Alt + det understregede bogstav: bygning eller knap.
@key - Alt+1-4: vælg karakter. N: næste karakter.
@key - F2, F3, F4, F6, F7, F9 eller Ctrl+L/S/R/C/G/B/M: faneblade.
@key
## Controller
- D-pad: gå og drej i dybet, og vælg i byen og i vinduerne. LB/RB: gå til siden i dybet, og skift fane i vinduerne.
- A: Kæmp, åbn kiste eller trapper. B: Ryd ordre i kamp, og luk eller tilbage i vinduerne.
- X: Kast / brug og Kampvalg i dybet, og karakter og taske i byen. Y: Forsvar i kamp, og ellers saml lig op eller læg det fra dig. I byen åbner Y Gruppen.
- Venstre pind: hjulet med den valgte karakters buffere. Højre pind: rul i beskeder og tekst.
- LT: næste monstergruppe i kamp, ellers forrige karakter. RT: næste karakter.
- L3: karakter og taske i dybet. R3: lad en karakter eller et monster slutte sig til.
- View: stort kort. Menu: Spilindstillinger. Tryk Y dér for at afslutte til titelskærmen; I fortsætter samme sted næste gang.

# Hints og spørgsmål
## Hints
- Mange spillere bliver i Nomade-lauget til omkring niveau 30, før de skifter.
- Hold intelligens og visdom på mindst 10, så du kan lære besværgelser fra bøger.
- Hav svæv (levitation) på, når du udforsker. Det redder dig fra gruber, vand og faldskakter.
- Sælg de første ting, du finder, og brug pengene på at identificere resten.
- Hav en ekstra karakter, der kan hente de andre, hvis gruppen dør.
- Sæt en troldmand bag krigere, der står i Forsvar, så monstrene har svært ved at nå den.

## Spørgsmål
- Hvorfor kan jeg ikke åbne kisten? Den er låst med magi. Brug Åbningsformular.
- Hvorfor rammer jeg så sjældent? Monstret kan være usynligt, eller dit angreb er for lavt for dybden.
- Hvorfor skiftede monstret navn? Du har lært det bedre at kende, og det første navn var et gæt.
- Hvorfor får jeg ingen erfaring? Du er låst fast. Stig et niveau i dit laug.
- Hvorfor vil lauget ikke lade mig stige? Du mangler erfaring, guld eller at klare din opgave.

# Forskelle fra originalen
Denne udgave følger originalens regler så tæt som muligt, men har nogle bevidste ændringer:
- En pauseknap i kampen.
@key - S går baglæns, og Q/E går til siden.
- Rettelserne under Originalens fejl i Indstillinger (alle fra som standard).
- Udstyr tæller med i tingenes evnekrav under Indstillinger (fra som standard): udstyrets bonusser tæller med i tingenes evnekrav.
- Dybets Herre: en ekstra slutboss på niveau 15. Besejrer du ham, får du en sejrsskærm. Originalen har ingen slutboss, så han kan slås fra under Spilindstillinger.
- Kroen fra Mordor II.
- Kister forsvinder efter et stykke tid.
- Controller-støtte og skalering til store skærme.
@key - Kortet: hover-info, noter, Gå hertil og Seerens markør (se Automap).
@pad - Kortet: Seerens markør (se Automap).
- Kampfart under Indstillinger (Normal er originalens tempo).
@key - Originalens kontrolpanel (F10) findes ikke. Vinduerne kan stadig flyttes og trækkes større, og Nulstil vinduer under Spilindstillinger sætter dem tilbage.
@pad - Originalens kontrolpanel (F10) findes ikke.
"""

const EN := """
# Getting started
Mordor is a role-playing game where you build up characters in the city and send them down into a maze of 15 levels. The deeper you go, the more dangerous the monsters and the better the treasure.

## Your first character
- Choose Create a Character in the main menu.
- Pick race, sex and alignment (Good, Neutral or Evil).
@key - Pick a portrait: click the picture or All to see them all at once, or step through with the arrows.
@pad - Pick a portrait with ◀▶ on the D-pad.
@key - Spend your stat points. The Auto button next to a guild spends them so you meet that guild's requirements.
@pad - Spend your stat points with ◀▶. Pick a guild on the guilds tab and press A (Auto) to spend them so you meet that guild's requirements.
- Give the character a name and, if you like, a password.

## The first trip
- Go to Guilds in the city and join a guild. Without a guild you are a Nomad.
@key - Buy equipment in the General Store and put it on in the Items tab.
@pad - Buy equipment in the General Store and put it on in the Bag tab (X in the city).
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
@key In the city and in the dungeon the screen is split into windows: the character window, the window with items and spells, the messages, the party and the buttons. Drag a window's title bar to move it, and its edge to resize it.
@pad The party stands at the bottom, and the buttons you can use right now are listed on the right or at the bottom of the window. X in the city and L3 in the dungeon open the window with character and bag. B closes it again.

## The character window
@key The tabs at the top show different sides of the selected character:
@pad LB and RB switch between the tabs at the top, and LT and RT switch character:
@key - Look: the character's picture and name.
@key - Buffers: the character's ten shortcuts (Shift+1-0). Right-click a spell in Spells or a potion/item in the pack and choose Set Buffer to put it on a number. ✕ clears a buffer.
@pad - Buffers: the character's ten shortcuts. Press X on a spell in Spells or a potion/item in Bag to put it in a buffer. R3 clears a buffer.
@key - Misc: details on the item or spell you last asked for Info on.
@key - Click the portrait on the Stats page to pick another one from all the portraits.
@pad - Character: everything about the character on one page: stats, Att/Def, guild abilities, resistances, experience, kills, quest and effects. 18 (+2) means a natural stat of 18 and +2 from the equipment you wear, so 20 in total. A picks another portrait.
@key - Stats: the six stats, hits, mana, age, Att/Def, gold, experience and status. 18 (+2) means a natural stat of 18 and +2 from the equipment you wear, so 20 in total.
@key - Resist.: the character's resistance to the eleven kinds of attack and magic.
@key - Char: race, alignment, days played, kills and deaths, and the current quest.
@key - Guild: your guilds and levels plus the guild abilities (Thieving, Fighting, Perception and so on).

## Items, spells and companions
@key - Items: what you wear and what you carry. Equip, Use, Drop and Info act on the selected item.
@key - Double-click something you wear to take it off. Double-clicking an item in the pack uses it.
@key - Right-click an item for the same choices plus Give to, which hands it to someone else in the party. Give to is also a button below Info.
@key - Drag an item from the pack onto another character's name in Party Information to give it away, or onto the General Store to select it in the Identify, Realign & Sell box. Then press Sell, ID or Realign yourself. A cursed item you wear can be dragged onto the Uncurse Items box. Items cannot be handed over during combat.
@key - Drag a character's name in Party Information onto another's place to change the party order. The first one is the party leader. This cannot be done during combat.
@key - Spells: your spells. Cast casts the selected one, and Info shows details. Right-click (or the Buffer button) puts it in a buffer; the number in [ ] shows which.
@pad - Bag: what you wear is at the top (Worn), and what is only in the bag is below. Left and right on the D-pad jump between the two. A puts an item on, takes it off or uses it, X puts it in a buffer, and R3 drops it.
@pad - Y gives an item from the bag to someone else in the party. Items cannot be handed over during combat.
@pad - Spells: your spells. A casts the selected one, and X puts it in a buffer; the number in [ ] shows which.
- Companions: your companions, their hits and how strongly they are bound.

## Messages
@key Everything that happens in fights, in shops and in the dungeon is written in the message window. Scroll up to read older messages.
@pad Everything that happens in fights, in shops and in the dungeon is written as messages. In the dungeon the right stick scrolls up to older messages.

## The party
@key Shows everyone in the party with name, hits, mana, status and their combat choice. Switch To moves to the next character, Leave leaves the party, and Options sets what the character does when a fight begins.
@pad Everyone in the party stands as a card at the bottom with name, hits and mana, and in combat with their choice. LT and RT switch character in the city and in the dungeon. In combat only RT does.

## The buttons
@key - In the city: Help, Manual, Exp (how much experience you are missing), Join (invite a character into the party), Save and Game Options.
@key - In the dungeon: the selected character's buffers (Shift+1-0), Map, Pickup, Fight, Spell, Open, Stairs, Join, Exit, Game Options and Manual.
@pad - In the city: A enters a building, X opens character and bag, Y opens Party (Join and Leave), Menu opens Game Options, and B goes to the main menu.
@pad - In the dungeon: see the topic Controller.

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
@key Options in the main menu and Game Options in the city and the dungeon open the same window. It has tabs: Sound, Display, Gameplay, Original Bugs and Other (in the main menu also Mordor Data). Click a tab, or switch with Ctrl+Tab and Ctrl+Shift+Tab.
@pad Options in the main menu and Game Options in the city and the dungeon open the same window. It has tabs: Sound, Display, Gameplay, Original Bugs and Other. Switch tab with LB and RB, and change a setting with ◀▶ or A.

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
@key - Original Bugs: fixes for bugs in the original itself. Each fix is a setting, and all are off by default, so the game plays as the original. Point at a setting to see what it changes.
@pad - Original Bugs: fixes for bugs in the original itself. Each fix is a setting, and all are off by default, so the game plays as the original. The text on the right shows what the selected fix changes.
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
@key - When you have enough experience, press Make Level in your guild.
@pad - When you have enough experience, press A (Make Level) in your guild.
- The guild charges a fee in gold. If you are short on hand, the rest is taken from the bank.
- You only gain new hits if the guild is your highest.
@key - Exp. Info shows what you are missing.
@pad - X (Exp. Info) shows what you are missing.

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
@key - Join invites another of your characters. You need to know its password.
@pad - Join (Y in the city, R3 in the dungeon) invites another of your characters. You must know its password.
- A dead character waiting to be raised can come along too.
- Good and evil characters cannot be in the same party.
@key - Alt+1-4 picks a character, and N goes to the next one. Switch To does the same.
@key - Leave leaves the party.
@key - Options sets what each character does when a fight begins.
@pad - LT and RT switch character. In combat only RT does.
@pad - Leave (Y in the city, the Leave tab) takes a character out of the party.
@pad - Combat Setting (X in the dungeon) sets what each character does when a fight begins.
- Experience goes to whoever does the damage and makes the kill. Gold is shared evenly among the living.
- When someone in the party completes a quest task, it counts for everyone with the same quest.
- If the active character dies, the next one takes over.

# The City
@key The city has the same buildings as the original. Alt + the underlined letter opens a building.
@pad The city has the same buildings as the original. Pick a building with the D-pad and enter with A. B leaves again.

## General Store
- BUY: buy equipment. Items others have sold go on the shelf. Numbers like 0 1 1 0 show how many the store has of each alignment.
@pad - Under Buy, LT and RT switch between all items, weapons, armor, jewelry, potions, scrolls, books and other items. Left and right jump to the next type or letter, and Y switches character.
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
@key The guilds' shared reference book on monsters and items, shared by all your characters. You find it under the Library button in Guilds.
@pad The guilds' shared reference book of monsters and items, common to all your characters. Press Y in Guilds to open it.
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
@key - Up arrow or W: step forward. Down arrow or S: step back.
@key - Left/right arrow or A/D: turn.
@key - Q and E: step sideways.
@key - Space, Enter or T: use the stairs or take a chute. In combat, T and the Stairs button still work: the monsters get one attack as you leave.
@key - O: open the chest in front of you.
@pad - D-pad up: step forward. D-pad down: step back.
@pad - D-pad left/right: turn.
@pad - LB and RB: step sideways.
@pad - A: use the stairs, take a chute or open the chest on the square.

## Automap
@key The automap is shared by all your characters. It shows the squares you have walked on and their walls and doors. Of the special squares it only shows pits, stairs, water, quicksand, fog and chutes. The rest has to be worked out by perception. Double-click the small map to open the large one.
@key
@key Hover the mouse over a square to see what you know about it (for example a pit, anti-magic or stairs). Click a square on the large map to walk there along a known, safe way (Walk here) or to write a note on it. Any key stops the walk, and so do monsters. When the Seer names a place, it is shown as a green ring on the map. The ring goes away when you get there or right-click it.
@pad The automap is shared by all your characters. It shows the squares you have walked on and their walls and doors. Of the special squares it only shows pits, stairs, water, quicksand, fog and chutes. The rest has to be worked out by perception. View opens and closes the large map.
@pad
@pad Push the right stick to the right or left to zoom the minimap in or out. Zoomed in, it follows the party. The game remembers the zoom.
@pad On the large map, LB and RB change level, LT and RT zoom, the right stick moves the map, the left stick moves a crosshair that shows the coordinates of a square and what you know about it (a pit, anti-magic or stairs, for example), and Y goes back to the level you are on. When the Seer names a place, it is shown as a green ring on the map. The ring goes away when you get there.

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
@key - Fight (F): attack the selected monster group.
@key - Defend (G): defend yourself. It gives 50% more defense.
@key - Spell: cast a spell.
@key - Item: use an item.
@key - Space: stop fighting.
@key - 1-4, or click a monster (or its group's line): pick a monster group.
@key - Walk away with the arrow keys to try to flee. Wisdom and Dexterity help you get away without being hit.
@key - Pause: stops the combat until you press Continue.
@pad - A (Fight): attack the selected monster group.
@pad - Y (Defend): defend yourself. It gives 50% more defense.
@pad - X (Cast / Use): cast a spell or use an item.
@pad - Left stick: open the wheel with the character's buffers, and let go of the stick on the one you want to use.
@pad - B (Clear order): stop fighting.
@pad - LT: pick the next monster group. RT: next character.
@pad - Walk away with the D-pad, LB or RB to try to flee. Wisdom and Dexterity help you get away without being hit.

## Combat Setting
@key Under Party Options in the city you can choose what each character does from the start: Nothing, Fight, Defend or a spell that is cast every round. With a controller the same choice is under X on the Combat Setting tab (◀▶ changes it), also in the middle of a fight.
@pad Press X in the dungeon and pick the Combat Setting tab. There ◀▶ sets what each character does from the start: Nothing, Fight, Defend or a spell that is cast every round. It can also be changed in the middle of a fight.

## Swings and extra swings
Some weapons and guilds give more blows per round. An extra swing only carries on if the previous one killed its target.

## Peaceful monsters
@key Some monsters are friendly. You can walk on or attack them with F. Big combat spells above level 7 take too long to cast at peaceful monsters. With J you can let a monster that offers to join do so.
@pad Some monsters are friendly. You can walk on or attack them with A. Big combat spells above level 7 take too long to cast at peaceful monsters. With R3 you can let a monster that offers to join do so.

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
@key - The box shows the trap you think it is, how sure you are and your chance of disarming it. N switches to another character.
@pad - The box shows the trap you think it is, how sure you are and your chance of disarming it. LT and RT switch to another character.
@key - Open opens the chest. If it is magically locked, Charm of Opening can unlock it. Leave leaves it be.
@pad - A opens the chest. If it is magically locked, A casts Charm of Opening if someone in the party can. Walk on to leave it be.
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
- Release: a bound companion you release in the dungeon may turn on you instead of leaving. Evil ones do it most often, and one with the opposite alignment of yours always does. In town there is no risk.
- Attack: in the dungeon you can attack your own companion. It becomes a hostile monster. A good character cannot attack a good companion, and in a fight the companion refuses if the monsters have the opposite alignment of its own.
@key - Both are in the companion's window: click the companion under Companions.
@pad - Both are on the Companions tab of the character sheet: X attacks and R3 releases.
- Sell or identify companions in Confinement.
- Try to keep the party and companions at six or fewer in all, so fights stay manageable.

@key # Keys and controller
@pad # Controller
@key ## In the dungeon
@key - Arrows or W/A/S/D: move and turn. Q/E: step sideways.
@key - F: Fight. G: Defend (in combat). Space: stop or stairs.
@key - O: open chest. P/L: pick up and put down a body.
@key - N: next character. J: let a monster join you.
@key - 1-4 or click a monster: pick a monster group in combat. Shift+1-9/0: the selected character's buffers (outside combat also without Shift).
@key - V (Modern UI): Immersive Dungeon on and off. The 3D view fills the screen and the party stands as cards at the bottom. C: character sheet. B or I: bag. X: Cast / Use. M: big map. Shift+N: previous character. Esc: close the windows or Game Options. Click the selected character's card to open the sheet. Can also be turned on in Options under Display.
@key
@key ## In the city
@key - Alt + the underlined letter: building or button.
@key - Alt+1-4: pick character. N: next character.
@key - F2, F3, F4, F6, F7, F9 or Ctrl+L/S/R/C/G/B/M: tabs.
@key
## Controller
- D-pad: move and turn in the dungeon, and select in the city and in windows. LB/RB: step sideways in the dungeon, and switch tab in windows.
- A: Fight, open chest or stairs. B: Clear order in combat, and close or back in windows.
- X: Cast / Use and Combat Setting in the dungeon, and character and bag in the city. Y: Defend in combat, and otherwise pick up or put down a body. In the city Y opens Party.
- Left stick: the wheel with the selected character's buffers. Right stick: scroll messages and text.
- LT: next monster group in combat, otherwise previous character. RT: next character.
- L3: character and bag in the dungeon. R3: let a character or a monster join.
- View: large map. Menu: Game Options. Press Y there to exit to the main menu; you continue from the same place next time.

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
@key - S steps back, and Q/E step sideways.
- The fixes under Original Bugs in Options (all off by default).
- Equipment Counts for Item Stats under Options (off by default): worn equipment's bonuses count toward items' stat requirements.
- The Lord of the Deep: an extra final boss on level 15. Defeat him and you get a victory screen. The original has no final boss, so he can be turned off under Game Options.
- The tavern from Mordor II.
- Chests disappear after a while.
- Controller support and scaling for large screens.
@key - The map: hover info, notes, Walk here and the Seer's mark (see Automap).
@pad - The map: the Seer's mark (see Automap).
- Combat Speed under Options (Normal is the original pace).
@key - The original's control panel (F10) does not exist. The windows can still be moved and resized, and Reset Windows under Game Options puts them back.
@pad - The original's control panel (F10) does not exist.
"""
