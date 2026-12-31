# Personvernregler

Sist oppdatert: 31. desember 2026

Keep: Family Budget («appen») er en app for iPhone der du holder oversikt over utgifter og inntekter, laget av Vyacheslav Pogorelskiy («jeg»). Disse personvernreglene forklarer hva som skjer med dataene dine når du bruker appen.

## Kort fortalt

- De økonomiske dataene dine blir værende på enheten din eller i din egen iCloud. Jeg driver ingen server som samler dem inn, og jeg kan ikke se dem.
- Du trenger ingen konto for appen.
- Appen har ingen reklame og sporer deg ikke.
- Bruksstatistikk og krasjrapporter er valgfrie. De er slått av til du samtykker, og du kan slå dem av når som helst.

## De økonomiske dataene dine

Transaksjoner, kontoer, kategorier, budsjetter og alt annet du legger inn, lagres på enheten din. Hvis du sikkerhetskopierer enheten, for eksempel til iCloud, kan sikkerhetskopien inneholde dem. Apple håndterer den sikkerhetskopien.

Før dataene dine erstattes, for eksempel når du åpner et annet område, beholder appen en kopi på enheten din i 30 dager. Hvis appen måtte reparere en skadet fil, kan en sikkerhetskopi av den gamle filen bli liggende på enheten din til du sletter appen.

Du kan eksportere transaksjonene dine til en fil når som helst. Hva som skjer med den filen, bestemmer du.

### iCloud og deling

