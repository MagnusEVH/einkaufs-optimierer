---
type: session
datum: 2026-12-27
agent: Claude Code (Cloud)
prs: []
tags: [session]
---
# 2026-12-27 – „App öffnen“ auf Android

## Erledigt
- Netto, ALDI SÜD und ALDI Nord öffnen auf Android jetzt Google Play statt den App Store von Apple.
- `androidPackage` ist in `LoyaltyProgram` Pflicht. Ein neues Programm ohne Android-Paket lässt sich nicht mehr bauen.
- Tests: `app/test/app_links_test.dart`

## Offen
- Auf einem Android-Gerät antippen: Netto, ALDI SÜD, ALDI Nord.

## Gelernt
- Paketnamen nur aus dem Google-Play-Eintrag des Händlers nehmen, Herausgeber vergleichen:
  [Netto](https://play.google.com/store/apps/details?id=com.valuephone.vpnetto),
  [ALDI SÜD](https://play.google.com/store/apps/details?id=de.apptiv.business.android.aldi_de),
  [ALDI Nord](https://play.google.com/store/apps/details?id=de.aldiNord.android).

Branch: `claude/nacht-android-app-oeffnen`
