# The tip paragraph of the App Store description

Release 1.0 ships with tips off (`KEEP_TIPS_ENABLED = NO`, ADR 0045 addendum of 2026-12-14, KEEP-178), so its
description leaves out this paragraph. The release that turns tips on puts it back in every
`metadata/<language>/description.txt`: between the YOUR DATA IS YOURS list and the closing paragraph
(Sharing needs iCloud Drive…), with a blank line before and after. It also restores the review notes'
tips paragraph (last section, Review notes). Then delete this file.
This file is outside `metadata/`, so `check_metadata` and `upload_metadata` ignore it.

## cs

```
ZDARMA, S DOBROVOLNÝM SPROPITNÝM
Není co odemykat. Pokud vám Keep pomáhá, můžete jeho vývoj podpořit spropitným.
```

## da

```
GRATIS, MED FRIVILLIGE DRIKKEPENGE
Der er intet at låse op. Hvis Keep hjælper dig, kan du give drikkepenge og støtte udviklingen.
```

## de-DE

```
KOSTENLOS, MIT FREIWILLIGEM TRINKGELD
Es gibt nichts freizuschalten. Wenn Keep dir hilft, kannst du die Entwicklung mit einem Trinkgeld unterstützen.
```

## en-GB

```
FREE, WITH OPTIONAL TIPS
There is nothing to unlock. If Keep helps you, you can leave a tip to support its development.
```

## en-US

```
FREE, WITH OPTIONAL TIPS
There is nothing to unlock. If Keep helps you, you can leave a tip to support its development.
```

## es-ES

```
GRATIS, CON PROPINAS OPCIONALES
No hay nada que desbloquear. Si Keep te resulta útil, puedes dejar una propina para apoyar su desarrollo.
```

## fi

```
MAKSUTON, VAPAAEHTOISET TIPIT
Mitään ei tarvitse avata maksamalla. Jos Keepistä on hyötyä, voit tukea sen kehitystä tipillä.
```

## fr-FR

```
GRATUIT, AVEC POURBOIRES FACULTATIFS
Il n’y a rien à débloquer. Si Keep vous est utile, vous pouvez soutenir son développement avec un pourboire.
```

## hu

```
INGYENES, ÖNKÉNTES BORRAVALÓVAL
Nincs mit feloldani. Ha a Keep a segítségedre van, borravalóval támogathatod a fejlesztését.
```

## it

```
GRATIS, CON MANCE FACOLTATIVE
Non c’è nulla da sbloccare. Se Keep ti è utile, puoi lasciare una mancia per sostenerne lo sviluppo.
```

## nl-NL

```
GRATIS, MET EEN VRIJWILLIGE FOOI
Er valt niets te ontgrendelen. Heb je iets aan Keep, dan kun je de ontwikkeling steunen met een fooi.
```

## no

```
GRATIS, MED VALGFRIE TIPS
Det er ingenting å låse opp. Hvis Keep er til hjelp, kan du gi tips for å støtte utviklingen.
```

## pl

```
ZA DARMO, Z DOBROWOLNYMI NAPIWKAMI
Niczego nie trzeba odblokowywać. Jeśli Keep Ci pomaga, możesz wesprzeć jego rozwój napiwkiem.
```

## pt-BR

```
GRÁTIS, COM GORJETAS OPCIONAIS
Não há nada para desbloquear. Se o Keep ajuda você, é possível deixar uma gorjeta para apoiar o desenvolvimento.
```

## pt-PT

```
GRÁTIS, COM GORJETAS OPCIONAIS
Não há nada para desbloquear. Se o Keep lhe é útil, pode deixar uma gorjeta para apoiar o desenvolvimento.
```

## ro

```
GRATUIT, CU BACȘIȘ OPȚIONAL
Nu e nimic de deblocat. Dacă Keep îți este de folos, poți sprijini dezvoltarea cu un bacșiș.
```

## ru

```
БЕСПЛАТНО, ЧАЕВЫЕ ПО ЖЕЛАНИЮ
Открывать за деньги нечего. Если Keep вам помогает, можно поддержать разработку чаевыми.
```

## sk

```
ZADARMO, S DOBROVOĽNÝM PREPITNÝM
Netreba nič odomykať. Ak vám Keep pomáha, môžete jeho vývoj podporiť prepitným.
```

## sv

```
GRATIS, MED FRIVILLIG DRICKS
Det finns inget att låsa upp. Om Keep hjälper dig kan du ge dricks för att stödja utvecklingen.
```

## uk

```
БЕЗКОШТОВНО, ЧАЙОВІ ЗА БАЖАННЯМ
Відкривати за гроші нічого. Якщо Keep вам допомагає, можна підтримати розробку чайовими.
```

## Review notes

The 1.0 review notes (`metadata/review_information/notes.txt`) leave out the tips as well (KEEP-181): App Review
can't find a feature the build hides. Put this paragraph back as the second paragraph, after the one that
says Keep needs no account, with a blank line before and after:

```
Tips: gear icon > Support Keep. Three consumable in-app purchases. They unlock nothing and there is nothing to restore.
```
