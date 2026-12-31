# Integritetspolicy

Senast uppdaterad: 31 december 2026

Keep: Family Budget (”appen”) är en app för iPhone där du håller koll på utgifter och inkomster, gjord av Vyacheslav Pogorelskiy (”jag”). Den här policyn förklarar vad som händer med dina uppgifter när du använder appen.

## I korthet

- Dina ekonomiska uppgifter stannar på din enhet eller i din egen iCloud. Jag driver ingen server som samlar in dem, och jag kan inte se dem.
- Du behöver inget konto för appen.
- Appen har inga annonser och spårar dig inte.
- Användningsstatistik och kraschrapporter är valfria. De är avstängda tills du godkänner, och du kan stänga av dem när som helst.

## Dina ekonomiska uppgifter

Transaktioner, konton, kategorier, budgetar och allt annat du anger sparas på din enhet. Om du säkerhetskopierar din enhet, till exempel till iCloud, kan säkerhetskopian innehålla dem. Apple sköter den säkerhetskopian.

Innan dina uppgifter ersätts, till exempel när du öppnar ett annat utrymme, sparar appen en kopia på din enhet i 30 dagar. Om appen behövde reparera en skadad fil kan en säkerhetskopia av den gamla filen ligga kvar på din enhet tills du raderar appen.

Du kan när som helst exportera dina transaktioner till en fil. Vad som händer med den filen bestämmer du.

### iCloud och delning

