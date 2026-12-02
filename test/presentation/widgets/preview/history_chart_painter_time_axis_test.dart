import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/models/chart_style.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/controllers/widgets_controller.dart';
import 'package:sensor_widgets/presentation/widgets/preview/history_chart_painter.dart';
import 'package:sensor_widgets/presentation/widgets/preview/widget_live_preview_card.dart';

class _TextCanvas extends Fake implements Canvas {
  int texts = 0;

  @override
  void drawPath(Path path, Paint paint) {}

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {}

  @override
  void drawCircle(Offset c, double radius, Paint paint) {}

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) => texts++;
}

/// Time axis in the app preview (Task_39), same ticks as the native widgets.
void main() {
  // 2026-12-01T00:00Z .. 06:00Z with a gap between 01:00 and 05:00.
  final start = DateTime.utc(2026, 12, 1);
  final times = [
    start,
    start.add(const Duration(hours: 1)),
    start.add(const Duration(hours: 5)),
    start.add(const Duration(hours: 6)),
  ];
  const values = [10.0, 20.0, 30.0, 40.0];

  test('time axis labels sit on time-proportional positions', () {
    final labels = HistoryChartPainter.timeAxisLabels(
      timestamps: times,
      left: 34,
      right: 294,
      utcOffsetMinutes: 0,
    );

    expect(labels.map((l) => l.$2), ['00:00', '06:00']);
    expect(labels.first.$1, 34);
    expect(labels.last.$1, 294);
  });

  test('painting with axes and times adds the time labels', () {
    int texts(ChartStyle style, List<DateTime>? stamps) {
      final canvas = _TextCanvas();
      HistoryChartPainter(
        values: values,
        timestamps: stamps,
        utcOffsetMinutes: 0,
        style: style,
        lineColor: Colors.blue,
        labelColor: Colors.black,
        gridColor: Colors.grey,
      ).paint(canvas, const Size(300, 120));
      return canvas.texts;
    }

    final axesOnly = texts(const ChartStyle(showAxes: true), null);
    expect(texts(const ChartStyle(showAxes: true), times), axesOnly + 2);
    expect(texts(const ChartStyle(), times), 0);
  });

  testWidgets('the preview card hands the point times to the painter', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: WidgetLivePreviewCard(
            widgetDef: const WidgetDefinition(
              id: 'w',
              type: WidgetType.historyChart,
              title: 'IAQ',
              connectionId: 'c',
              measurement: 'm',
              field: 'f',
              chartStyle: ChartStyle(showAxes: true),
            ),
            previewData: WidgetPreviewData(
              historyPoints: [
                for (var i = 0; i < 4; i++)
                  SensorDataPoint(
                    timestamp: times[i],
                    value: values[i],
                    field: 'f',
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final paint = tester.widget<CustomPaint>(
      find.byKey(const Key('history_chart_canvas')),
    );
    expect((paint.painter! as HistoryChartPainter).timestamps, times);
  });
}
