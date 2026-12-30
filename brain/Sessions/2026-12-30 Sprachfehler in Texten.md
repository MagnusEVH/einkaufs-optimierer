---
type: session
datum: 2026-12-30
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-30 – Sprachfehler in Texten

## Erledigt
- Einzahl und Mehrzahl über `counted()` in `app_theme.dart` („1 Angebot“, „2 Angebote“): Angebote, Import, Profil, Meine Märkte, Punkte.
- Wegbeschreibungen, die es gibt (Tab Liste, Name, Zahnrad), keine internen Wörter mehr (Cluster, Katalog, Umwegstrafe, Dateiname), deutsche Anführungszeichen.
- „Liste leeren“ sagt mit Konto, dass die Liste auch bei allen anderen leer wird.
- Angebotskarte: Tiefstpreis steht unter der Karte über die ganze Breite, Gültigkeit und „Noch 1 Tag“ brechen um statt überzulaufen.
- Test: `app/test/language_texts_test.dart` (320 Punkt Breite, Schrift 100 % und 135 %).

## Offen
- „Rabatt in Cent“ beim Coupon ändert die Eingabe, eigener Auftrag.
- Hinweis „Artikel von diesem Gerät übernehmen?“ läuft bei 320 Punkt und 135 % Schrift über (`list_strips.dart`).

## Gelernt
- Ein Test auf Überlauf merkt nicht, wenn Text Buchstabe für Buchstabe umbricht. Zusätzlich die Höhe prüfen oder ein Bild ansehen.
