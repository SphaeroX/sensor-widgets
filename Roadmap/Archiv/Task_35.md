# Task_35: Daten-Layer der Detailansicht (Zeitraum, Intervall, Statistik)

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt. Beachte zusätzlich die `AGENTS.md` im Projekt-Root (striktes TDD, keine neuen Dependencies).
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_35.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

Ein Service liefert für **jeden** Widget-Typ die Zeitreihe(n) für einen frei wählbaren Zeitraum, inklusive Formel-Pipeline, und berechnet die Statistik (Min, Max, Mittelwert, letzter Wert) für die Anzeige.

## Kontext & Abhängigkeiten

- **Voraussetzung:** Task_34.
- **Relevantes Vorwissen:** `WidgetsController.fetchPreviewData` lädt bereits Verlaufsdaten für `history_chart` (mit und ohne Formel, `gapPolicy`). `DurationUtils.effectiveBucketInterval` begrenzt auf `maxBuckets = 300`.

## Umfang

**Gehört dazu:**

- `DurationUtils.detailBucketInterval(timeRange)`: Intervall für etwa 240 Punkte (nie mehr als `maxBuckets`).
- `lib/domain/models/detail_series.dart`: `DetailSeries` (`key`, `label`, `unit`, `decimalPlaces`, `points`, `bucketErrors`) und `SeriesStats` (`min`, `max`, `mean`, `latest`, bei min/max mit Zeitstempel), inklusive `SeriesStats.of(points)`.
- `lib/domain/services/history_detail_service.dart`: wandelt die Definition je Typ in Verlaufsabfragen um (`copyWith(type: historyChart, timeRange, aggregationInterval)`). Einzeltypen ergeben eine Serie, `multi_value` eine Serie pro Item (Formel-Items über deren Formel). Der bestehende Lade-Code wird wiederverwendet, keine doppelte Query-Logik.
- `lib/presentation/controllers/history_detail_controller.dart`: Riverpod-Provider pro (Definition, Zeitraum) mit Lade-, Daten- und Fehlerzustand.
- Zeitraum-Optionen: `1h`, `6h`, `24h`, `7d`, `30d`; Default ist der `timeRange` des Widgets, sonst `24h`.

**Gehört nicht dazu:**

- UI (Task_36/37). Kontrakt-Änderungen.

## Umsetzungsschritte

1. Datei in `RUN_Task_35.md` umbenennen.
2. Tests für `detailBucketInterval` und `SeriesStats`.
3. Tests für den Service mit gemocktem API-Client: Einzelfeld, Formel, Multi-Value inkl. Formel-Item, Fehlerfall.
4. Provider-Tests.

## Tests

Tests liegen permanent im Projekt-Testverzeichnis: `test/` (spiegelt `lib/`), `integration_test/`, `android/app/src/test/` und `ios/` (siehe `docs/testing.md`). Es gilt TDD: erst fehlschlagender Test, dann Code.

- `test/core/utils/duration_utils_test.dart` (ergänzt)
- `test/domain/models/detail_series_test.dart`
- `test/domain/services/history_detail_service_test.dart`

## Akzeptanzkriterien

- [x] Alle 6 Typen liefern mindestens eine Serie; die Abfragen nutzen den gewählten Zeitraum.
- [x] Formel-Widgets nutzen die Formel-Pipeline inkl. `gapPolicy`.
- [x] Fehler werden als lesbarer Zustand geliefert, nie still verschluckt; der Token erscheint nie im Text.
- [x] Suiten und Linter grün.

## Offene Fragen / Annahmen

- Keine.

## Notizen zu diesem Task

Taskspezifische Informationen während der Arbeit hier festhalten. Taskübergreifendes gehört in `Roadmap/README.md`.

## Abschluss-Checkliste

Reihenfolge und Details stehen in `AGENTS.md`, Abschnitt "Abschluss- und Archivierungs-Workflow".

- [x] Alle Akzeptanzkriterien erfüllt, Tests liegen permanent im Testverzeichnis und laufen grün
- [x] Abschnitt "Erkenntnisse für Folge-Agenten" unten ausgefüllt
- [x] Folge-Tasks, `Roadmap/README.md` und `docs/` geprüft und bei Bedarf angepasst
- [x] Datei ohne `RUN_` nach `Roadmap/Archiv/` verschoben

## Erkenntnisse für Folge-Agenten

- **Umgesetzt (und Abweichungen vom Plan):** `DurationUtils.detailBucketInterval` + `detailTargetBuckets`, `DetailRange`, `SeriesStats`, `DetailSeries` (`lib/domain/models/detail_series.dart`), reine Abbildung `buildDetailQueries` (`lib/domain/services/history_detail_queries.dart`) statt eines Service mit eigenem IO, und `historyDetailProvider` (`lib/presentation/controllers/history_detail_controller.dart`). Kein eigener Notifier: ein `FutureProvider.family` pro (Widget, Zeitraum) reicht; Neu-Laden über `ref.invalidate`.
- **Learnings & Stolpersteine:** `WidgetsController` muss vor `fetchPreviewData` gebaut sein (`await ref.read(widgetsControllerProvider.future)`), sonst sind die `late`-Felder leer. `WidgetDefinition` hat kein `==`; `HistoryDetailRequest` vergleicht deshalb per `toJson`.
- **Wichtige Entscheidungen und ihre Gründe:** Laden über den vorhandenen Vorschau-Pfad (`fetchPreviewData` mit `history_chart`-Definition), damit Formeln, `gapPolicy` und Fehlertexte genau wie in Editor-Vorschau und Dashboard funktionieren. Fehler pro Serie statt Gesamtfehler (Multi-Value).
- **Auswirkungen auf Folge-Tasks:** Task_37/38 lesen `historyDetailProvider(HistoryDetailRequest(widget: ..., range: ...))` und invalidieren ihn für Pull-to-Refresh. Für die Aggregat-Referenzlinie reicht `DetailSeries.stats` (min/max/mean des Zeitraums).
- **Hinweise zu Tests und Befehlen:** `flutter test test/core/utils/duration_utils_test.dart test/domain/models/detail_series_test.dart test/domain/services/history_detail_queries_test.dart test/presentation/controllers/history_detail_controller_test.dart`
