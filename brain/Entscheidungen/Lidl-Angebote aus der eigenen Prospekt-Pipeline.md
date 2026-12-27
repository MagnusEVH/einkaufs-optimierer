---
type: entscheidung
status: gilt
datum: 2026-12-27
tags: [entscheidung, daten]
---
# Lidl-Angebote aus der eigenen Prospekt-Pipeline

**Kontext:** Lidl fehlt in [[PrijsProfeet als Angebotsquelle]], der Prospekt besteht nur aus Bildern. Das private Projekt `prospekt_pipeline` liest ihn wöchentlich auf dem PC von Magnus per Gemini aus.

**Entscheidung:** Magnus hat am 27.12. entschieden, die Angebote gleich allen Konten zu zeigen (Alternative war: erst nur das eigene Konto).

**Folgen:**
- Eigene Tabelle `leaflet_offers`, nicht `chain_offers`: dort gelten 24 h und der Pflicht-Link von PrijsProfeet, ältere App-Versionen würden die falsche Quelle nennen
- Nur Anzeige. Der Optimierer rechnet erst damit, wenn eine Stichprobe (etwa 50 Angebote gegen den Prospekt) stimmt
- Rechtlich offen: keine Bedingungen von Lidl zum Auslesen gefunden, auch keine Erlaubnis. Keine Prospektbilder übernehmen. Anfrage bei Lidl empfohlen
- Bei Widerspruch von Lidl sofort abschalten: [[Prospekt-Angebote einrichten]]
