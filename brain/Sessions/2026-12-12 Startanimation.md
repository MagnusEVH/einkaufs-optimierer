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

## Überarbeitung (gleicher Tag, nach Design-Prompt von Magnus)
- Straße und Laden ersetzt: Wagen schießt von unten herein, Federphysik (rAF, leicht unterkritisch), bremst mit Nachwippen
- Plastisches Prozentzeichen (Verlauf, Tiefe, Glanzkante) im Drahtkorb, federt per Trägheit nach (Secondary Motion)
- Fahrtwind: geschwungene Linien, Partikel und Wirbel ziehen nach unten, Deckkraft je Tempo
- Wappen flattert im Wind (SVG `feTurbulence` + `feDisplacementMap`), auch bei Mausbewegung, danach wieder scharf (Filter wird entfernt)
- Körnung, weiches Licht, Schriftzug enger und kräftiger, Wagen mit mehrstufigem Schatten
- Abschluss: Wagen beschleunigt nach oben und zieht das Startbild mit, darunter die Liste (ca. 4,7 s)
- Geprüft im Browser und im Release-Build: Ablauf, Warp an und wieder aus (max. Stärke 15,6), Container entfernt

## Offen
- Auf dem iPhone (Home-Bildschirm-App) ansehen, vor allem den Übergang

## Gelernt
- Ein alter Cache-Worker auf einem Testport liefert die alte App aus. Für Startbild-Tests einen frischen Port nehmen
