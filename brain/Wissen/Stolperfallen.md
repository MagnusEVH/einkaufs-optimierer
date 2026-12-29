---
type: wissen
aktualisiert: 2026-11-22
tags: [wissen, stolperfalle]
---
# Stolperfallen

- **`$$` in JavaScripts `String.replace`** wird zu `$` → SQL-Funktionsrümpfe (`as $$`) gehen kaputt, wenn man Migrationen per Skript ersetzt. Ersatz als Funktion übergeben (`s.replace(a, () => b)`) oder mit dem Edit-Werkzeug ändern.
- **`raise exception` in Postgres-Funktionen** rollt alles in der Transaktion zurück, auch eingetragene Fehlversuche → Fehlversuch speichern und `null` zurückgeben, nicht werfen (`accept_invitation`).
- **Flutter Web in Cloud-Sessions:** Canvaskit kommt standardmäßig von `gstatic.com`, das hier blockiert ist → `flutter build web --no-web-resources-cdn`.
- **Schriftgewicht 600 im Web** wird künstlich fett gerendert (die Schrift hat keinen 600-Schnitt) und wirkt wie 700 → im Theme 400/500 nutzen. Kräftiger: `AppText.strong` (echter Schnitt) mit Gewicht 500; variable Schrift Fredoka nur über `FontVariation`, nie über `fontWeight`.
- **Flutter ist in Cloud-Sessions nicht vorinstalliert:** SDK-Tarball von `storage.googleapis.com` laden (erreichbar), in den Scratchpad entpacken.
- **`flutter pub get` ändert `pubspec.lock`** (neuere Flutter-Version) → vor dem Commit zurücksetzen, falls nicht gewollt.
- **GitHub Pages Re-run:** früher „Multiple artifacts named github-pages“ – behoben, siehe [[Pages-Deploy in eigenem Job]].
- **PR-Check „1/2“** ist normal: bei PRs läuft nur `test`, Deploy wird übersprungen.
- **`WalletService` hält statischen Zustand** → Tests in `wallet_service_test.dart` sind reihenfolgeabhängig.
- **ListTile in dekoriertem Container** wirft im Test eine Assertion → `Material` statt `Container` als Hintergrund.
- **Branches bauen aufeinander auf**, wenn mehrere `AGENTS.md` ändern → Merge-Reihenfolge beachten.
- **CRLF-Zeilenenden** in einigen Dart-Dateien → mehrzeilige Ersetzungen per Skript schlagen fehl, dort gezielt editieren.
- **Angebotspreis über Katalogpreis** in `live_scraped_offers_rlp.json` (z. B. REWE Spaghetti) → Optimierer nimmt den niedrigeren Preis; Tests nur mit echten Rabatten.
- **Optimierer ändert Freitext-Zuordnung**: `matchedProduct` wird mit Bio-/Marken-Präferenz neu ermittelt, Fallback ist das gespeicherte Produkt.
- **`flutter_secure_storage` im Web** verliert Daten, wenn beim ersten Start parallel geschrieben wird (Schlüssel ohne Sperre) → App-Daten liegen in `shared_preferences`. Im Test `SharedPreferences.setMockInitialValues({})` + `PreferencesStorage.simulateReload()`.
- **Git Bash und `--base-href`**: MSYS macht aus `/einkaufs-optimierer/` einen Windows-Pfad → `MSYS_NO_PATHCONV=1 flutter build web …`.
- **Bookmarklet-Platzhalter** `__APP_URL__` steht auch im Kommentar → in `uebernehmen.html` `replaceAll` nutzen.
- **Gespeicherte Händlerseiten in Headless-Chrome** hängen bei `--dump-dom`, weil Bilder und CSS von den (bot-geschützten) Händler-Servern nachgeladen werden → externe URLs vor dem Test entfernen. Echte Händlerseiten nie ins Repo, nur nachgebaute Fixtures.
- **CRLF in `extract.js` und Dart-Dateien**: Skript-Ersetzungen vorher auf 
 normalisieren und danach zurückwandeln.
