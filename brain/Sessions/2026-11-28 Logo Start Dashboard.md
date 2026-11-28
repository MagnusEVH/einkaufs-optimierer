---
type: session
datum: 2026-11-28
modell: opus
status: erledigt
---

# 2026-11-28 Logo, Startbildschirm, Entwickler-Dashboard

## Erledigt
- Recherche: übliche Produkt-Analytik = Ereignisse → Trichter, Pfade (Sankey), Aktivierung. Für DE ist eigene, serverseitige Messung ohne Cookies/Drittanbieter am wenigsten heikel (nicht abschließend geklärt)
- Logo: Familienwappen aus Foto freigestellt (`tool/branding/crest_cutout_test.dart`, Flut vom Rand bis zur Kontur), 1x/2x/3x. Schild mit drei Eicheln als Vektor (`assets/branding/schild.svg`) → App-Icons, maskierbar, Apple-Touch, Favicon (Chrome headless)
- Ladebildschirm (index.html) und Startbildschirm zeigen das Wappen an derselben Stelle (24 % Höhe, oberes Drittel), kein Sprung
- Startbildschirm: Konto anlegen / Ich habe schon ein Konto / Erst ohne Konto ansehen
- Messung: `app_events` + `track_events` (Migration 5, gedrosselt, auch ohne Konto), Auswertungen nur für Admins. `Telemetry`-Dienst in der App, Schalter im Profil, keine Artikelnamen/E-Mails
- Ereignisse: Start, Registrierung je Schritt (+ Fehlerart), Anmeldung, Reset, Artikel, Sorte, Menge, Plan, Einkauf; Bildschirme inkl. Konto-Schritte
- Dashboard `app/web/dev/` (`…/einkaufs-optimierer/dev/`): Kacheln, Geräte pro Tag, Trichter (Vorlagen + eigene Schritte, `name:bildschirm`), Sankey mit „Ende“ = Abbruch, Tabellen. Gegen Mock-Daten im Browser geprüft
- 163 Flutter-Tests, 32 RLS-Tests grün

## Offen
- [ ] Migration 5 live einspielen (Magnus: Run), dann PR mergen
- [ ] Dashboard am PC öffnen, als Admin anmelden
- Rechtliche Einschätzung Einwilligung (TDDDG) offen; derzeit Hinweis auf dem Start + Schalter im Profil

## Gelernt
- PowerShell: `R` ist ein eingebauter Alias (Invoke-History), keine Hilfsfunktion so nennen
- Wappen als App-Icon zu kleinteilig → Schild als Vektor nachgezeichnet
