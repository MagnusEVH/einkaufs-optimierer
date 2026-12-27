---
type: session
datum: 2026-12-27
agent: Claude Code
prs: [103]
tags: [session]
---
# 2026-12-27 – Lidl-Prospekte

## Erledigt
- `prospekt_pipeline` auf dem Windows-PC eingerichtet und getestet, Wochenaufgabe Montag 07:00
- Server: `leaflet_offers`, `replace_leaflet_offers` (ganz oder gar nicht), Funktion `prospekt-eingang`, Löschfrist
- App: Lidl unter „Prospekte“ mit eigener Quellenangabe, App-Preis getrennt
- Pipeline: `uploader.py` und `--upload-only` (in main)
- Weitere Märkte: Kaufland automatisch (gleiche Plattform wie Lidl), Funktion und App für alle Händler offen
- Lidl sendet live an Korbster (Magnus, 27.12. abends), ALDI Nord automatisch vorbereitet

## Offen
- [[Lidl-Prospekte]]: ALDI Nord einspielen

## Gelernt
- Norton signiert HTTPS neu, Python braucht `truststore` ([[Stolperfallen]])
- Prüfung 27.12.: EDEKA und NORMA antworten auf automatische Abrufe mit 403 (wie REWE, ALDI SÜD, Netto, Rossmann). ALDI Nord und Penny kommen über den kostenlosen PrijsProfeet-Key
- Nachgeprüft 27.12. vom PC: REWE, ALDI SÜD 403, Rossmann Schutzseite. Netto antwortet, aber robots.txt schließt `/media/handzettel/` und Prospekt-PDFs aus
- Prompt-Regeln der Pipeline immer an Lidl-Plus-Seiten gegenprüfen: Eine Regel für ALDI-Preise machte App-Preise zu Preisen für alle

Branch: `claude/nice-goodall-9kfcdc`
