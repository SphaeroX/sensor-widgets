# Task_36: Interaktiver Chart (Scrubbing, Tooltip, Zeitachse)

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt. Beachte zusätzlich die `AGENTS.md` im Projekt-Root (striktes TDD, keine neuen Dependencies).
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_36.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

Ein Flutter-Widget `InteractiveHistoryChart`, über das der Nutzer mit dem Finger fährt (gedrückt halten oder horizontal ziehen): senkrechte Linie, Punkt auf der Kurve und Anzeige mit Datum/Uhrzeit und Wert. Unter dem Chart steht eine Zeitachse mit Uhrzeiten.

## Kontext & Abhängigkeiten

- **Voraussetzung:** Task_35 (`DetailSeries`).
- **Entscheidung (Nutzer):** Kein `fl_chart`; eigener `CustomPainter` nach dem Vorbild von `HistoryChartPainter`. Keine neue Dependency.

## Umfang

**Gehört dazu:**

- `lib/domain/chart/chart_geometry.dart` (rein, testbar): X-Position aus dem Zeitstempel (zeitproportional, nicht nach Index), `nearestIndex(points, x)`, Y-Skalierung.
- `lib/domain/chart/time_axis_ticks.dart` (rein, testbar): Tick-Schrittweite aus einer festen Leiter (`5m, 10m, 15m, 30m, 1h, 2h, 3h, 6h, 12h, 1d, 2d, 7d`), kleinster Schritt mit höchstens `maxTicks` Ticks; Ticks auf ganzen Vielfachen in Lokalzeit (UTC-Offset als Parameter); Label `HH:mm` (Schritt < 1 Tag) bzw. `dd.MM.` (≥ 1 Tag). Gemeinsame Fixture `fixtures/chart/time_axis_cases.json` (auch für Task_39 in Kotlin/Swift).
- `lib/presentation/widgets/chart/interactive_history_chart.dart` + Painter: Linie mit Farbverlauf aus `chartStyle`, Fläche, Raster, Y-Labels, Zeitachse; Overlay-Schnittstelle (Bänder, Referenzlinie, Phasen) für Task_37/38; Scrubbing mit Einrasten am nächsten Punkt, `HapticFeedback.selectionClick` beim Punktwechsel; Callback `onSelectionChanged(index?)` und optional extern gesteuerter Cursor (`selectedTime`) für synchrone Cursor (Task_38).
- Barrierefreiheit: `Semantics`-Beschreibung (Zeitraum, Min/Max, letzter Wert).
- Zeitformat in der Anzeige lokalisiert über `intl` (bereits Dependency), z. B. „Di. 14:35“.

**Gehört nicht dazu:**

- Screen und Zeitraum-Wahl (Task_37). Native Widgets (Task_39).

## Umsetzungsschritte

1. Datei in `RUN_Task_36.md` umbenennen.
2. Fixture + Tests für `TimeAxisTicks`; Tests für `ChartGeometry`.
3. Widget-Tests: Ziehen zeigt Tooltip mit richtigem Wert und Zeit, Loslassen blendet aus, Callback liefert Index, leere Serie bzw. ein Punkt zeigt einen Hinweis statt abzustürzen.
4. Implementierung.

## Tests

Tests liegen permanent im Projekt-Testverzeichnis: `test/` (spiegelt `lib/`), `integration_test/`, `android/app/src/test/` und `ios/` (siehe `docs/testing.md`). Es gilt TDD: erst fehlschlagender Test, dann Code.

- `test/domain/chart/time_axis_ticks_test.dart` (liest `fixtures/chart/time_axis_cases.json`)
- `test/domain/chart/chart_geometry_test.dart`
- `test/presentation/widgets/chart/interactive_history_chart_test.dart`

## Akzeptanzkriterien

- [x] Scrubbing zeigt Zeit und Wert des nächsten Punkts; Lücken in der Zeitreihe werden zeitproportional dargestellt.
- [x] Zeitachse mit sinnvollen, nicht überlappenden Labels (Fixture-getestet).
- [x] Suiten und Linter grün.

## Offene Fragen / Annahmen

- Pinch-Zoom ist bewusst nicht Teil dieses Meilensteins (die Zeitraum-Chips reichen).

## Notizen zu diesem Task

Taskspezifische Informationen während der Arbeit hier festhalten. Taskübergreifendes gehört in `Roadmap/README.md`.

## Abschluss-Checkliste

Reihenfolge und Details stehen in `AGENTS.md`, Abschnitt "Abschluss- und Archivierungs-Workflow".

- [x] Alle Akzeptanzkriterien erfüllt, Tests liegen permanent im Testverzeichnis und laufen grün
- [x] Abschnitt "Erkenntnisse für Folge-Agenten" unten ausgefüllt
- [x] Folge-Tasks, `Roadmap/README.md` und `docs/` geprüft und bei Bedarf angepasst
- [x] Datei ohne `RUN_` nach `Roadmap/Archiv/` verschoben

## Erkenntnisse für Folge-Agenten

- **Umgesetzt (und Abweichungen vom Plan):** `TimeAxisTicks` + Fixture `fixtures/chart/time_axis_cases.json` (7 Fälle inkl. negativem Offset und leerem Bereich), `ChartGeometry`, `InteractiveHistoryChart` mit `ChartOverlays` (Bänder, Referenzlinien, Zeitspannen, feste Min/Max) schon für Task_37/38. Y-Werte stehen links in einer eigenen 44-px-Spalte (`valueAxisWidth`), der Plot (`plotKey`) deckt genau den Zeitbereich ab.
- **Learnings & Stolpersteine:** Long-Press und horizontaler Drag teilen sich die Gesten-Arena: ohne Bewegung gewinnt nach 500 ms der Long-Press, mit Bewegung der Drag. Beides ruft dieselbe `_touch`-Logik. `num.clamp` liefert `num`, für `Positioned.left` `.toDouble()` nötig.
- **Wichtige Entscheidungen und ihre Gründe:** Ticks über festen UTC-Offset (Offset am Ende des Bereichs) statt Zeitzonen-Datenbank, damit Kotlin und Swift exakt dasselbe rechnen können. Tooltip und Zeitachse sind Flutter-`Text`-Widgets (testbar), Linie/Raster/Overlays Canvas.
- **Auswirkungen auf Folge-Tasks:** Task_37 nutzt `onSelectionChanged` für den Kopfwert und `ChartOverlays(lines: ...)` für die Aggregat-Linie. Task_38: `bands` (Gauge), `spans` + `lines` (Lampe), `selectedTime` für den synchronen Multi-Value-Cursor. Task_39 portiert `TimeAxisTicks` 1:1 nach Kotlin/Swift (gleiche Leiter, `ceil`/`floor`-Division).
- **Hinweise zu Tests und Befehlen:** `flutter test test/domain/chart test/presentation/widgets/chart`
