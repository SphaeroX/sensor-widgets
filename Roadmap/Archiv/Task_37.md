# Task_37: Detailansicht für Verlauf, Einzelwert und Aggregat

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt. Beachte zusätzlich die `AGENTS.md` im Projekt-Root (striktes TDD, keine neuen Dependencies).
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_37.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

`WidgetDetailScreen` zeigt für `history_chart`, `single_value` und `aggregate`: Titel, aktuellen Wert, Zeitraum-Chips, den interaktiven Chart und die Statistik des sichtbaren Zeitraums. Erreichbar über den Deep-Link (Task_34) und über die Dashboard-Karte.

## Kontext & Abhängigkeiten

- **Voraussetzung:** Task_34–36.

## Umfang

**Gehört dazu:**

- `lib/presentation/screens/detail/widget_detail_screen.dart`: AppBar mit Titel und Bearbeiten-Aktion (öffnet `WidgetEditorScreen`); Kopf mit großem Wert und Einheit (beim Scrubben: Wert und Zeit des Cursors); Chips `1h · 6h · 24h · 7d · 30d`; Chart; Statistik-Zeile (Min/Max mit Uhrzeit, Ø); Pull-to-Refresh; Lade-, Fehler- und Leerzustand mit Neu-laden-Button.
- Aggregat: Referenzlinie für den Wert der `aggregateFunction` des Widgets (min/max/mean) im gewählten Zeitraum.
- Dashboard: Ein sichtbarer Einstieg „Verlauf“ auf jeder Widget-Karte öffnet die Detailansicht. Das bestehende Verhalten (Tipp → Editor) bleibt erhalten, damit bestehende Tests unverändert gelten.
- Lokalisierung DE/EN in `lib/l10n/app_*.arb`.

**Gehört nicht dazu:**

- Typ-spezifische Overlays für Gauge, Lampe, Multi-Value (Task_38).

## Umsetzungsschritte

1. Datei in `RUN_Task_37.md` umbenennen.
2. Widget-Tests mit Fake-Daten: Zustände, Chip-Wechsel lädt neuen Zeitraum, Scrubbing ändert den Kopfwert, Statistik korrekt, Bearbeiten-Navigation.
3. Implementierung, l10n, `flutter gen-l10n`.

## Tests

Tests liegen permanent im Projekt-Testverzeichnis: `test/` (spiegelt `lib/`), `integration_test/`, `android/app/src/test/` und `ios/` (siehe `docs/testing.md`). Es gilt TDD: erst fehlschlagender Test, dann Code.

- `test/presentation/screens/detail/widget_detail_screen_test.dart`
- Dashboard-Test ergänzt (Verlauf-Einstieg → Detail).

## Akzeptanzkriterien

- [x] Die drei Typen zeigen eine bedienbare Detailansicht in Hell und Dunkel.
- [x] Bestehende Dashboard- und Editor-Tests unverändert grün.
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

- **Umgesetzt (und Abweichungen vom Plan):** `WidgetDetailScreen` mit Bereichs-Chips, Kopfwert, Chart, Statistik, Pull-to-Refresh, Fehler/Leer mit Retry, Bearbeiten-Aktion; Aggregat zeigt Funktion über den Zeitraum + Referenzlinie. Dashboard-Einstieg als erster Menüeintrag „Verlauf anzeigen“ (Karten-Tipp öffnet weiter den Editor, damit bestehende Tests gelten). Mehrere Serien werden schon untereinander gezeigt (Grundlage für Task_38).
- **Learnings & Stolpersteine:** `historyDetailProvider.overrideWith((ref, request) async => ...)` ist der einfache Weg, die Ansicht in Tests zu füttern. Der Handler-Test aus Task_34 brauchte diesen Override im Setup (Detailansicht lädt jetzt echte Daten, sonst endloser Spinner und `pumpAndSettle`-Timeout); die Prüfungen blieben unverändert. Lint `use_null_aware_elements` will `?element` statt `if (x != null) x`.
- **Wichtige Entscheidungen und ihre Gründe:** Tooltip im Chart aus, der Wert steht beim Scrubben groß im Kopf (kein doppeltes Anzeigen). Auswahl je Serie (`Map<String,int>`), damit Task_38 den Cursor synchronisieren kann.
- **Auswirkungen auf Folge-Tasks:** Task_38 erweitert `_SeriesSection` um Overlays je Typ und ersetzt die Einzel-Auswahl bei Multi-Value durch eine gemeinsame Zeit (`selectedTime`).
- **Hinweise zu Tests und Befehlen:** `flutter test test/presentation/screens/detail test/presentation/screens/dashboard`
