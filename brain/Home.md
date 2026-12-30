---
type: home
aktualisiert: 2026-12-26
---
# 🧠 Korbster (Einkaufs-Optimierer) – Zweites Gehirn

Einstieg für Nutzer und Agenten. Regeln: [AGENTS.md](../AGENTS.md) · Ablauf: [[Arbeitsablauf]]

## Aktueller Stand
- **Kurz (26.12.2026):** Korbster ist live auf GitHub Pages, mit Konten, Gruppen und gemeinsamer Liste über Supabase. Ohne Zugangsdaten im Build läuft die App weiter im Demo-Modus (Entwicklung). Größte Lücken: echte Preise, Alltagstests, Impressum und Datenschutz.
- Ab hier Verlauf, älteste Punkte zuerst. Ältere Zeilen beschreiben den damaligen Stand.
- Texte als Demo gekennzeichnet, Kartenlizenz-Hinweis da, Cockpit nur im Debug-Build (PR #11, gemergt).
- Optimierer rechnet korrekt (Umkreis, Fahrtkosten, keine Pauschalpreise), Review-Sonden als Tests, Rückfrage bei Freitext, Liste und Einstellungen werden gespeichert (PR #12, gemergt).
- Echte Angebote per Übernehmen-Knopf (`uebernehmen.html`): REWE mit eigener Regel (444/444 richtig), dm mit eigener Regel (89/89 an gespeicherter Seite), Lidl über kaufDA nicht möglich (Prospekt nur Bilder), andere Ketten allgemein und ungeprüft. Neuer Import ersetzt alte Fehler.
- Speichern im Browser repariert (PR #14, gemergt).
- Wochenrunde im Angebote-Tab, Bon-Scan (`bon.html`, Texterkennung im Browser), Bonpreise ersetzen Katalogpreise (PR #15, gemergt).
- Benutzerreise neu: Liste mit Icons, Planung mit Vorschlägen, Einkaufsmodus, Meine Märkte, Meine Apps mit App öffnen und Guthaben-Scan. PR #16, gemergt.
- Feinschliff: WebAssembly, Cache-Worker, ein Onboarding-Bildschirm, Guthaben-Scan direkt in der App. PR #17, gemergt.
- Design-Pass nach unslop: warme Neutrale, ruhige Schrift, Abschluss als Kassenbon. PR #18, gemergt.
- REWE-eBon (PDF) einlesen (PR #20/#24), dm-Regel für den Übernehmen-Knopf (PR #21/#25), Kerrygold-Zuordnung (PR #22), Unslop-Polish nach Screenshot-Audit (PR #23), alle gemergt.
- Konten und Haushalte: neues Supabase-Schema mit 24 RLS-Tests (PGlite in der CI), noch nicht eingespielt. PR #26.
- Suche 2: Eier zuerst, Gewohnheit als Gleichstand, Cache liefert neue Version sofort (PR #29).
- Stufe 3a Konto: Anmelden, Registrieren mit Code, Passwort vergessen, Konto löschen. Migrationen live, App bleibt bis 3c lokal (PR #30).
- Stufe 3b Haushalte: Auswahl im Listentitel, Gruppen, Einladungscodes, Rollen (PR #31).
- Stufe 3c Abgleich: gemeinsame Liste je Haushalt, offline-Warteschlange, Realtime (PR #32).
- Anmelde-System neu: alles per Code in der App, Mail-Link nur Notnagel, keine Sackgassen (PR #36), live mit Brevo-SMTP: [[Mail-Versand einrichten]]. Admin eingetragen.
- Zwei Geräte teilen die Liste. Liste zeigt nur das Ding, Menge freiwillig mit Einheit (Branch `claude/menge-einheit`).
- Suche nach Grundartikeln mit Sorte und Menge (PR #39). Aufräumen: CI-Analyze-Gate, Dependabot, Edge Functions archiviert, Backup-Repo.
- Logo (Schild mit Eicheln, seit 26.12. auf dem Startbild; das Wappen als Firmenlogo EVH steht unten im Profil), Startbildschirm, Nutzungsmessung und Entwickler-Dashboard (`/dev/`, Trichter + Sankey).
- Einladen in die App (jedes Konto) oder in eine Gruppe, per Link mit geprüftem Code. Bestätigung per Mail-Link („Erfolgreich, Tab schließen“), App meldet selbst an. Benutzername Pflicht, alte Konten werden gefragt. Altes Cockpit entfernt.
- Angebotsmelder: Produkt merken, Angebote in der Nähe oben im Angebote-Tab (Quelle marktguru, inoffiziell). Live seit 28.11.
- Alltagsartikel wie bei Bring! (Gurke, Klopapier …), keine roten „Bitte prüfen“ mehr für Artikel ohne Preis.
- Alle Läden in RLP aus OpenStreetMap (1.796, 35 Kreise), neue Ketten inkl. Asia/International, Karte mit Punkten/Markern je Zoom. Alte Handliste (teils falsch) ersetzt.
- Liste einfügen: Zettel per iPhone Live Text oder Notiz einfügen, jede Zeile ein Artikel mit Menge.
- Arbeitsroute: Einkauf auf dem Weg zur Arbeit oder nach Hause, 1–3 Stopps, Umweg statt Hin-und-zurück, Straßenwege über OpenRouteService (Funktion `wegplaner`), Öffnungszeiten beachtet.
- Landkreis Vorpommern-Greifswald dazu (151 Läden, ALDI Nord), Bioläden als Kleinladen. Karte fasst Läden beim Herauszoomen zu Kreisen mit Anzahl zusammen (wie Google Maps), nah dran einzeln.
- Wo gibt es X: Suche in der Karte, „gemeldet“ (Gibt's hier, alle Konten, ohne Namen) vor „vermutlich“ (Spezialartikel → Asia/international/Bio), nach Nähe oder Umweg zur Arbeit. Live, Praxistest bestanden.
- Karte auf dem Handy aufgeräumt: Suchfeld „Wo gibt es …?“, eine Chip-Zeile, Namensnennung hinter ⓘ (vollständig unter Profil → Rechtliches), keine Ladenzahl.
- Zettel-Foto: Knopf „Foto“ in „Liste einfügen“ liest gedruckte Zettel per Texterkennung im Browser (kostenlos, Bild bleibt auf dem Gerät). Handschrift weiter über iPhone Live Text.
- Riverpod 3 (Übergangs-Import `legacy.dart` für StateNotifier).
- Startbild: Wappen genau in der Mitte, mindestens 3 s sichtbar. Einmal am Tag 3D-Startanimation (Three.js, ``app/tool/intro3d/``): Wagen mit % sammelt auf grüner Route Angebote bei Märkten ein, Wappen schwingt am Ende ein, Zoom-Fade in die App (PR #65 + #66, live).
- Ausgabenbuch: Bons als Ausgabe (Endpreis, Positionen), Monat, Markt, Warengruppe (PR #61, live).
- Tabs neu: Liste · Karte · Angebote · Ausgaben · Profil. Meine Apps als Karten-Leiste „Deine Karten“ oben im Angebote-Tab, Ausgaben als eigener Tab (PR #63).
- Testlauf Angebotsquellen (12.12.): REWE, ALDI SÜD, Netto, Rossmann blocken Server-Abrufe (403/Schutzseite), Lidl-API nur Onlineshop ohne Lebensmittel, dm per robots.txt gesperrt. reverse-api-engineer bringt keinen Vorteil: [[2026-12-12 Angebotsquellen Testlauf]]
- Produktauswahl mit „Anpassen“: Antippen legt nur das Ding an („Skyr“), „Anpassen“ führt Stufe für Stufe über Marke → Sorte → Größe (PR #67, live)
- Übernehmen-Knopf liest den 30-Tage-Tiefstpreis mit, Warnung bei Scheinangeboten (PR #68, live)
- Preisverlauf für den Angebotsmelder (2 Jahre): Tabelle, Funktion und App live seit 12.12. (PR #69): [[Preisverlauf]]
- Angebote-Tab: Scheinangebote ans Ende, Rabatt ehrlich gegen den 30-Tage-Tiefstpreis (Branch `claude/loop-scheinangebote`)
- Wegplaner mit Tageslimit je Konto (40 Straßenwege-Planungen, 30 Adresssuchen) und Schlüsselprüfung: alles in Ordnung, Carto-Key auf die Domain beschränkt (Branch `claude/karten-tageslimit`)
- Kettenangebote automatisch über PrijsProfeet (ALDI Süd, mit Key 4 weitere Ketten), Server-Teil gemergt (PR #76)
- Prospekte im Angebote-Tab: Kettenangebote mit Filter, Suche und Link PrijsProfeet (PR #77)
- Bon-Postfach: eBons per Mail-Weiterleitung ins Konto, Server (PR #78) und App (PR #79) gemergt, Einrichten offen
- Gemeinschaftspreise: Bonpreise teilen mit Einwilligung, nur gebündelt lesbar, Server-Teil fertig (Branch `claude/loop-gemeinschaftspreise`)
- Gemeinschaftspreise in der App: Schalter im Profil, Teilen nach dem Bon, Median im Optimierer (PR #81)
- Offene Preise: täglicher Abgleich mit Open Prices (DE, 30 Tage), Server-Teil (PR #82)
- Live geschaltet 18.12.: Migrationen 0002–0005, Funktionen kettenangebote, bon-eingang, offene-preise, Secret für das Bon-Postfach. Google-Skript im Projekt-Gmail offen
- Offene Preise in der App: sichere Zuordnung zum Katalog, Rang nach Gemeinschaftspreis (PR #83, gemergt)
- Karte deutschlandweit: 41.343 Läden aus OSM als Kacheln, geladen je Ausschnitt; kein Zusammenfassen mehr, unter Zoom 11 nur Hinweis, Läden gestaffelt nach Vorliebe und Größe, Marker je Kette (ALDI Nord/SÜD getrennt). iPhone-Test offen (PR #84, gemergt, live)
- Start ohne Ruckler: 3D-Startanimation im Web Worker, Wappen erst nach dem ersten App-Bild, Messschalter `?messung=1` (PR #85, live, läuft gut)
- Bons in Gruppen aufteilen: Positionen auf eine Person, mehrere oder alle, Salden, „wer zahlt wem“, Ausgleiche; Tankbelege mit Liter und €/l (PR #86, live). Dazu Gruppenübersicht mit Ring und Gruppenrechte (Owner schaltet „nur Admins“), PR #87, live. Migrationen eingespielt (25.12.), Praxistest mit zwei Konten offen
- Liste kennt 788 Alltagsartikel (Klöße, Fleischteile, Wurst, Regionales), Vorschläge genauer, falsche Preise bei ähnlichen Namen weg (PR #90, live)
- **Die App heißt Korbi:** neues Logo (zwinkernder Korb), Icons, Startbild, Farben Marineblau und Elfenbein statt Grün (PR #92, live): [[2026-12-26 App heißt Korbi]]
- Korbi springt beim Start aus dem Wagen und zwinkert, runder Schriftzug, glatte Kanten, eigene Icons für Nudelsorten (PR #93, gemergt)
- Datenschutz: Nutzungsmessung nur mit Zustimmung, keine Dateien mehr von Google oder jsDelivr, Löschfristen nach Zeitplan. Neu: Ausgaben-Auszug (PDF, Tabelle) und „Meine Daten herunterladen“ (PR #96, live, Migration eingespielt)
- **Neuer Name Korbster** statt Korbi: Schriftzug, Startbild, alle Texte (Branch `claude/korbster`): [[2026-12-26 App heißt Korbster]]
- Impressum und Datenschutz als eigene Seiten, sichtbar sobald die Angaben als Repo-Secrets gesetzt sind (Branch `claude/impressum-datenschutz`): [[2026-12-26 Impressum und Datenschutz]]
- Echte Preise: Herkunft an jedem Preis, faire Empfehlung, kompakter Preisspeicher, verlässlicher Tageslauf (Branch `claude/echte-preise`, nicht live)
- Prospekte: Lidl und Kaufland automatisch, übrige per PDF, aus dem Projekt `prospekt_pipeline` für alle Konten, nur Anzeige (PR #103, nicht live)
- Neue Einkaufsliste: großer Korb zum Start, farbige Körbe je Warengruppe, eigene Bilder für alle 788 Artikel (Branch `claude/einkaufsliste-design-d`): [[Einkaufsliste mit Korb und eigenen Bildern]]
- Offene Preise: geprüfte Strichcodes je Katalogprodukt, 92 statt 81 Artikel zugeordnet (Branch `claude/loop-ean-zuordnung`)
- Letzte Session: [[2026-12-30 Strichcodes im Katalog]]

## Offene Baustellen
- [[Supabase-Anbindung]] – mittel, in Arbeit (live, offen nur noch das Backup)
- [[Live-Scraper]] – ersetzt durch Übernehmen-Knopf
- [[Produktauswahl mit Anpassen]] – hoch, in Arbeit (Schritt 1–4 und 5 A live, 5 C in PR #72)
- [[Angebotsmelder]] – mittel, in Arbeit (Schritt 2 live, Push offen)
- [[Lidl-Prospekte]] – mittel, in Arbeit (gebaut, Einspielen offen)
- [[Läden RLP und Arbeitsroute]] – mittel, in Arbeit (Schritt 1–5 fertig, ganz Deutschland)
- [[Ausgaben und Kosten teilen]] – mittel, in Arbeit (Schritt A live, B großteils fertig, C offen)
- [[Mobile-Builds]] – niedrig

Alle Baustellen, Entscheidungen und Sessions als Tabelle: [[Übersicht.base|Übersicht]]

## Wissen
- [[Architektur]] · [[Stolperfallen]] · [[Arbeitsablauf]]

## Ordner
`Baustellen/` · `Entscheidungen/` · `Sessions/` · `Wissen/` · `_Vorlagen/`
