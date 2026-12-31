# Tietosuojakäytäntö

Päivitetty viimeksi: 31.12.2026

Keep: Family Budget (”sovellus”) on iPhonen menojen ja tulojen seurantasovellus, jonka on tehnyt Vyacheslav Pogorelskiy (”minä”). Tämä käytäntö kertoo, mitä tiedoillesi tapahtuu, kun käytät sovellusta.

## Lyhyesti

- Taloustietosi pysyvät laitteellasi tai omassa iCloudissasi. Minulla ei ole palvelinta, joka keräisi niitä, enkä näe niitä.
- Et tarvitse tiliä sovellusta varten.
- Sovelluksessa ei ole mainoksia, eikä se seuraa sinua.
- Käyttötilastot ja kaatumisraportit ovat vapaaehtoisia. Ne ovat pois päältä, kunnes annat suostumuksesi, ja voit laittaa ne pois päältä milloin tahansa.

## Taloustietosi

Tapahtumat, tilit, luokat, budjetit ja kaikki muu, mitä syötät, tallennetaan laitteellesi. Jos varmuuskopioit laitteesi esimerkiksi iCloudiin, varmuuskopio voi sisältää ne. Apple hoitaa tämän varmuuskopion.

Ennen kuin tietosi korvataan, esimerkiksi kun avaat toisen tilan, sovellus säilyttää niistä kopion laitteellasi 30 päivän ajan. Jos sovellus on joutunut korjaamaan vioittuneen tiedoston, vanhan tiedoston varmuuskopio voi jäädä laitteellesi, kunnes poistat sovelluksen.

Voit milloin tahansa viedä tapahtumasi tiedostoon. Se, mitä tiedostolle tapahtuu, on sinun päätettävissäsi.

### iCloud ja jakaminen

