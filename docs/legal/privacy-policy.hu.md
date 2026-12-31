# Adatvédelmi szabályzat

Utolsó frissítés: 2026. december 31.

A Keep: Family Budget („az alkalmazás”) egy iPhone-ra készült kiadás- és bevételkövető alkalmazás, amelyet Vyacheslav Pogorelskiy („én”) készített. Ez a szabályzat elmagyarázza, mi történik az adataiddal, amikor az alkalmazást használod.

## Röviden

- A pénzügyi adataid az eszközödön vagy a saját iCloudodban maradnak. Nem üzemeltetek olyan szervert, amely gyűjtené őket, és nem látom őket.
- Az alkalmazáshoz nincs szükséged fiókra.
- Az alkalmazásban nincsenek hirdetések, és nem követ téged.
- A használati statisztikák és az összeomlási jelentések nem kötelezők. Ki vannak kapcsolva, amíg bele nem egyezel, és bármikor kikapcsolhatod őket.

## A pénzügyi adataid

A tranzakciók, számlák, kategóriák, költségvetések és minden más, amit megadsz, az eszközödön tárolódnak. Ha biztonsági mentést készítesz az eszközödről, például az iCloudba, a mentés ezeket is tartalmazhatja. Ezt a mentést az Apple kezeli.

Mielőtt az adataid lecserélődnének, például amikor egy másik teret nyitsz meg, az alkalmazás 30 napig megőriz róluk egy másolatot az eszközödön. Ha az alkalmazásnak egy sérült fájlt kellett javítania, a régi fájl biztonsági másolata az eszközödön maradhat, amíg nem törlöd az alkalmazást.

A tranzakcióidat bármikor exportálhatod egy fájlba. Hogy mi történik ezzel a fájllal, az rajtad múlik.

### iCloud és megosztás