Et område er filen som inneholder de økonomiske dataene dine. Hvis du deler det, legger appen det i din egen iCloud Drive eller et annet sted du velger. I iCloud Drive lagrer og synkroniserer Apple det i henhold til [Apples personvernregler](https://www.apple.com/legal/privacy/).

Alle du inviterer, kan se og endre alt i området. De kan også beholde en kopi. Hvis du forlater et område du eier, beholder de du inviterte tilgangen sin til du slutter å dele filen i Filer-appen.

### Slette dataene dine

- **Innstillinger › Slett data** sletter transaksjonene, kontoene, kategoriene og favorittene dine fra enheten, sammen med 30-dagerskopiene. En fil i iCloud Drive slettes ikke: slett den i Filer-appen.
- **Å slette appen** fjerner alt den har lagret på enheten. Filer i iCloud Drive og sikkerhetskopier av enheten blir værende til du sletter dem.

## Tillatelser

Appen ber bare om en tillatelse for funksjonen som trenger den. Du kan endre svarene dine i Innstillinger-appen på iPhonen.

- **Mikrofon og talegjenkjenning:** for å legge til en transaksjon med stemmen. Talen gjenkjennes på enheten din når den støtter språket ditt. Ellers mottar Apple opptaket og gjør det om til tekst. På Android kan telefonens tjeneste for talegjenkjenning, for eksempel Googles, motta opptaket. Appen lagrer ikke opptaket.
- **Face ID:** for å låse opp appen hvis du slår på Applås. Apple kontrollerer ansiktet ditt; appen får bare vite om det stemte. På Android kontrollerer telefonen fingeravtrykket ditt, ansiktet ditt eller skjermlåsen; appen får bare vite om det stemte.
- **Varslinger:** for å gi deg beskjed om lagrede utkast og minne deg på gjentakende betalinger. De lages på enheten din.

To funksjoner til virker sammen med andre deler av iPhonen din:

- **Siri:** når du legger til en transaksjon med Siri, behandler Apple forespørselen din.
- **Apple Pay:** hvis du konfigurerer det, sender Snarveier-appen beløpet, butikken og kortets navn for hver betaling i butikk til appen. Appen lagrer dem på enheten din som et utkast. Hvis du bekrefter utkastet, blir det en del av området ditt.

## Andre tjenester

Disse avhenger ikke av hva du velger for bruksstatistikk.

- **Valutakurser:** appen laster dem ned fra [ExchangeRate-API](https://www.exchangerate-api.com), vanligvis én gang om dagen og når du endrer standardvalutaen din. Forespørselen inneholder koden for standardvalutaen din, for eksempel EUR. Som ved alle forespørsler over internett kan leverandøren se IP-adressen din. Leverandøren mottar ingen av de økonomiske dataene dine.
- **Tips:** hvis du gir tips, håndterer Apple betalingen i henhold til sine egne personvernregler. Jeg mottar ikke navnet ditt eller betalingsopplysningene dine.
- **Apples egne krasjrapporter:** hvis du i Innstillinger-appen på iPhonen har samtykket i å dele analysedata med apputviklere, kan Apple sende meg krasjrapporter og brukstall for appen. Du kan slå dette av der. På Android kan Google Play vise meg krasjrapporter for appen hvis du har samtykket i å dele bruks- og diagnostikkdata med Google. Du kan slå dette av i telefonens innstillinger.

Hvis du sender meg e-post, mottar jeg adressen din og det du skriver. Appen fyller inn sin versjon, iOS-versjonen din og enhetsmodellen din, som du kan slette før du sender. Jeg bruker dette bare til å svare deg, og jeg sletter det når du ber om det.

## Bruksstatistikk og krasjrapporter

Når du åpner appen for første gang, spør den om du vil dele bruksstatistikk og krasjrapporter. Ingenting sendes med mindre du velger **Del**. Appen fungerer likt uansett.

De viser meg hvilke funksjoner folk bruker, og hvor appen svikter. Til dette bruker jeg to tjenester fra Google, Firebase Analytics og Firebase Crashlytics.

**Dette sendes hvis du samtykker:**

- skjermene du åpner og funksjonene du bruker;
- feil og krasj: typen feil og hvor i appen den oppstod;
- enhetsmodellen din, iOS- eller Android-versjonen, appversjonen, språket og typen nettverkstilkobling;
- en omtrentlig posisjon, for eksempel byen din, som Google beregner ut fra IP-adressen din. Appen bruker ikke posisjonen til enheten din;
- hvis du gir tips: hvilket tips, hvor mange og om kjøpet gikk gjennom. Googles egen kjøpssporing kan legge til prisen;
- tilfeldige ID-er som Firebase lager for denne installasjonen av appen. De deles ikke med andre apper og inneholder ikke navnet ditt.

**Dette sendes aldri:** beløpene og beskrivelsene av transaksjonene dine, navnene på kontoene, kategoriene, taggene og områdene dine, eller filen med dataene dine.

Appen bruker ikke reklame-ID-en. Dataene selges ikke, brukes ikke til reklame og kombineres ikke med data fra andre selskaper for å spore deg.

**Hvem som behandler dem:** Google, på mine vegne og i henhold til sine databehandlervilkår, som krever at Google beskytter dataene. Google kan behandle dem utenfor landet ditt, også i USA. Se [Personvern og sikkerhet i Firebase](https://firebase.google.com/support/privacy) og [Googles personvernregler](https://policies.google.com/privacy).

**Hvor lenge de lagres:** registreringer av hvordan appen ble brukt i 2 måneder, krasjrapporter i 90 dager. Deretter sletter Google dem, og bare totaltall som ikke kan spores tilbake til en enhet, blir igjen.

**Behandlingsgrunnlag:** samtykket ditt (i EØS og Storbritannia etter personvernforordningen (GDPR) artikkel 6 nr. 1 bokstav a).

**Slik stopper du:** slå av **Del bruksstatistikk** under Innstillinger › Om. Sendingen stopper med en gang, appen tilbakestiller statistikk-ID-en sin, og krasjrapporter som ikke er sendt ennå, slettes. Det som ble sendt tidligere, beholdes i periodene ovenfor.

## Rettighetene dine

Avhengig av hvor du bor, kan du be om å få se, rette eller slette personopplysningene jeg har om deg, protestere mot bruken av dem eller klage til datatilsynsmyndigheten din. Skriv til adressen nedenfor.

Jeg har ikke tilgang til de økonomiske dataene dine, så du administrerer dem selv i appen. Bruksstatistikk og krasjrapporter inneholder ikke navnet ditt, så jeg kan vanligvis ikke se hvilke som er dine.

## Barn

Appen er ikke rettet mot barn, og jeg samler ikke bevisst inn personopplysninger fra dem.

## Endringer

Hvis disse personvernreglene endres, vises den nye versjonen her med en ny dato.

## Kontakt

Vyacheslav Pogorelskiy, [support.keepapp@gmail.com](mailto:support.keepapp@gmail.com)
