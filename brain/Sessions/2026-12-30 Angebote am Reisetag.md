---
type: session
datum: 2026-12-30
agent: Claude Code (Nachtschicht)
prs: []
tags: [session]
---
# 2026-12-30 – Angebote am Reisetag

Branch `claude/nacht-planung-angebot-am-reisetag`

## Erledigt
- Arbeitsroute: Angebote und Prospekte zählen nur, wenn sie zur gewählten Abfahrt gelten. Bisher zählte der Moment der Planung
- Ohne gewählte Abfahrt („Von hier“) gilt weiter jetzt
- 6 neue Tests in `app/test/offer_trip_day_test.dart`

## Offen
- Test auf dem iPhone

## Gelernt
- Zwei Zeitpunkte trennen: `shopAt` (gilt das Angebot beim Einkauf?) und `now` (wie alt sind die Daten?). Sonst fallen Prospektpreise bei einer Planung für morgen über die 24-Stunden-Grenze
