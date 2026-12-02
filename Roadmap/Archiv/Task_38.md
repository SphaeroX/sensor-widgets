# Task_38: Detailansicht für Gauge, Indikatorlampe und Multi-Value

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt. Beachte zusätzlich die `AGENTS.md` im Projekt-Root (striktes TDD, keine neuen Dependencies).
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_38.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

Die übrigen Typen bekommen Overlays, die ihre Bedeutung im Verlauf sichtbar machen:

- `gauge_bar`: Farbzonen (`thresholds`, `min`/`max`) als horizontale Hintergrundbänder.
- `indicator_lamp`: Schwellenlinie; Zeiträume, in denen die Bedingung erfüllt war („an“), schattiert; Liste der Schaltzeitpunkte („an um 14:35“, „aus um 16:10“).
- `multi_value`: ein kleiner Chart pro Zeile untereinander mit **synchronem Cursor** (eine Zeitposition, alle Werte). Ein Tipp auf eine Zeile im nativen Widget öffnet direkt diese Zeile (`?item=` aus Task_34); sie wird hervorgehoben und nach oben gescrollt.

## Kontext & Abhängigkeiten

- **Voraussetzung:** Task_37.

## Umfang

**Gehört dazu:**

- `lib/domain/chart/threshold_segments.dart` (rein): Ein-/Aus-Phasen und Schaltzeitpunkte aus Punkten + `ThresholdRule`.
- Overlays im `InteractiveHistoryChart` (Bänder, Referenzlinie, Phasen).
- Multi-Value-Layout mit gemeinsamem Cursor-Zustand.
- Native: Android Glance – Multi-Value-Zeilen bekommen eigene Klick-Links mit `item`; iOS – `Link` je Zeile (in `.systemMedium`/`.systemLarge`; in `.systemSmall` bleibt der Widget-Link).

**Gehört nicht dazu:**

- Kontrakt-Änderungen.

## Umsetzungsschritte

1. Datei in `RUN_Task_38.md` umbenennen.
2. Tests für `ThresholdSegments` (inkl. `lessThan`, Grenzwerte, leere Serie).
3. Widget-Tests: Gauge-Bänder vorhanden, Lampen-Phasen und Schaltliste, Multi-Value mit synchronem Cursor, `item`-Hervorhebung.
4. JUnit-Test für den Zeilen-Link; Android- und iOS-Umsetzung.

## Tests

Tests liegen permanent im Projekt-Testverzeichnis: `test/` (spiegelt `lib/`), `integration_test/`, `android/app/src/test/` und `ios/` (siehe `docs/testing.md`). Es gilt TDD: erst fehlschlagender Test, dann Code.

- `test/domain/chart/threshold_segments_test.dart`
- `test/presentation/screens/detail/widget_detail_screen_types_test.dart`
- `android/app/src/test/.../glance/WidgetLaunchLinkTest.kt` (ergänzt)

## Akzeptanzkriterien

- [x] Alle 6 Widget-Typen haben eine sinnvolle Detailansicht.
- [x] Die Lampen-Phasen stimmen mit `ThresholdRule.matches` überein.
- [x] Suiten und Linter grün; iOS: **ausstehend** (nur CI).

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

- **Umgesetzt (und Abweichungen vom Plan):** `ThresholdPhases`, `gaugeBands` (`lib/domain/chart/threshold_segments.dart`), Overlays je Typ in `_SeriesSection._overlays`, Schaltliste der Lampe, gemeinsamer Cursor (`_selectedTime`) und `itemField`-Hervorhebung in `WidgetDetailScreen`. Native Zeilen-Links: Android `MultiValueView` (Glance-`clickable` je Zeile), iOS `rowLink` in `MultiValueWidgetView`. Kein eigener JUnit-Test für den Zeilen-Klick: Glance-Composables sind ohne Robolectric nicht testbar, das Link-Format deckt `WidgetLaunchLinkTest` (mit `item`) ab.
- **Learnings & Stolpersteine:** Die iOS-Widgets färben Zonen mit der ersten passenden Regel *mit Farbe*; `gaugeBands` macht es genauso. Der Map-Schlüssel der Android-Multi-Value-Zeilen ist schon das Feld der Zeile.
- **Wichtige Entscheidungen und ihre Gründe:** Ein gemeinsamer Zeitpunkt statt Index pro Serie, weil die Zeilen unterschiedliche Zeitstempel haben können; jede Serie sucht ihren nächsten Punkt (`ChartGeometry.nearestIndexForTime`).
- **Auswirkungen auf Folge-Tasks:** Task_40 testet den End-to-End-Weg Link → Detail inkl. `item`.
- **Hinweise zu Tests und Befehlen:** `flutter test test/domain/chart/threshold_segments_test.dart test/presentation/screens/detail`; Android `./gradlew :app:ktlintCheck :app:testDebugUnitTest`; iOS nur CI.