- **Standortabfrage im Browser** kann ewig auf die Freigabe warten → `LocationService.getCurrentLocation` hat 12 s Zeitgrenze. Widget-Tests deshalb am Ende `tester.pump(Duration(seconds: 13))`.
- **Nur `#…` ändern lädt Flutter nicht neu** → Import-Links (`#import=`) beim Testen von einer anderen Seite aus öffnen.
- **Gespeicherte Händlerseiten testen**: vorher alle `<script>` entfernen (fremder Code), dann `extract.js` mit `__UEBERNEHMEN_TEST__` einsetzen. kaufDA-Prospekte sind nur Bilder, dort findet der Knopf nichts. dm-Kacheln: Text in `[data-dmid="product-tile"] span` (Marke getrennt), sichtbarer Text klebt Marke und Name zusammen.
- **Regex-Backslashes in Node-Einzeilern/Heredocs** gingen beim Einfügen verloren → Regex-Blöcke als Datei schreiben und einfügen, danach Parser-Tests laufen lassen.
- **WebAssembly-Build** bricht bei Paketen mit `dart:html`/`package:js` ab (z. B. `flutter_secure_storage` 9) → `flutter build web --wasm` nach neuen Paketen prüfen.
- **Service Worker** liegt in `app/web/sw.js`; Cache-Name `eo-v1` bei Änderungen an der Cache-Strategie hochzählen. `web/flutter_bootstrap.js` ist eine eigene Vorlage (ohne Flutters Service Worker).
- **Backslashes in Shell-Heredocs** gehen über das Agenten-Werkzeug verloren (Regex, `\n` in JS) → Skripte mit Regex als Datei schreiben (Write) und dann mit `node datei.js` ausführen.

