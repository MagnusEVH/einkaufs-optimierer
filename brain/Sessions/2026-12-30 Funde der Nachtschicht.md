---
type: session
datum: 2026-12-30
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-30 – Funde der Nachtschicht

PR #110 bis #119 gemergt (Okay von Magnus), danach die übrigen Fehler aus den Durchsichten vom 27. bis 29.12. behoben.

## Erledigt
- Gemeinsame Liste: Ändern oder Löschen, während das Anlegen unterwegs ist, geht nicht mehr verloren. Gelöschtes taucht nicht kurz wieder auf (`list_sync.dart`).
- „6 x 200 ml Orangensaft“ sind zwei Packungen zu 1 l, nicht sechs. „Wie gewohnt“ erkennt „Butter 250 g“.
- „Packung“ wird bei großer Schrift nicht abgeschnitten, neue Artikel fallen nur einmal in den Korb. Marken: Barilla Lasagne, Ricola Tee, Rama, Lätta, Exquisa, Alpro, Capri Sun, Granini, Mirácoli.
- Ausgaben: Alte Belege behalten beim Ändern ihre Personen, Leergut geht an alle, Teilzahlung mit Ausgetretenen, derselbe Bon persönlich und in der Gruppe, mehr als 1000 Belege, eigener Bon vor dem Senden änderbar.
- Preise: Neuere Händlermeldung schlägt auch Gemeinschaftspreise, Light-Gouda und Pils 0,0 % werden nicht mehr zugeordnet, „Erdbeerkonfitüre“ ist kein Obst, „gespart“ nennt geschätzte Preise.
- Bon-Scan liest „1.200,50“. Coupon-Rabatt in Euro, Unlesbares wird gemeldet.
- 320 Punkt und 135 % Schrift: Angebote, Profil und „Artikel übernehmen?“ laufen nicht mehr über. Feldnamen für VoiceOver in drei Suchfeldern.
- Tests: `night_findings_test.dart`, `night_findings_units_test.dart`, `small_phone_test.dart`, `test_bon_tausender.js`.

## Offen
- Test auf dem iPhone und mit zwei Konten.
- Bon der dänischen Kette Netto wird weiter als Marken-Discount gelesen (braucht einen echten Bon als Vorlage).
- Zwei Handys tippen im selben Augenblick „Erledigt“: nur mit Migration zu lösen.

## Gelernt
- Ist ein Anlegen einmal rausgegangen, nichts mehr hineinrechnen: Die Antwort kann verloren sein, der Server lehnt den zweiten Versuch als doppelt ab. Änderungen als eigenen Patch schicken.
- Größe am Namensende nur nach einem Leerzeichen lesen, sonst wird aus „0,33 l“ „33 l“.
