---
type: session
datum: 2026-12-26
agent: Claude Code
prs: [99]
tags: [session]
---
# 2026-12-26 – Echte Preise

## Erledigt
- Server-Teil auf `claude/echte-preise` zusammengeführt: [[Preise kompakt speichern]], 70 RLS-Tests und 26 Backend-Testdateien grün
- Täglicher Lauf: Wiederholung nach Fehlern, rot bei Problemen

- App: Herkunft und Datum an jedem Preis, Ersparnis und zweiter Stopp nur aus beidseitig echten Preisen, Schätzwert = Median echter Preise anderer Ketten
- Zuordnung über Eigenmarken, dazu 64 geprüfte Preise aus Meldungen: 82 statt 30 Katalogartikel mit echtem Preis, 37 statt 5 in mindestens zwei Ketten (von 270)
- Bonpreise: Kilopreis auf die Packung umgerechnet, Rabattpreise nicht als Normalpreis, „6 Eier“ = eine Packung
- Prospekte (PrijsProfeet) zählen im Optimierer, übernommene Angebote ab Start

## Offen
- Live schalten in dieser Reihenfolge: Migration `20261227000002`, Funktionen `angebotsmelder` und `kettenangebote`, Merge, Workflow von Hand starten (Branch `preisdaten` entsteht), zuletzt `offene-preise`
- 188 Katalogartikel weiter nur geschätzt; EDEKA, Kaufland, Penny, dm, Rossmann kaum Preise

## Gelernt
- In 90 Tagen kaum gleiche EANs in mehreren Ketten: Vergleich braucht Zuordnung über Produktart und Größe
- `InkWell` im Widget-Test braucht ein `Scaffold` oder `Material` darüber
