---
type: baustelle
status: in Arbeit
prioritaet: mittel
modell: mittel
aktualisiert: 2026-12-27
tags: [baustelle]
---
# Lidl-Prospekte

Lidl-Angebote aus `prospekt_pipeline` in Korbster: [[Lidl-Angebote aus der eigenen Prospekt-Pipeline]]

## Nächste Schritte
- [x] Tabelle, Funktion `prospekt-eingang`, Anzeige im Angebote-Tab
- [x] Kaufland automatisch, alle übrigen Händler per PDF im Eingangsordner
- [x] ALDI Nord automatisch (Funktion `prospekt-eingang` danach neu einspielen)
- [x] Einspielen: [[Prospekt-Angebote einrichten]]
- [x] Uploader in `prospekt_pipeline` (main), sendet erst mit `KORBSTER_URL` und `KORBSTER_SECRET`
- [ ] Lidl wegen Erlaubnis anfragen
- [ ] Stichprobe: etwa 50 Angebote gegen den Prospekt
- [ ] Danach entscheiden: Preise im Optimierer (starkes Modell; „je kg“ nie als Packungspreis, App-Preise nur mit Lidl Plus)