A tér az a fájl, amely a pénzügyi adataidat tartalmazza. Ha megosztod, az alkalmazás a saját iCloud Drive-odra vagy egy általad választott másik helyre teszi. Az iCloud Drive-on az Apple tárolja és szinkronizálja az [Apple adatvédelmi szabályzata](https://www.apple.com/legal/privacy/) szerint.

Mindenki, akit meghívsz, mindent láthat és módosíthat a térben. Másolatot is megtarthatnak maguknak. Ha kilépsz egy olyan térből, amelynek te vagy a tulajdonosa, a meghívottak megtartják a hozzáférésüket, amíg a Fájlok alkalmazásban meg nem szünteted a fájl megosztását.

### Az adataid törlése

- A **Beállítások › Adatok törlése** törli az eszközről a tranzakcióidat, számláidat, kategóriáidat és kedvenceidet, a 30 napos másolatokkal együtt. Az iCloud Drive-on lévő fájl nem törlődik: azt a Fájlok alkalmazásban töröld.
- **Az alkalmazás törlése** eltávolít mindent, amit az alkalmazás az eszközön tárolt. Az iCloud Drive-on lévő fájlok és az eszköz biztonsági mentései megmaradnak, amíg nem törlöd őket.

## Engedélyek

Az alkalmazás csak ahhoz a funkcióhoz kér engedélyt, amelyiknek szüksége van rá. A válaszaidat az iPhone Beállítások alkalmazásában módosíthatod.

- **Mikrofon és beszédfelismerés:** tranzakció hanggal történő hozzáadásához. A beszédet az eszközöd ismeri fel, ha támogatja a nyelvedet. Ellenkező esetben az Apple megkapja a felvételt, és szöveggé alakítja. Androidon a telefonod beszédfelismerő szolgáltatása, például a Google-é, megkaphatja a felvételt. Az alkalmazás nem menti a felvételt.
- **Face ID:** az alkalmazás feloldásához, ha bekapcsolod az „Alkalmazászár” funkciót. Az arcodat az Apple ellenőrzi; az alkalmazás csak azt tudja meg, hogy egyezett-e. Androidon a telefonod ellenőrzi az ujjlenyomatodat, az arcodat vagy a képernyőzárat; az alkalmazás csak azt tudja meg, hogy sikerült-e.
- **Értesítések:** hogy szóljon a mentett piszkozatokról, és emlékeztessen az ismétlődő fizetésekre. Ezek az eszközödön jönnek létre.

Két további funkció az iPhone-od más részeivel működik együtt:

- **Siri:** ha a Sirivel adsz hozzá tranzakciót, a kérésedet az Apple dolgozza fel.
- **Apple Pay:** ha beállítod, a Parancsok alkalmazás minden üzletben történő fizetésnél átadja az alkalmazásnak az összeget, az üzletet és a kártya nevét. Az alkalmazás ezeket piszkozatként menti az eszközödön. Ha jóváhagyod a piszkozatot, az a tered része lesz.

## Egyéb szolgáltatások

Ezek nem függnek attól, hogyan döntöttél a használati statisztikákról.

- **Árfolyamok:** az alkalmazás az [ExchangeRate-API](https://www.exchangerate-api.com) szolgáltatásból tölti le őket, általában naponta egyszer, valamint amikor módosítod az alapértelmezett pénznemet. A kérés tartalmazza az alapértelmezett pénznemed kódját, például EUR. Mint minden internetes kérésnél, a szolgáltató láthatja az IP-címedet. A pénzügyi adataidból semmit nem kap meg.
- **Borravaló:** ha borravalót adsz, a fizetést az Apple kezeli a saját adatvédelmi szabályzata szerint. Nem kapom meg a nevedet és a fizetési adataidat.
- **Az Apple saját összeomlási jelentései:** ha az iPhone Beállítások alkalmazásában hozzájárultál az elemzési adatok megosztásához az alkalmazásfejlesztőkkel, az Apple küldhet nekem összeomlási jelentéseket és használati adatokat az alkalmazásról. Ezt ott ki is kapcsolhatod. Androidon a Google Play megmutathatja nekem az alkalmazás összeomlási jelentéseit, ha hozzájárultál a használati és diagnosztikai adatok Google-lal való megosztásához. Ezt a telefon beállításaiban kapcsolhatod ki.

Ha e-mailt írsz nekem, megkapom a címedet és azt, amit írsz. Az alkalmazás kitölti a saját verzióját, az iOS-verziódat és az eszközöd modelljét, ezeket küldés előtt törölheted. Ezeket csak arra használom, hogy válaszoljak neked, és a kérésedre törlöm őket.

## Használati statisztikák és összeomlási jelentések

Amikor először nyitod meg az alkalmazást, megkérdezi, hogy szeretnéd-e megosztani a használati statisztikákat és az összeomlási jelentéseket. Az alkalmazás semmit nem küld el, hacsak nem a **Megosztás** lehetőséget választod. Az alkalmazás mindkét esetben ugyanúgy működik.

Ezekből látom, mely funkciókat használják az emberek, és hol hibázik az alkalmazás. Ehhez a Google két szolgáltatását használom: Firebase Analytics és Firebase Crashlytics.

**Mit küld el az alkalmazás, ha beleegyezel:**

- a megnyitott képernyőket és a használt funkciókat;
- a hibákat és összeomlásokat: a hiba típusát és azt, hogy az alkalmazásban hol történt;
- az eszközöd modelljét, az iOS- vagy Android-verziót, az alkalmazás verzióját, a nyelvet és a hálózati kapcsolat típusát;
- egy hozzávetőleges helyet, például a városodat, amelyet a Google az IP-címedből állapít meg. Az alkalmazás nem használja az eszközöd helyadatait;
- ha borravalót adsz: melyik borravalót, hány darabot, és hogy sikeres volt-e a vásárlás. A Google saját vásárláskövetése hozzáadhatja az árat;
- véletlenszerű azonosítókat, amelyeket a Firebase az alkalmazás ezen telepítéséhez hoz létre. Ezeket nem osztják meg más alkalmazásokkal, és nem tartalmazzák a nevedet.

**Amit soha nem küld el:** a tranzakcióid összegét és leírását, a számláid, kategóriáid, címkéid és tereid nevét, valamint az adataidat tartalmazó fájlt.

Az alkalmazás nem használja a hirdetési azonosítót. Az adatokat nem adják el, nem használják hirdetésre, és nem kapcsolják össze más cégek adataival azért, hogy nyomon kövessenek téged.

**Ki dolgozza fel:** a Google, a nevemben és az adatfeldolgozási feltételei szerint, amelyek kötelezik az adatok védelmére. A Google az adatokat az országodon kívül is feldolgozhatja, többek között az Egyesült Államokban. Lásd: [Adatvédelem és biztonság a Firebase-ben](https://firebase.google.com/support/privacy) és [A Google adatvédelmi irányelvei](https://policies.google.com/privacy).

**Meddig őrzik meg:** az alkalmazás használatáról szóló rekordokat 2 hónapig, az összeomlási jelentéseket 90 napig. Ezt követően a Google törli őket, és csak olyan összesített adatok maradnak meg, amelyek nem vezethetők vissza egy eszközre.

**Jogalap:** a hozzájárulásod (az EGT-ben és az Egyesült Királyságban a GDPR 6. cikk (1) bekezdésének a) pontja).

**Hogyan állíthatod le:** kapcsold ki a **Használati statisztikák megosztása** beállítást a Beállítások › Névjegy képernyőn. A küldés azonnal leáll, az alkalmazás alaphelyzetbe állítja a statisztikai azonosítóját, és a még el nem küldött összeomlási jelentések törlődnek. A korábban elküldött adatok a fenti ideig megmaradnak.

## A jogaid

Attól függően, hogy hol élsz, kérheted a rólad általam tárolt személyes adatokhoz való hozzáférést, azok helyesbítését vagy törlését, tiltakozhatsz a felhasználásuk ellen, vagy panaszt tehetsz az illetékes adatvédelmi hatóságnál. Írj az alábbi címre.

Nem férek hozzá a pénzügyi adataidhoz, így azokat te magad kezeled az alkalmazásban. A használati statisztikák és az összeomlási jelentések nem tartalmazzák a nevedet, ezért általában nem tudom megállapítani, melyek a tieid.

## Gyermekek

Az alkalmazás nem gyermekeknek szól, és tudatosan nem gyűjtök tőlük személyes adatokat.

## Változások

Ha ez a szabályzat megváltozik, az új változat itt jelenik meg, új dátummal.

## Kapcsolat

Vyacheslav Pogorelskiy, [support.keepapp@gmail.com](mailto:support.keepapp@gmail.com)
