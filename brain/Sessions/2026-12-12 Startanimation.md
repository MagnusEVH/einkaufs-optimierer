---
type: session
datum: 2026-12-12
agent: Claude Code (Opus 5.5)
prs: []
tags: [session]
---
# 2026-12-12 – Startanimation einmal am Tag

Branch `claude/startanimation`.

## Erledigt
- [index.html](../../app/web/index.html): Startanimation (SVG + CSS, keine Videodatei), Dauer an einem Reel orientiert (ca. 4,4 s)
  - Ringe zeichnen sich ums Wappen, Wappen und Schriftzug blenden ein (Wappen unverändert, bleibt in der Mitte)
  - Straße und Laden bauen sich unter dem Schriftzug auf, Einkaufswagen mit „%“ fährt hinein, Ladentür leuchtet
  - Übergang: Startbild zieht sich per `clip-path` in die Ladentür zusammen, darunter die Liste
- Nur beim ersten Start des Tages (`localStorage` `eo_intro_day`), sonst das bisherige Startbild (3 s, Ausblenden). Nicht bei „Bewegung reduzieren“. `?intro=1` erzwingt sie zum Testen
- Geprüft im Browser (statisch, `flutter-first-frame` von Hand ausgelöst): Ablauf, Übergang, Container danach entfernt, zweiter Start ohne Animation

## Offen
- Auf dem iPhone (Home-Bildschirm-App) ansehen, vor allem den Übergang
- Mit echtem Flutter-Build prüfen

## Gelernt
- Ein alter Cache-Worker auf einem Testport liefert die alte App aus. Für Startbild-Tests einen frischen Port nehmen
