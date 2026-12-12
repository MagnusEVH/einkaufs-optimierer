---
type: session
datum: 2026-12-12
modell: Opus
status: erledigt
---
# Scheinangebote abwerten

## Erledigt
- `WeeklyOffer.honestDiscountPercent`: Rabatt gegen den 30-Tage-Tiefstpreis (wie die Preisangabenverordnung), Scheinangebot = 0
- `WeeklyOffer.realDealsFirst`: Angebote-Tab zeigt Scheinangebote am Ende
- Plakette `OfferBadge` im Angebote-Tab: „kein Tiefpreis“ statt beworbener Prozente, sonst ehrlicher Rabatt
- Optimierer bleibt unverändert: Er rechnet mit dem Kassenpreis, der stimmt auch bei Scheinangeboten

## Gelernt
- Widget-Test des ganzen Angebote-Tabs hängt (Dienste beim Start); kleine Widgets einzeln testen

## Offen
- Plakette erscheint nur bei übernommenen REWE-Angeboten mit 30-Tage-Angabe; Beispieldaten haben keine

## PR/Branch
- Branch `claude/loop-scheinangebote`
