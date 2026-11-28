---
type: baustelle
status: erledigt
prioritaet: niedrig
modell: mittel
aktualisiert: 2026-11-28
tags: [baustelle]
---
# CI-Analyze-Gate

`flutter analyze` läuft nicht im CI-Gate. Flutter-Version ist nicht fixiert (`stable`, aktuell 3.50.1). Seit 3.47 meldet analyze `material.dart` als veraltet (Info, in jeder Datei).

## Nächste Schritte
- [x] Infos ignorieren (`--no-fatal-infos`), 21 Hinweise bleiben – 2026-11-28
- [x] `flutter analyze --no-fatal-infos` im Gate – 2026-11-28
- [x] Flutter 3.50.1 fest – 2026-11-28
