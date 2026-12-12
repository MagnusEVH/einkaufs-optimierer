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

## Runde 3: echtes 3D (Three.js)
- Szene in [intro3d.js](../../app/tool/intro3d/intro3d.js), mit esbuild gebündelt nach `app/web/intro3d.js` (549 KB, gzip 141 KB, nur benötigte Three.js-Teile). Bauen: `cd app/tool/intro3d && npm ci && npm run build`. Three.js 0.187.0 (MIT)
- Wagen aus Chromstreben (Umgebungslicht über RoomEnvironment), grüner Griff, Gummiräder; Prozentzeichen massiv aus Soft-Touch-Kunststoff (Clearcoat, Sheen), federt in drei Achsen nach; Federung nickt beim Bremsen; weicher Kontaktschatten
- Minimalistische Einkaufsstraße: matte Läden mit leuchtenden Schaufenstern und Markisen, Mittellinie, Nebel als Tiefenwirkung. Straße, Läden und Windlinien (eine Zeichnung) ziehen mit Parallax vorbei
- Kamera tief und leicht nach oben gerichtet; Hoch- und Querformat getrennt abgestimmt (Sichtwinkel, Neigung, Straßenbreite)
- Ringe und alter Spinner entfernt, Fahrt startet sofort. Wappen während der Fahrt unsichtbar, schwingt beim Abbremsen per Warp ein, dann zieht das Startbild nach oben weg
- Notfall: Lädt das Modul nicht binnen 2,5 s oder fehlt WebGL, kommt das bisherige Startbild
- Geprüft im Browser (Quer- und Hochformat 390×690) und im Release-Build
- Keine echte Tiefenunschärfe (Nachbearbeitung wäre zu schwer für den Start), stattdessen Nebel

## Runde 4: Designer-Finish
- Statt Häuser-Tunnel: je Seite 3 freistehende Pavillons (abgerundet, verschiedene Höhen, Sockel, Dachplatte, großes Schaufenster mit warmem Glow, Markise), dazwischen Bäume in Pflanzkästen, niedrige Mauern, Poller, Laternen
- Echte weiche Schatten (Schattenkarte), tiefe Sonne schräg von vorn links: Schatten laufen diagonal über Gehweg und Straße. Satter Kontaktschatten unter jedem Rad, Umgebungsverdeckung als Bodenflecken
- Chrom hochglänzend, Prozentzeichen satinierter Lack in Wappenrot mit goldener Lichtkante (Sheen) plus Gegenlicht; Griff in Burgund
- Palette aus dem Wappen: Creme, Stein, Rot, Burgund, Gold
- Schriftzug groß (26–34 px, fett, enges Tracking) mit kleiner Rot-Gold-Linie, Wappen mit feinem Schlagschatten, beides höher mit Luft über dem Wagen. Warp-Einschwingen weicher und länger (1,6 s)
- Weicher Nebel (FogExp2) in Creme und heller Horizont statt spitzer Straße
- Gelernt: Umgebungslicht (RoomEnvironment) für die ganze Szene überstrahlt alle Schatten auf matten Flächen. Spiegelungen deshalb nur je Material (Chrom, Lack, Bronze). Nach Änderung der Schattenkamera `updateProjectionMatrix()` aufrufen. `PCFSoftShadowMap` gibt es in Three.js 0.187 nicht mehr
- Geprüft im Browser (Quer- und Hochformat 390×700) und im Release-Build. Paket 145 KB gezippt

## Runde 5: Feinschliff (Branch `claude/startanimation-feinschliff`)
- Kein Aufblitzen: Ob die Animation läuft, entscheidet ein Skript im Seitenkopf (Klasse `intro` an `<html>`), das Overlay steht ab dem ersten Bild. 3D-Modul per `modulepreload` sofort geladen, Notfall nach 4 s
- Takt über `THREE.Timer` (deltaTime; `THREE.Clock` ist in 0.187 veraltet), Pixeldichte höchstens 1,5
- Wappen ohne SVG-Filter: CSS-Keyframes mit Neigung (rotateX/Y), Scherung und Federn, nur transform/opacity
- Märkte unterscheidbar: Markisen und leuchtende Ladenschilder in Rot, Sonnengelb, Tiefblau
- Gläserne Preis-Schilder (−30 %, Bestpreis, ★ Top) ploppen neben den Märkten auf und werden in den Wagen gezogen
- Leuchtende Routenlinie in Tannengrün (#046A38) mittig, helle Impulse laufen voraus
- Bewegung bis zum Schluss: Straße rollt langsam weiter, Kamera schwebt (Dolly, Drift), Prozentzeichen schwebt und dreht sich
- Untertitel „Smarte Preise. Optimierte Route.“, Abschluss als Zoom-Fade (Szene zoomt heran, Overlay blendet aus)
- Geprüft im Browser (Quer- und Hochformat) und im Release-Build

## Offen
- Auf dem iPhone (Home-Bildschirm-App) ansehen, vor allem den Übergang

## Gelernt
- Ein alter Cache-Worker auf einem Testport liefert die alte App aus. Für Startbild-Tests einen frischen Port nehmen
