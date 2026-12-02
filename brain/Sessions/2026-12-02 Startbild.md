---
type: session
datum: 2026-12-02
agent: Claude Code (Opus 5.5)
prs: []
tags: [session]
---
# 2026-12-02 – Startbild zentriert, 3 Sekunden

## Erledigt
- [index.html](../../app/web/index.html): Wappen per Flexbox (`inset: 0`) genau in der Mitte, Schriftzug hängt darunter, ohne die Mitte zu verschieben
- Ursachen für das Verrutschen: `100vh` zählt auf dem iPhone die Adressleiste mit (Wappen zu tief), `translate` als eigene CSS-Eigenschaft fehlt in älteren Browsern (Wappen nach rechts)
- Startbild bleibt mindestens 3 s ab Seitenstart (Wunsch Magnus), die App startet darunter schon
- Geprüft im Browser: Mitte auf 0 px genau bei 390×664, 375×553, 430×839, 820×1000. Ausblenden ab 3,0 s, weg nach 3,4 s

## Offen
- Auf dem iPhone (Home-Bildschirm-App) ansehen