Tila on tiedosto, joka sisältää taloustietosi. Jos jaat sen, sovellus sijoittaa sen omaan iCloud Driveesi tai muuhun valitsemaasi paikkaan. iCloud Drivessa Apple säilyttää ja synkronoi sitä [Applen tietosuojakäytännön](https://www.apple.com/legal/privacy/) mukaisesti.

Kaikki, jotka kutsut, voivat nähdä ja muuttaa kaikkea tilassa. He voivat myös säilyttää siitä kopion. Jos poistut omistamastasi tilasta, kutsumasi henkilöt säilyttävät pääsynsä, kunnes lopetat tiedoston jakamisen Tiedostot-apissa.

### Tietojesi poistaminen

- **Asetukset › Poista tiedot** poistaa laitteelta tapahtumasi, tilisi, luokkasi ja suosikkisi sekä 30 päivän kopiot. iCloud Drivessa olevaa tiedostoa ei poisteta: poista se Tiedostot-apissa.
- **Sovelluksen poistaminen** poistaa kaiken, mitä se on tallentanut laitteelle. iCloud Driven tiedostot ja laitteen varmuuskopiot säilyvät, kunnes poistat ne.

## Luvat

Sovellus pyytää lupaa vain sitä toimintoa varten, joka tarvitsee sitä. Voit muuttaa vastauksiasi iPhonen Asetuksissa.

- **Mikrofoni ja puheentunnistus:** tapahtuman lisäämiseen puheella. Puhe tunnistetaan laitteellasi, kun se tukee kieltäsi. Muuten Apple vastaanottaa äänitallenteen ja muuntaa sen tekstiksi. Androidissa puhelimesi puheentunnistuspalvelu, esimerkiksi Googlen, voi vastaanottaa äänitallenteen. Sovellus ei tallenna äänitallennetta.
- **Face ID:** sovelluksen lukituksen avaamiseen, jos otat Sovelluslukitus-asetuksen käyttöön. Apple tarkistaa kasvosi; sovellus saa tietää vain, täsmäsivätkö ne. Androidissa puhelimesi tarkistaa sormenjälkesi, kasvosi tai näytön lukituksen; sovellus saa tietää vain, onnistuiko tarkistus.
- **Ilmoitukset:** kertomaan tallennetuista luonnoksista ja muistuttamaan toistuvista maksuista. Ne luodaan laitteellasi.

Kaksi muuta toimintoa toimii yhdessä iPhonesi muiden osien kanssa:

- **Siri:** kun lisäät tapahtuman Sirillä, Apple käsittelee pyyntösi.
- **Apple Pay:** jos otat sen käyttöön, Pikakomennot-appi välittää sovellukselle jokaisen kaupassa tehdyn maksun summan, kaupan ja kortin nimen. Sovellus tallentaa ne laitteellesi luonnoksena. Jos vahvistat luonnoksen, siitä tulee osa tilaasi.

## Muut palvelut

Nämä eivät riipu siitä, mitä olet valinnut käyttötilastoista.

- **Vaihtokurssit:** sovellus lataa ne palvelusta [ExchangeRate-API](https://www.exchangerate-api.com), yleensä kerran päivässä ja kun vaihdat oletusvaluuttasi. Pyyntö sisältää oletusvaluuttasi koodin, esimerkiksi EUR. Kuten minkä tahansa internetpyynnön kohdalla, palveluntarjoaja voi nähdä IP-osoitteesi. Se ei saa mitään taloustiedoistasi.
- **Tipit:** jos annat tipin, Apple käsittelee maksun oman tietosuojakäytäntönsä mukaisesti. En saa nimeäsi enkä maksutietojasi.
- **Applen omat kaatumisraportit:** jos olet iPhonen Asetuksissa hyväksynyt analyysitietojen jakamisen sovelluskehittäjille, Apple voi lähettää minulle sovelluksen kaatumisraportteja ja käyttölukuja. Voit laittaa tämän pois päältä samassa paikassa. Androidissa Google Play voi näyttää minulle sovelluksen kaatumisraportteja, jos olet hyväksynyt käyttö- ja diagnostiikkatietojen jakamisen Googlelle. Voit laittaa tämän pois päältä puhelimen asetuksissa.

Jos lähetät minulle sähköpostia, saan osoitteesi ja sen, mitä kirjoitat. Sovellus täyttää viestiin versionsa, iOS-versiosi ja laitemallisi, jotka voit poistaa ennen lähettämistä. Käytän näitä tietoja vain vastatakseni sinulle, ja poistan ne, kun pyydät.

## Käyttötilastot ja kaatumisraportit

Kun avaat sovelluksen ensimmäisen kerran, se kysyy, haluatko jakaa käyttötilastot ja kaatumisraportit. Mitään ei lähetetä, ellet valitse **Jaa**. Sovellus toimii samalla tavalla kummassakin tapauksessa.

Ne näyttävät minulle, mitä toimintoja ihmiset käyttävät ja missä sovellus epäonnistuu. Tähän käytän kahta Googlen palvelua: Firebase Analytics ja Firebase Crashlytics.

**Mitä lähetetään, jos suostut:**

- avaamasi näkymät ja käyttämäsi toiminnot;
- virheet ja kaatumiset: virheen tyyppi ja kohta sovelluksessa, jossa se tapahtui;
- laitemallisi, iOS- tai Android-versio, sovelluksen versio, kieli ja verkkoyhteyden tyyppi;
- likimääräinen sijainti, kuten kaupunkisi, jonka Google päättelee IP-osoitteestasi. Sovellus ei käytä laitteesi sijaintia;
- jos annat tipin: mikä tippi, kuinka monta ja onnistuiko osto. Googlen oma ostojen seuranta voi lisätä hinnan;
- satunnaiset tunnisteet, jotka Firebase luo tälle sovelluksen asennukselle. Niitä ei jaeta muiden sovellusten kanssa, eivätkä ne sisällä nimeäsi.

**Mitä ei koskaan lähetetä:** tapahtumiesi summia ja kuvauksia, tiliesi, luokkiesi, tagiesi ja tilojesi nimiä tai tiedostoa, jossa tietosi ovat.

Sovellus ei käytä mainostunnistetta. Tietoja ei myydä, käytetä mainontaan eikä yhdistetä muiden yritysten tietoihin sinun seuraamiseksesi.

**Kuka niitä käsittelee:** Google, minun puolestani ja tietojenkäsittelyehtojensa mukaisesti, jotka velvoittavat sen suojaamaan tiedot. Google voi käsitellä niitä kotimaasi ulkopuolella, myös Yhdysvalloissa. Katso [Yksityisyys ja tietoturva Firebasessa](https://firebase.google.com/support/privacy) ja [Googlen tietosuojakäytäntö](https://policies.google.com/privacy).

**Kuinka kauan niitä säilytetään:** tiedot sovelluksen käytöstä 2 kuukautta, kaatumisraportit 90 päivää. Sen jälkeen Google poistaa ne, ja jäljelle jää vain yhteenlaskettuja lukuja, joita ei voi yhdistää mihinkään laitteeseen.

**Oikeusperuste:** suostumuksesi (ETA-alueella ja Yhdistyneessä kuningaskunnassa tietosuoja-asetuksen 6 artiklan 1 kohdan a alakohta).

**Näin lopetat:** laita **Jaa käyttötilastot** pois päältä kohdassa Asetukset › Tietoja. Lähettäminen loppuu heti, sovellus nollaa tilastotunnisteensa, ja kaatumisraportit, joita ei ole vielä lähetetty, poistetaan. Aiemmin lähetetyt tiedot säilytetään yllä mainittujen aikojen ajan.

## Oikeutesi

Asuinpaikastasi riippuen voit pyytää nähdä, korjata tai poistaa sinua koskevat henkilötiedot, joita minulla on, vastustaa niiden käyttöä tai tehdä valituksen tietosuojaviranomaiselle. Kirjoita alla olevaan osoitteeseen.

Minulla ei ole pääsyä taloustietoihisi, joten hallitset niitä itse sovelluksessa. Käyttötilastot ja kaatumisraportit eivät sisällä nimeäsi, joten en yleensä pysty tietämään, mitkä niistä ovat sinun.

## Lapset

Sovellusta ei ole tarkoitettu lapsille, enkä tietoisesti kerää heiltä henkilötietoja.

## Muutokset

Jos tämä käytäntö muuttuu, uusi versio näkyy tässä uudella päivämäärällä.

## Yhteystiedot

Vyacheslav Pogorelskiy, [support.keepapp@gmail.com](mailto:support.keepapp@gmail.com)
