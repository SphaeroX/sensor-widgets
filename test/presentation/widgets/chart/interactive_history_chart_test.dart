import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/models/chart_style.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/widgets/chart/interactive_history_chart.dart';

SensorDataPoint p(int minute, double value) => SensorDataPoint(
  timestamp: DateTime(2026, 12, 1, 12).toUtc().add(Duration(minutes: minute)),
  value: value,
  field: 'iaq',
);

void main() {
  final points = [p(0, 31), p(30, 100), p(60, 1), p(90, 40)];

  Future<void> pump(
    WidgetTester tester, {
    List<SensorDataPoint>? data,
    ValueChanged<int?>? onSelectionChanged,
    DateTime? selectedTime,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 240,
              child: InteractiveHistoryChart(
                points: data ?? points,
                unit: 'IAQ',
                decimalPlaces: 0,
                style: const ChartStyle(fillArea: true, showGrid: true),
                onSelectionChanged: onSelectionChanged,
                selectedTime: selectedTime,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Offset chartPoint(WidgetTester tester, double fx) {
    final rect = tester.getRect(find.byKey(InteractiveHistoryChart.plotKey));
    return Offset(rect.left + rect.width * fx, rect.center.dy);
  }

  testWidgets('dragging shows time and value of the nearest point', (
    tester,
  ) async {
    final selections = <int?>[];
    await pump(tester, onSelectionChanged: selections.add);

    expect(find.byKey(InteractiveHistoryChart.tooltipKey), findsNothing);

    final gesture = await tester.startGesture(chartPoint(tester, 0.05));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(chartPoint(tester, 0.36));
    await tester.pump();

    final tooltip = find.byKey(InteractiveHistoryChart.tooltipKey);
    expect(tooltip, findsOneWidget);
    expect(
      find.descendant(of: tooltip, matching: find.textContaining('100 IAQ')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tooltip, matching: find.textContaining('12:30')),
      findsOneWidget,
    );
    expect(selections.last, 1);

    await gesture.moveTo(chartPoint(tester, 0.98));
    await tester.pump();
    expect(selections.last, 3);
    expect(
      find.descendant(of: tooltip, matching: find.textContaining('40 IAQ')),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pump();
    expect(find.byKey(InteractiveHistoryChart.tooltipKey), findsNothing);
    expect(selections.last, isNull);
  });

  testWidgets('a horizontal drag scrubs without a long press', (tester) async {
    final selections = <int?>[];
    await pump(tester, onSelectionChanged: selections.add);

    final gesture = await tester.startGesture(chartPoint(tester, 0.02));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveTo(chartPoint(tester, 0.68));
    await tester.pump();

    expect(selections.last, 2);
    await gesture.up();
  });

  testWidgets('an external selected time shows the cursor', (tester) async {
    await pump(tester, selectedTime: p(58, 0).timestamp);
    expect(find.byKey(InteractiveHistoryChart.tooltipKey), findsOneWidget);
    expect(find.textContaining('1 IAQ'), findsOneWidget);
  });

  testWidgets('shows a time axis', (tester) async {
    await pump(tester);
    expect(find.byKey(InteractiveHistoryChart.timeAxisKey), findsOneWidget);
  });

  testWidgets('describes the chart for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(
      find.bySemanticsLabel(RegExp(r'Min 1 IAQ.*Max 100 IAQ.*40 IAQ')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('fewer than two points show a hint instead of a chart', (
    tester,
  ) async {
    await pump(tester, data: [p(0, 5)]);
    expect(
      find.text('Zu wenige Messpunkte für einen Verlauf.'),
      findsOneWidget,
    );
    expect(find.byKey(InteractiveHistoryChart.plotKey), findsNothing);
  });
}