Ett utrymme är filen som innehåller dina ekonomiska uppgifter. Om du delar det lägger appen det i din egen iCloud Drive eller på en annan plats du väljer. I iCloud Drive lagrar och synkroniserar Apple det enligt [Apples integritetspolicy](https://www.apple.com/legal/privacy/).

Alla du bjuder in kan se och ändra allt i utrymmet. De kan också behålla en kopia. Om du lämnar ett utrymme som du äger behåller de du har bjudit in sin åtkomst tills du slutar dela filen i appen Filer.

### Radera dina uppgifter

- **Inställningar › Radera data** raderar dina transaktioner, konton, kategorier och favoriter från enheten, tillsammans med 30-dagarskopiorna. En fil i iCloud Drive raderas inte: radera den i appen Filer.
- **Att radera appen** tar bort allt den har sparat på enheten. Filer i iCloud Drive och säkerhetskopior av enheten finns kvar tills du raderar dem.

## Behörigheter

Appen ber bara om en behörighet för den funktion som behöver den. Du kan ändra dina svar i appen Inställningar på din iPhone.

- **Mikrofon och taligenkänning:** för att lägga till en transaktion med rösten. Talet känns igen på din enhet när den stöder ditt språk. Annars tar Apple emot inspelningen och omvandlar den till text. På Android kan telefonens tjänst för taligenkänning, till exempel Googles, ta emot inspelningen. Appen sparar inte inspelningen.
- **Face ID:** för att låsa upp appen, om du slår på Applås. Apple kontrollerar ditt ansikte; appen får bara veta om det matchade. På Android kontrollerar din telefon ditt fingeravtryck, ditt ansikte eller skärmlåset; appen får bara veta om det matchade.
- **Notiser:** för att berätta om sparade utkast och påminna dig om återkommande betalningar. De skapas på din enhet.

Två funktioner till fungerar tillsammans med andra delar av din iPhone:

- **Siri:** när du lägger till en transaktion med Siri behandlar Apple din förfrågan.
- **Apple Pay:** om du ställer in det skickar appen Genvägar beloppet, butiken och kortets namn för varje betalning i butik till appen. Appen sparar dem på din enhet som ett utkast. Om du bekräftar utkastet blir det en del av ditt utrymme.

## Andra tjänster

Dessa beror inte på vad du väljer om användningsstatistik.

- **Växelkurser:** appen hämtar dem från [ExchangeRate-API](https://www.exchangerate-api.com), oftast en gång om dagen och när du ändrar din standardvaluta. Förfrågan innehåller koden för din standardvaluta, till exempel EUR. Som vid alla förfrågningar över internet kan leverantören se din IP-adress. Leverantören får inga av dina ekonomiska uppgifter.
- **Dricks:** om du ger dricks hanterar Apple betalningen enligt sin egen integritetspolicy. Jag får inte ditt namn eller dina betalningsuppgifter.
- **Apples egna kraschrapporter:** om du i appen Inställningar på din iPhone har godkänt att analysdata delas med apputvecklare kan Apple skicka kraschrapporter och användningssiffror för appen till mig. Du kan stänga av det där. På Android kan Google Play visa mig kraschrapporter för appen om du har godkänt att användnings- och diagnostikdata delas med Google. Du kan stänga av det i telefonens inställningar.

Om du mejlar mig får jag din adress och det du skriver. Appen fyller i sin version, din iOS-version och din enhetsmodell, som du kan radera innan du skickar. Jag använder det bara för att svara dig, och jag raderar det när du ber om det.

## Användningsstatistik och kraschrapporter

När du öppnar appen första gången frågar den om du vill dela användningsstatistik och kraschrapporter. Ingenting skickas om du inte väljer **Dela**. Appen fungerar likadant oavsett vad du väljer.

De visar mig vilka funktioner folk använder och var det blir fel i appen. För detta använder jag två tjänster från Google, Firebase Analytics och Firebase Crashlytics.

**Det här skickas om du godkänner:**

- skärmarna du öppnar och funktionerna du använder;
- fel och krascher: typen av fel och var i appen det inträffade;
- din enhetsmodell, iOS- eller Android-version, appversion, språk och typ av nätverksanslutning;
- en ungefärlig plats, till exempel din stad, som Google räknar ut från din IP-adress. Appen använder inte enhetens plats;
- om du ger dricks: vilken dricks, hur många och om köpet lyckades. Googles egen köpspårning kan lägga till priset;
- slumpmässiga ID:n som Firebase skapar för den här installationen av appen. De delas inte med andra appar och innehåller inte ditt namn.

**Det här skickas aldrig:** beloppen och beskrivningarna för dina transaktioner, namnen på dina konton, kategorier, taggar och utrymmen, eller filen med dina uppgifter.

Appen använder inte reklam-ID:t. Uppgifterna säljs inte, används inte för reklam och kombineras inte med uppgifter från andra företag för att spåra dig.

**Vem som behandlar dem:** Google, för min räkning och enligt sina villkor för databehandling, som kräver att Google skyddar uppgifterna. Google kan behandla dem utanför ditt land, även i USA. Se [Integritet och säkerhet i Firebase](https://firebase.google.com/support/privacy) och [Googles integritetspolicy](https://policies.google.com/privacy).

**Hur länge de sparas:** uppgifter om hur appen har använts i 2 månader, kraschrapporter i 90 dagar. Därefter raderar Google dem, och bara summor som inte kan spåras till en enhet finns kvar.

**Rättslig grund:** ditt samtycke (i EES och Storbritannien enligt artikel 6.1 a i dataskyddsförordningen, GDPR).

**Så avbryter du:** stäng av **Dela användningsstatistik** under Inställningar › Om. Sändningen slutar direkt, appen återställer sitt statistik-ID, och kraschrapporter som inte har skickats än raderas. Det som skickades tidigare sparas under de perioder som anges ovan.

## Dina rättigheter

Beroende på var du bor kan du begära att få se, rätta eller radera de personuppgifter jag har om dig, invända mot att de används eller klaga hos din dataskyddsmyndighet. Skriv till adressen nedan.

Jag har ingen åtkomst till dina ekonomiska uppgifter, så du hanterar dem själv i appen. Användningsstatistik och kraschrapporter innehåller inte ditt namn, så jag kan oftast inte avgöra vilka som är dina.

## Barn

Appen riktar sig inte till barn, och jag samlar inte medvetet in personuppgifter från dem.

## Ändringar

Om den här policyn ändras visas den nya versionen här med ett nytt datum.

## Kontakt

Vyacheslav Pogorelskiy, [support.keepapp@gmail.com](mailto:support.keepapp@gmail.com)
