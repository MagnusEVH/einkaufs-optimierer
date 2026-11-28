---
type: entscheidung
status: gilt
datum: 2026-11-28
tags: [entscheidung]
---
# Angebotsmelder nutzt marktguru inoffiziell

**Kontext:** Der Angebotsmelder soll melden, wenn ein gemerktes Produkt (z. B. Monster) in der Nähe im Angebot ist. Eine offene Schnittstelle gibt es in Deutschland nicht. kaufDA hat keine bekannte Schnittstelle. marktguru hat eine interne, die man mit den Schlüsseln von marktguru.de nutzen kann (Community-Pakete). Die Sicherheitsprüfung von Claude Code hat den Zugriff als „unberechtigt“ blockiert.

**Entscheidung:** Magnus hat sich am 28.11. bewusst dafür entschieden (Option 2), mit AGB-Risiko. Alternativen waren: offiziell um Partnerzugang bitten, oder nur eigene Quellen (Übernehmen-Knopf, Bon).

**Folgen:**
- Wenig anfragen: einmal am Tag je Marke und PLZ, gemeinsam für alle Konten, 1,5 s Pause; Suchen 30 pro Stunde und Konto
- Quelle in der App nennen („Daten: marktguru, ohne Gewähr“)
- Kann jederzeit brechen (Seite oder Schlüssel ändern sich) → Funktion meldet Fehler in `offer_melder_runs.note`
- Bei Widerspruch von marktguru sofort abschalten (GitHub Action stoppen, Funktion löschen)
- Später: offiziellen Zugang anfragen
