import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sensor_widgets/domain/chart/chart_color.dart';
import 'package:sensor_widgets/domain/chart/time_axis_ticks.dart';
import 'package:sensor_widgets/domain/models/chart_style.dart';

/// Paints a history line chart with optional value-dependent line color
/// (vertical gradient), filled area, grid, axis labels and min/max markers.
class HistoryChartPainter extends CustomPainter {
  final List<double> values;

  /// Point times; with `showAxes` they place the points by time and add a
  /// time axis (same ticks and layout rule as the native widgets).
  final List<DateTime>? timestamps;

  /// Offset for the time labels; defaults to the device offset at the last point.
  final int? utcOffsetMinutes;
  final ChartStyle style;
  final Color lineColor;
  final Color labelColor;
  final Color gridColor;

  /// Font family of the axis labels; canvas text does not inherit the theme.
  final String? labelFontFamily;

  /// Height reserved below the line for the time labels (as on Android).
  static const double timeAxisHeight = 16;

  /// Horizontal room per time label (as on Android).
  static const double pxPerTimeLabel = 90;

  const HistoryChartPainter({
    required this.values,
    required this.style,
    required this.lineColor,
    required this.labelColor,
    required this.gridColor,
    this.timestamps,
    this.utcOffsetMinutes,
    this.labelFontFamily,
  });

  /// Time labels `(x, text)` for points at [timestamps] drawn between [left]
  /// and [right]: 2 to 4 labels depending on the width.
  static List<(double, String)> timeAxisLabels({
    required List<DateTime> timestamps,
    required double left,
    required double right,
    required int utcOffsetMinutes,
  }) {
    final startMs = timestamps.first.millisecondsSinceEpoch;
    final endMs = timestamps.last.millisecondsSinceEpoch;
    if (endMs <= startMs) return const [];
    final width = right - left;
    return [
      for (final tick in TimeAxisTicks.compute(
        startMs: startMs,
        endMs: endMs,
        maxTicks: (width / pxPerTimeLabel).floor().clamp(2, 4),
        utcOffsetMinutes: utcOffsetMinutes,
      ).ticks)
        (
          left + width * (tick.epochMs - startMs) / (endMs - startMs),
          tick.label,
        ),
    ];
  }

  /// Times usable for the time layout: one per value, strictly increasing.
  List<DateTime>? get _times {
    final t = timestamps;
    if (!style.showAxes || t == null || t.length != values.length) return null;
    for (var i = 1; i < t.length; i++) {
      if (!t[i].isAfter(t[i - 1])) return null;
    }
    return t;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final times = _times;

    var minValue = values.reduce((a, b) => a < b ? a : b);
    var maxValue = values.reduce((a, b) => a > b ? a : b);
    final dataMin = minValue;
    final dataMax = maxValue;
    if (maxValue == minValue) {
      minValue -= 1;
      maxValue += 1;
    }

    final left = style.showAxes ? 34.0 : 6.0;
    final bottom = size.height - 6.0 - (times != null ? timeAxisHeight : 0);
    const top = 6.0;
    final right = size.width - 6.0;
    final width = right - left;
    final height = bottom - top;

    double xAt(int i) {
      if (times == null) return left + width * i / (values.length - 1);
      final start = times.first.millisecondsSinceEpoch;
      final span = times.last.millisecondsSinceEpoch - start;
      return left + width * (times[i].millisecondsSinceEpoch - start) / span;
    }

    double yAt(double v) =>
        bottom - height * (v - minValue) / (maxValue - minValue);

    if (style.showGrid) {
      final gridPaint = Paint()
        ..color = gridColor
        ..strokeWidth = 1;
      for (var i = 0; i <= 3; i++) {
        final y = top + height * i / 3;
        canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
      }
    }

    final gradient = buildGradient(
      style.colorStops,
      minValue: minValue,
      maxValue: maxValue,
    );
    ui.Gradient? shaderWith(int alpha) {
      if (gradient == null) return null;
      return ui.Gradient.linear(Offset(0, bottom), const Offset(0, top), [
        for (final c in gradient.colors) Color(c).withAlpha(alpha),
      ], gradient.positions);
    }

    final linePath = Path()..moveTo(xAt(0), yAt(values.first));
    for (var i = 1; i < values.length; i++) {
      linePath.lineTo(xAt(i), yAt(values[i]));
    }

    if (style.fillArea) {
      final fillPath = Path.from(linePath)
        ..lineTo(xAt(values.length - 1), bottom)
        ..lineTo(xAt(0), bottom)
        ..close();
      final fillPaint = Paint()..style = PaintingStyle.fill;
      final shader = shaderWith(0x59);
      if (shader != null) {
        fillPaint.shader = shader;
      } else {
        fillPaint.color = lineColor.withAlpha(0x40);
      }
      canvas.drawPath(fillPath, fillPaint);
    }

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = style.lineWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final lineShader = shaderWith(0xFF);
    if (lineShader != null) {
      linePaint.shader = lineShader;
    } else {
      linePaint.color = lineColor;
    }
    canvas.drawPath(linePath, linePaint);

    if (style.markMinMax) {
      final minIndex = values.indexOf(dataMin);
      final maxIndex = values.indexOf(dataMax);
      canvas.drawCircle(
        Offset(xAt(minIndex), yAt(dataMin)),
        style.lineWidth + 1.5,
        Paint()..color = lineColor,
      );
      canvas.drawCircle(
        Offset(xAt(maxIndex), yAt(dataMax)),
        style.lineWidth + 1.5,
        Paint()..color = lineColor,
      );
    }

    if (style.showAxes) {
      _label(canvas, dataMax.toStringAsFixed(1), const Offset(0, top - 4));
      _label(canvas, dataMin.toStringAsFixed(1), Offset(0, bottom - 10));
    }

    if (times != null) {
      final labels = timeAxisLabels(
        timestamps: times,
        left: left,
        right: right,
        utcOffsetMinutes:
            utcOffsetMinutes ?? times.last.toLocal().timeZoneOffset.inMinutes,
      );
      for (final (x, text) in labels) {
        final painter = _textPainter(text, maxWidth: 60);
        final dx = (x - painter.width / 2).clamp(
          0.0,
          (size.width - painter.width).clamp(0.0, size.width),
        );
        painter.paint(canvas, Offset(dx, bottom + 3));
      }
    }
  }

  TextPainter _textPainter(String text, {required double maxWidth}) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: labelColor,
            fontSize: 9,
            fontFamily: labelFontFamily,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);

  void _label(Canvas canvas, String text, Offset offset) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: labelColor,
          fontSize: 9,
          fontFamily: labelFontFamily,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 32);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant HistoryChartPainter oldDelegate) =>
      !listEquals(values, oldDelegate.values) ||
      !listEquals(timestamps, oldDelegate.timestamps) ||
      utcOffsetMinutes != oldDelegate.utcOffsetMinutes ||
      style != oldDelegate.style ||
      lineColor != oldDelegate.lineColor ||
      labelColor != oldDelegate.labelColor ||
      gridColor != oldDelegate.gridColor ||
      labelFontFamily != oldDelegate.labelFontFamily;
}
