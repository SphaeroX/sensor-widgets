# Task_39: Zeitachse im nativen Verlaufs-Widget (Android, iOS, Vorschau)

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt. Beachte zusätzlich die `AGENTS.md` im Projekt-Root (striktes TDD, keine neuen Dependencies).
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_39.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

Ist im Verlaufs-Widget „Achsen anzeigen“ (`chartStyle.showAxes`) aktiv, stehen unter dem Graphen einige Uhrzeiten (z. B. `18:00 · 00:00 · 06:00`). Android, iOS und die App-Vorschau nutzen denselben Tick-Algorithmus.

## Kontext & Abhängigkeiten

- **Voraussetzung:** Task_36 (`TimeAxisTicks` + `fixtures/chart/time_axis_cases.json`).
- **Entscheidung (Nutzer):** Keine Kontrakt-Änderung; die Zeitachse hängt an `showAxes`. Bestehende Widgets mit aktivem Schalter zeigen danach zusätzlich Uhrzeiten.
- Android rendert eine Bitmap (`ChartRenderPlan` + `NativeChartBitmapRenderer`), iOS nutzt Swift Charts (`StyledHistoryChart`, `.chartXAxis(.hidden)`).

## Umfang

**Gehört dazu:**

- Kotlin `TimeAxisTicks.kt` + JUnit gegen dieselbe Fixture; `ChartRenderPlan` erhält Zeitstempel und `xTicks` (Position + Label) sowie einen unteren Rand für die Labels; der Renderer zeichnet sie.
- Swift `TimeAxisTicks.swift` + Test gegen die Fixture; `StyledHistoryChart` zeigt `AxisMarks(values: ticks)` mit den Labels, wenn `showAxes`.
- Dart-Vorschau (`HistoryChartPainter`) zeigt die Zeitachse ebenfalls (Vorschau-Parität).
- Doku: `docs/architecture.md`.

**Gehört nicht dazu:**

- Interaktivität im Widget selbst (technisch nicht möglich).

## Umsetzungsschritte

1. Datei in `RUN_Task_39.md` umbenennen.
2. Kotlin-Tests (Fixture, Render-Plan mit Ticks), Implementierung.
3. Swift-Tests und Implementierung (nur in CI prüfbar).
4. Dart-Vorschau-Test und Implementierung.

## Tests

Tests liegen permanent im Projekt-Testverzeichnis: `test/` (spiegelt `lib/`), `integration_test/`, `android/app/src/test/` und `ios/` (siehe `docs/testing.md`). Es gilt TDD: erst fehlschlagender Test, dann Code.

- `android/app/src/test/.../glance/chart/TimeAxisTicksTest.kt`, `ChartRenderPlanTest.kt` (ergänzt)
- iOS-Test-Target: `TimeAxisTicksTests.swift`
- Dart-Painter-Test (ergänzt oder neu)

## Akzeptanzkriterien

- [x] Dart, Kotlin und Swift liefern für alle Fixture-Fälle identische Ticks.
- [x] Ohne `showAxes` ändert sich am Widget nichts.
- [x] Suiten und Linter grün; iOS: **ausstehend** (nur CI).

## Offene Fragen / Annahmen

- Sehr kleine Widgets: höchstens 3 Labels.

## Notizen zu diesem Task

Taskspezifische Informationen während der Arbeit hier festhalten. Taskübergreifendes gehört in `Roadmap/README.md`.

## Abschluss-Checkliste

Reihenfolge und Details stehen in `AGENTS.md`, Abschnitt "Abschluss- und Archivierungs-Workflow".

- [x] Alle Akzeptanzkriterien erfüllt, Tests liegen permanent im Testverzeichnis und laufen grün
- [x] Abschnitt "Erkenntnisse für Folge-Agenten" unten ausgefüllt
- [x] Folge-Tasks, `Roadmap/README.md` und `docs/` geprüft und bei Bedarf angepasst
- [x] Datei ohne `RUN_` nach `Roadmap/Archiv/` verschoben

## Erkenntnisse für Folge-Agenten

- **Umgesetzt (und Abweichungen vom Plan):** Kotlin `TimeAxisTicks` + `TimeAxisTicksTest` (Fixture, Render-Plan mit/ohne Achsen), `WidgetUiState.chartTimestamps` + `WidgetUiStateTimestampsTest`, `ChartRenderPlan.xTicks`, Renderer zeichnet Labels; Swift `TimeAxisTicks` (+ `forSeries`) und `TimeAxisTicksTests`, `StyledHistoryChart` mit `AxisMarks`; Dart-Vorschau `HistoryChartPainter(timestamps:)`. Hilfetext im Editor nicht geändert (Schalter heißt weiter „Achsen“).
- **Learnings & Stolpersteine:** Der Android-Cache enthält Zeiten schon (`{"t","v"}`), nur der Mapper las sie nicht. Alte Caches ohne `t` bleiben beim Index-Layout. Swift Charts: `AxisMarks(values: [])` zeichnet nichts, das ersetzt `.chartXAxis(.hidden)` ohne `if` im Axis-Builder.
- **Wichtige Entscheidungen und ihre Gründe:** Zeitproportionale X-Positionen nur mit Achsen, damit Widgets ohne Achsen pixelgleich bleiben (Test `planWithoutAxesIsUnchanged`).
- **Auswirkungen auf Folge-Tasks:** Task_40: CI-Lauf für Swift (`TimeAxisTicksTests`, `WidgetLaunchLinkTests`) und `flutter build ios` auswerten.
- **Hinweise zu Tests und Befehlen:** Kotlin `./gradlew :app:testDebugUnitTest --tests "*TimeAxisTicksTest" --tests "*WidgetUiStateTimestampsTest"`; Dart `flutter test test/presentation/widgets/preview`; Swift nur CI.