## Service Worker und Flutter-Programm (2026-11-27)
`main.dart.wasm`/`main.dart.js` haben keine Version in der URL. Mit stale-while-revalidate läuft nach einem Deploy noch die alte App (so blieb die alte Suche nach PR #28). Eigene Dateien daher network-first, nur versionierte CDN-URLs cache-first.

## Supabase-Mails und iPhone-PWA (2026-11-27)
- Mail-Vorlagen lassen sich erst mit eigenem SMTP ändern. Ohne SMTP enthalten Bestätigungs- und Reset-Mails nur einen Link, keinen 6-stelligen Code.
- Links aus Mails öffnen auf dem iPhone Safari, nicht die Home-Bildschirm-App. Mit PKCE fehlt dort der Schlüssel, der Link scheitert. Deshalb `AuthFlowType.implicit`: Neues Passwort in Safari setzen, dann in der App anmelden. Bestätigungslinks wirken ohnehin auf dem Server.
- Registrierung ohne gültige Einladung liefert von GoTrue nur `unexpected_failure` / "Database error saving new user" (unser Trigger). Die App übersetzt das.

## Git Bash und `--base-href "/"` (2026-11-27)
Git Bash macht aus `/` einen Windows-Pfad (`E:/GIT/Git/`). Mit `MSYS_NO_PATHCONV=1 flutter build web ...` bauen.

## Passwort-Reset-Link und Apple-Schlüsselbund (2026-11-27)
- Der Reset-Link öffnet die App in Safari frisch, also mit Begrüßung davor. Die Abfrage "Neues Passwort" muss auf App-Ebene hängen (`navigatorKey`), nicht an der Hauptansicht.
- Flutter Web und iOS-Schlüsselbund: Felder in eine `AutofillGroup`, E-Mail mit `AutofillHints.username`, nach Erfolg `TextInput.finishAutofillContext()`. Sonst speichert iOS ein vorgeschlagenes Passwort ohne oder mit falschem Namen.

## App hängt beim Laden (2026-11-27)
Ein alter Cache-Worker (vor PR #29, stale-while-revalidate) kann Programmteile verschiedener Versionen mischen, dann bleibt der Ladekreis stehen. Seit PR #35: Nach 15 s erscheint "Zwischenspeicher leeren und neu laden" (meldet Cache-Worker ab, löscht Caches, lokale Daten bleiben). Supabase-Start hat ein Zeitlimit von 8 s.

- **Supabase-Mail-Links → 404:** Ohne `redirectTo` (bzw. wenn es nicht unter Redirect URLs steht) leitet Supabase auf die Site URL. Auf GitHub Pages muss der Repo-Pfad dabei sein (`/einkaufs-optimierer/`). [[2026-11-28 Mail-Link 404]]
- **Supabase signUp mit schon bestätigter Adresse:** kein Fehler, aber keine Mail (Schutz vor Ausspähen). Erkennbar an `user.identities` leer → App meldet "Konto gibt es schon". [[2026-11-28 Mail-Link 404]]
- **PowerShell-Hilfsfunktion `R`** ruft Invoke-History auf (eingebauter Alias). Hilfsfunktionen nie wie Aliase nennen. [[2026-11-28 Logo Start Dashboard]]
- **CI-Läufe brechen sich ab:** gemeinsame concurrency-Gruppe für alle Läufe bricht wartende PR-Läufe ab. Gruppe nur am deploy-Job. [[2026-11-28 Logo Start Dashboard]]
- **Temp und Caches liegen auf E** (seit 28.11., C ist knapp): Benutzer-Variablen `TEMP`/`TMP` = `E:\Temp`, `PUB_CACHE` = `E:\Caches\pub`, `npm_config_cache` = `E:\Caches\npm`, `PIP_CACHE_DIR`, `GRADLE_USER_HOME` unter `E:\Caches`. Gilt erst für neu gestartete Programme
- **Overpass überlastet (502/504, Abfrage-Zeitlimit):** abends häufig. `scrapers/osm_stores.js` weicht auf Spiegel aus und fragt Läden und Kreisgrenzen getrennt ab. Namens-Regex über ganz RLP nur in einer Zeile. [[2026-11-29 Vorpommern-Greifswald und Zusammenfassen]]
- **SQL: `not (a = x or b in (...))` mit NULL:** Ist `a` NULL, wird der ganze Ausdruck NULL und `if not …` greift nicht – Zugriff durchgelassen. In Rechteprüfungen immer `coalesce(…, false)`. Der RLS-Test „Fremder ändert fremden Einkauf“ hat das gefunden. [[2026-12-02 Ausgabenbuch]]
- **Konto löschen und Trigger:** Die Kaskaden (`household_members` löschen, `participants.user_id` auf NULL) laufen in beliebiger Reihenfolge. Ein Trigger, der über `user_id` sucht, findet die Zeile evtl. nicht mehr. Lieber den Zustand ableiten (`user_id is null` = ehemalig). [[2026-12-02 Ausgabenbuch]]
- **Shell-Heredoc mit JS-Regex:** Über die Bash-Shell gehen Backslashes in Inline-Node-Skripten verloren (`\b`, `\[`). Solche Änderungen mit dem Edit-Werkzeug oder einer Skriptdatei machen. [[2026-12-02 Ausgabenbuch]]
- **Three.js-Startanimation ohne sichtbare Schatten:** Umgebungslicht für die ganze Szene (`scene.environment`) hellt matte Flächen so stark auf, dass Schatten verschwinden. Spiegelungen nur je Material setzen (`envMap`). Nach Änderung der Schattenkamera `updateProjectionMatrix()` aufrufen.
- **Git Bash und `flutter build web --base-href /pfad/`:** Git Bash macht aus `/einkaufs-optimierer/` einen Windows-Pfad. `MSYS_NO_PATHCONV=1` davorsetzen. [[2026-12-25 Karte deutschlandweit]]
- **Overpass: Punkte und Gebäude getrennt ausgeben:** `node.s out;` ist ein Syntaxfehler, richtig `node.s->.n; .n out;`. Für Gebäude `out tags bb` (Umrissbox statt Geometrie). [[2026-12-25 Karte deutschlandweit]]
- **Tests mit festen Angebotsdaten verfallen:** Funktionen, die intern `DateTime.now()` nutzen (z. B. Abgelaufenes aussortieren), lassen Tests mit festen Daten Wochen später scheitern. Immer `now:` durchreichen und im Test fest setzen. [[2026-12-18 Karten-Tageslimit und Schlüsselprüfung]]
- **Dart: Top-Level-`final` startet erst beim ersten Zugriff:** `final sw = Stopwatch()..start();` außerhalb von `main` misst nichts (lazy). Zeitmessung in `main` anlegen. [[2026-12-25 Start ohne Ruckler]]
- **OffscreenCanvas nur einmal übergeben:** Nach `transferControlToOffscreen()` gehört die Leinwand dem Worker. Für den Rückfall auf den Hauptthread eine neue `<canvas>` anlegen. Kein WebGL im Worker (Safari vor 17) meldet erst der Worker selbst → Nachricht `fail`. [[2026-12-25 Start ohne Ruckler]]
- **JS `String.replace` mit `$` im Ersatztext:** `$'`, `$&`, `` $` `` sind Platzhalter (Text nach/des/vor dem Treffer). Ein Regex wie `€$'` im Ersatz kopierte den Rest der Datei hinein. Ersatz als Funktion übergeben: `s.replace(a, () => b)`. [[2026-12-25 Bons in Gruppen aufteilen]]
- **Flutter Web: gezeichnete Kurven haben Treppen:** Dicke, gebogene Linien per `CustomPaint` sind nur grob geglättet. Logos als große PNG mit `FilterQuality.medium` einbinden. [[2026-12-26 Korbis Auftritt und Nudel-Icons]]
- **Flutter-Engine lädt Schriften von Google:** Emojis und Roboto kommen ohne `fontFallbackBaseUrl` von fonts.gstatic.com. Die Dateien in `app/web/fonts/` passen nur zu einer Engine-Version: maßgeblich ist die Version im Deploy-Workflow, nicht die auf dem PC (war 3.47.7 statt 3.50.1). Nach jeder Änderung dort `node app/tool/web_fonts/holen.js`, die CI prüft es. [[2026-12-26 Datenschutz und Auszüge]]
- **Open Prices nur über den Tages-Dump:** `prices.openfoodfacts.org/robots.txt` sperrt `/api/`. Offizieller Weg: Datensatz `openfoodfacts/open-prices` auf Hugging Face. [[2026-12-26 Echte Preise]]
- **Norton auf dem Windows-PC:** signiert HTTPS neu, Python meldet `CERTIFICATE_VERIFY_FAILED`. Lösung: Paket `truststore` (Windows-Zertifikatspeicher), Prüfung nie abschalten.
- **Alter Stand geht nach mehreren Merges online:** Läufe überholen sich. Der Deploy-Workflow prüft deshalb am Ende von `build`, ob es noch der neueste Commit ist. Folge: „Re-run“ eines alten Laufs veröffentlicht nicht mehr, zum Zurückgehen den Commit per `git revert` rückgängig machen. Schlagen beim neuesten Commit die Tests fehl, bleibt die bisherige Version online. [[2026-12-27 Nur neuesten Stand veröffentlichen]]
- **Neue Symbole unsichtbar nach dem Deploy:** `MaterialIcons-Regular.otf` enthält nur benutzte Symbole und ändert sich mit jedem Bau unter gleichem Namen → im Service Worker nie `cacheFirst` für `assets/fonts/` (Test: `backend_tests/test_sw_cache.js`).
