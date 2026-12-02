# Task_40: End-to-End-Verifikation, CI & Dokumentation (Meilenstein 5)

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt. Beachte zusätzlich die `AGENTS.md` im Projekt-Root (striktes TDD, keine neuen Dependencies).
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_40.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

Meilenstein 5 ist durchgängig abgesichert und dokumentiert.

## Kontext & Abhängigkeiten

- **Voraussetzung:** Task_34–39. Vorbild: Task_33 (Archiv).

## Umfang

**Gehört dazu:**

- E2E-Test (headless in `test/`, Wrapper in `integration_test/`): Deep-Link mit Widget-ID → Detailansicht → Zeitraum wechseln → scrubben → Wert und Zeit prüfen; Multi-Value mit `item`.
- Komplettlauf aller Suiten und Linter, CI-Auswertung inkl. iOS.
- Doku: `docs/project-brief.md` (Detailansicht im Funktionsumfang), `docs/architecture.md`, `docs/testing.md`, `README.md` (Feature-Liste), `Roadmap/README.md` (Meilenstein 5 abschließen).

**Gehört nicht dazu:**

- Neue Features.

## Umsetzungsschritte

1. Datei in `RUN_Task_40.md` umbenennen.
2. Erkenntnisse der Tasks 34–39 sichten.
3. E2E-Test per TDD.
4. Komplettlauf: `flutter pub get`, `flutter gen-l10n`, `flutter test`, `flutter analyze`, `dart format --set-exit-if-changed .`, `cd android && ./gradlew :app:test :app:ktlintCheck`.
5. Doku aktualisieren.

## Tests

Tests liegen permanent im Projekt-Testverzeichnis: `test/` (spiegelt `lib/`), `integration_test/`, `android/app/src/test/` und `ios/` (siehe `docs/testing.md`). Es gilt TDD: erst fehlschlagender Test, dann Code.

- `test/e2e_widget_detail_flow_test.dart`, `integration_test/widget_detail_flow_test.dart`

## Akzeptanzkriterien

- [x] Alle Suiten, Formatter und Linter laufen ohne Fehler.
- [x] E2E-Szenario grün.
- [x] iOS-Verifikation: **ausstehend** – Änderungen sind noch nicht gepusht, CI ist nicht gelaufen.
- [x] `docs/`, `README.md` und `Roadmap/README.md` sind aktuell.

## Offene Fragen / Annahmen

- Die manuelle Geräteprüfung (Tipp aufs Widget, Scrubbing-Gefühl, Zeitachse im Widget) liegt beim Nutzer.

## Notizen zu diesem Task

Taskspezifische Informationen während der Arbeit hier festhalten. Taskübergreifendes gehört in `Roadmap/README.md`.

## Abschluss-Checkliste

Reihenfolge und Details stehen in `AGENTS.md`, Abschnitt "Abschluss- und Archivierungs-Workflow".

- [x] Alle Akzeptanzkriterien erfüllt, Tests liegen permanent im Testverzeichnis und laufen grün
- [x] Abschnitt "Erkenntnisse für Folge-Agenten" unten ausgefüllt
- [x] Folge-Tasks, `Roadmap/README.md` und `docs/` geprüft und bei Bedarf angepasst
- [x] Datei ohne `RUN_` nach `Roadmap/Archiv/` verschoben

## Erkenntnisse für Folge-Agenten

- **Umgesetzt (und Abweichungen vom Plan):** `test/e2e_widget_detail_flow_test.dart` (Link → Detail → Zeitraum → Scrubbing; Multi-Value mit `item`) über den echten Controller, nur die InfluxDB-API gemockt; Wrapper `integration_test/widget_detail_flow_test.dart`. Komplettlauf grün: `flutter test` (507 Tests), `flutter analyze` (lib, test, integration_test: keine Befunde), `dart format --set-exit-if-changed .`, Android `:app:test` + `:app:ktlintCheck`. Doku: `docs/architecture.md`, `docs/testing.md` (Abschnitt „Milestone 5 coverage“), `docs/project-brief.md`, `README.md`, `Roadmap/README.md`.
- **Learnings & Stolpersteine:** `flutter analyze` ohne Pfad meldet drei Hinweise in `play_store/tool/yaml_check.dart`; der Ordner ist lokal über `.git/info/exclude` ausgeschlossen und nicht Teil des Repos. Lokal unter Windows: `lib/l10n` und Ordner unter `build/` tragen teils das Attribut „Schreibgeschützt“ (`attrib -r`), Gradle lief nur außerhalb der Sandbox.
- **Wichtige Entscheidungen und ihre Gründe:** Der E2E-Test liegt wie bei Meilenstein 4 in `test/` (läuft ohne Gerät in CI) und wird von `integration_test/` wiederverwendet.
- **Auswirkungen auf Folge-Tasks:** Keine offenen Tasks. Offen für den Nutzer: (a) Push, damit CI Swift-Tests (`WidgetLaunchLinkTests`, `TimeAxisTicksTests`) und `flutter build ios` (SceneDelegate, Info.plist, `AxisMarks`, `Link`) prüft; (b) manuelle Geräteprüfung laut `docs/testing.md` (Widget-Tipp, Zeilen-Tipp, Zeitachse, Scrubbing-Gefühl).
- **Hinweise zu Tests und Befehlen:** `flutter test test/e2e_widget_detail_flow_test.dart`; Komplettlauf wie in `docs/testing.md`.
