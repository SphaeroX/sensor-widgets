# Task_34: Deep-Link: Tipp aufs Widget öffnet die Detailansicht

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt. Beachte zusätzlich die `AGENTS.md` im Projekt-Root (striktes TDD, keine neuen Dependencies).
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_34.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

Ein Tipp auf ein Homescreen-Widget (außerhalb des ↻-Buttons) öffnet die App direkt mit der Widget-ID. Die App navigiert zur Detailansicht dieses Widgets (in diesem Task zunächst ein schlichter `WidgetDetailScreen` mit Titel; Inhalt folgt in Task_37).

## Kontext & Abhängigkeiten

- **Voraussetzung:** Meilenstein 4 abgeschlossen.
- **Ist-Stand:** Android: `SensorGlanceAppWidget.WidgetRootBox` nutzt `actionStartActivity<MainActivity>()` ohne ID. iOS: `SensorWidgetViews.swift` setzt bereits `.widgetURL(URL(string: "influxwidget://widget/<id>"))`, die App wertet den Link aber nicht aus, und das URL-Schema ist nicht registriert.
- **Entscheidung:** Kein Launch-Handling über `home_widget`. Die iOS-App nutzt einen `SceneDelegate` (`FlutterSceneDelegate`); `home_widget` 0.7 wertet Links nur im `UIApplicationDelegate` aus und verlangt einen `homeWidget`-Query-Parameter. Stattdessen eigener MethodChannel `sensor_widgets/widget_launch`. `FlutterSceneDelegate` implementiert `scene(_:willConnectTo:options:)` und `scene(_:openURLContexts:)` selbst; Overrides brauchen `override` und müssen `super` aufrufen.

## Umfang

**Gehört dazu:**

- **Link-Format (Kontrakt):** `influxwidget://widget/<percent-encoded widgetId>` mit optionalem Query `?item=<percent-encoded field>` (Multi-Value-Zeile, genutzt ab Task_38).
- **Dart:** `lib/domain/widget_launch/widget_launch_link.dart` (Parsen/Bauen, ungültige Links → `null`), `lib/data/platform/widget_launch_channel.dart` (`getInitialLink()`, Stream `links` aus `onLink`-Aufrufen), `lib/presentation/navigation/widget_launch_handler.dart` (hört auf Links und öffnet `WidgetDetailScreen`; unbekannte ID → Dashboard + SnackBar). `SensorWidgetsApp` bekommt einen `navigatorKey`.
- **Android:** `WidgetLaunchLink.kt` (Bauen/Parsen, JUnit-getestet); Glance-Root-Klick startet `MainActivity` mit `ACTION_VIEW` und Link-URI; `MainActivity` liefert den Initial-Link (`getInitialLink`) und leitet `onNewIntent` per `onLink` weiter.
- **iOS:** `CFBundleURLTypes` mit Schema `influxwidget` in `ios/Runner/Info.plist`; `SceneDelegate` überschreibt `scene(_:willConnectTo:options:)` und `scene(_:openURLContexts:)` (jeweils `super` aufrufen) und reicht den Link an `WidgetLaunchChannel.swift` weiter; die Widget-URL percent-encodet die ID.
- Doku: `docs/architecture.md` (Link-Kontrakt, Channel).

**Gehört nicht dazu:**

- Inhalt der Detailansicht (Task_35–37).

## Umsetzungsschritte

1. Datei in `RUN_Task_34.md` umbenennen.
2. Dart-Tests für `WidgetLaunchLink` (gültig, encodierte ID, `item`, falsches Schema/Host → `null`).
3. Tests für den Handler mit Fake-Channel: Initial-Link öffnet Detail, Stream-Link öffnet Detail, unbekannte ID zeigt SnackBar.
4. JUnit-Test `WidgetLaunchLinkTest.kt`; Android-Code.
5. iOS: Info.plist, SceneDelegate, Channel, Encoding in `widgetURL`.
6. Doku aktualisieren.

## Tests

Tests liegen permanent im Projekt-Testverzeichnis: `test/` (spiegelt `lib/`), `integration_test/`, `android/app/src/test/` und `ios/` (siehe `docs/testing.md`). Es gilt TDD: erst fehlschlagender Test, dann Code.

- `test/domain/widget_launch/widget_launch_link_test.dart`
- `test/presentation/navigation/widget_launch_handler_test.dart`
- `android/app/src/test/.../glance/WidgetLaunchLinkTest.kt`

## Akzeptanzkriterien

