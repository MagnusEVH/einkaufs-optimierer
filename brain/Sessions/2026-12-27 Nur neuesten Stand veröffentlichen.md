---
type: session
datum: 2026-12-27
agent: Claude Code
prs: []
tags: [session, deploy]
---
# 2026-12-27 – Nur neuesten Stand veröffentlichen

## Erledigt
- Nach dem Merge von #100, #101 und #102 kurz nacheinander war der Stand von #100 online. Mit einem neuen Lauf auf `main` behoben.
- `deploy_gh_pages.yml`: `build` prüft am Ende, ob der Commit noch der neueste ist. Nur dann startet `deploy`.

## Offen
- Beim nächsten Mal mit mehreren schnellen Merges ansehen, ob ältere Läufe `deploy` überspringen.

## Gelernt
- [[Stolperfallen]]: Alter Stand geht nach mehreren Merges online

Branch: `claude/deploy-nur-neuester`