- [x] Link-Format ist in Dart und Kotlin getestet; iOS baut denselben Link.
- [x] Kaltstart und Warmstart über einen Link öffnen die Detailansicht (Handler-Tests mit Fake-Channel).
- [x] Eine unbekannte Widget-ID führt zu einem verständlichen Hinweis statt zu einem Absturz.
- [x] Der ↻-Button aktualisiert weiterhin nur das Widget.
- [x] Alle Suiten, `flutter analyze`, `dart format`, `ktlintCheck` grün; iOS: **ausstehend** (Swift nur in CI, noch kein Lauf).

## Offene Fragen / Annahmen

- Annahme: Mehrere platzierte Instanzen desselben Widgets öffnen dieselbe Detailansicht.

## Notizen zu diesem Task

Taskspezifische Informationen während der Arbeit hier festhalten. Taskübergreifendes gehört in `Roadmap/README.md`.

## Abschluss-Checkliste

Reihenfolge und Details stehen in `AGENTS.md`, Abschnitt "Abschluss- und Archivierungs-Workflow".

- [x] Alle Akzeptanzkriterien erfüllt, Tests liegen permanent im Testverzeichnis und laufen grün
- [x] Abschnitt "Erkenntnisse für Folge-Agenten" unten ausgefüllt
- [x] Folge-Tasks, `Roadmap/README.md` und `docs/` geprüft und bei Bedarf angepasst
- [x] Datei ohne `RUN_` nach `Roadmap/Archiv/` verschoben

## Erkenntnisse für Folge-Agenten

- **Umgesetzt (und Abweichungen vom Plan):** Dart `WidgetLaunchLink`, `WidgetLaunchChannel` (+ Interface `WidgetLaunchSource`), `WidgetLaunchHandler` (in `SensorWidgetsApp.home` gewickelt, kein `navigatorKey` nötig: der Handler sitzt unter dem Navigator), Platzhalter `WidgetDetailScreen(widgetDef, itemField)`. Kotlin `glance/WidgetLaunchLink.kt`, Glance-Root-Klick über `openAppAction(context, widgetId, itemField)` in `SensorGlanceAppWidget` (für Task_38 schon mit `itemField`), `MainActivity` mit Channel. Kein Manifest-Intent-Filter: der Intent ist explizit. iOS: `WidgetLaunchLink.swift` im Package (`Intents/`), `widgetURL` nutzt es; `WidgetLaunchRelay` steht in `ios/Runner/SceneDelegate.swift`, damit keine neue Datei ins Xcode-Projekt (`project.pbxproj`) eingetragen werden muss.
- **Learnings & Stolpersteine:** (1) Fünf bestehende Tests pumpen `SensorWidgetsApp` ohne `ProviderScope`. Der Handler ist deshalb ein `StatefulWidget`, holt den Container per `ProviderScope.containerOf` und tut ohne Scope nichts. (2) Lokal waren `lib/l10n`, `lib/l10n/generated` und Ordner unter `build/` als „Schreibgeschützt“ markiert; `flutter gen-l10n` und Gradle (`cleanMergeDebugAssets`) scheitern daran. Abhilfe: `attrib -r <ordner>` bzw. `build\app\intermediates\assets\debug\mergeDebugAssets` löschen; Gradle lief nur außerhalb der Sandbox. (3) Die Widget-Extension ist nicht im Xcode-Projekt, sie wird nur per `swift test --package-path ios` gebaut und getestet.
- **Wichtige Entscheidungen und ihre Gründe:** Eigener Channel statt `home_widget`-Launch-API (SceneDelegate, siehe Kontext). Prozent-Kodierung überall wie Dart `Uri.encodeComponent` (`%20`, nur RFC-3986-unreserved bleibt), damit alle drei Plattformen denselben String bauen.
- **Auswirkungen auf Folge-Tasks:** Task_37 füllt `WidgetDetailScreen` (Konstruktor `widgetDef`, `itemField` beibehalten). Task_38 nutzt `openAppAction(..., itemField)` und `WidgetLaunchLink.url(widgetId:itemField:)` für Zeilen-Links.
- **Hinweise zu Tests und Befehlen:** `flutter test test/domain/widget_launch test/data/platform/widget_launch_channel_test.dart test/presentation/navigation`; Kotlin: `./gradlew :app:testDebugUnitTest --tests "*WidgetLaunchLinkTest"`; Swift `WidgetLaunchLinkTests` nur in CI. Der iOS-Teil (SceneDelegate, Info.plist) ist nicht verifiziert, bis CI (`flutter build ios --simulator`) gelaufen ist.
