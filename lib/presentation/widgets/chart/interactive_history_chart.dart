import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:sensor_widgets/core/utils/number_formatter.dart';
import 'package:sensor_widgets/domain/chart/chart_color.dart';
import 'package:sensor_widgets/domain/chart/chart_geometry.dart';
import 'package:sensor_widgets/domain/chart/time_axis_ticks.dart';
import 'package:sensor_widgets/domain/models/chart_style.dart';
import 'package:sensor_widgets/domain/models/detail_series.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/widgets/chart/chart_overlays.dart';

/// History chart the user scrubs with a finger: long press or horizontal
/// drag shows a cursor with time and value of the nearest point.
class InteractiveHistoryChart extends StatefulWidget {
  static const Key plotKey = Key('interactive_chart_plot');
  static const Key tooltipKey = Key('interactive_chart_tooltip');
  static const Key timeAxisKey = Key('interactive_chart_time_axis');

  /// Width of the value labels left of the plot.
  static const double valueAxisWidth = 44;

  final List<SensorDataPoint> points;
  final String? unit;
  final int? decimalPlaces;
  final ChartStyle? style;
  final ChartOverlays overlays;

  /// Called with the index under the finger, and null when it is lifted.
  final ValueChanged<int?>? onSelectionChanged;

  /// Cursor driven from outside (synchronized charts); a finger wins.
  final DateTime? selectedTime;

  /// Hides the tooltip (e.g. when the screen shows the value elsewhere).
  final bool showTooltip;

  const InteractiveHistoryChart({
    super.key,
    required this.points,
    this.unit,
    this.decimalPlaces,
    this.style,
    this.overlays = ChartOverlays.none,
    this.onSelectionChanged,
    this.selectedTime,
    this.showTooltip = true,
  });

  @override
  State<InteractiveHistoryChart> createState() =>
      _InteractiveHistoryChartState();
}

class _InteractiveHistoryChartState extends State<InteractiveHistoryChart> {
  int? _touchIndex;

  String _value(double v) {
    final text = NumberFormatter.format(v, decimalPlaces: widget.decimalPlaces);
    final unit = widget.unit ?? '';
    return unit.isEmpty ? text : '$text $unit';
  }

  ChartGeometry _geometry(double width, double height) {
    final values = widget.points.map((p) => p.value);
    var lo = values.reduce(math.min);
    var hi = values.reduce(math.max);
    final o = widget.overlays;
    if (o.minValue != null) lo = math.min(lo, o.minValue!);
    if (o.maxValue != null) hi = math.max(hi, o.maxValue!);
    for (final line in o.lines) {
      lo = math.min(lo, line.value);
      hi = math.max(hi, line.value);
    }
    return ChartGeometry(
      points: widget.points,
      left: 0,
      right: width,
      top: 8,
      bottom: height - 4,
      minValue: lo,
      maxValue: hi,
    );
  }

  void _touch(ChartGeometry geometry, double x) {
    final index = geometry.nearestIndex(x);
    if (index == _touchIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _touchIndex = index);
    widget.onSelectionChanged?.call(index);
  }

  void _release() {
    if (_touchIndex == null) return;
    setState(() => _touchIndex = null);
    widget.onSelectionChanged?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.points.length < 2) {
      return Center(
        child: Text(
          l10n.chartTooFewPoints,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    final stats = SeriesStats.of(widget.points)!;
    final locale = Localizations.localeOf(context).toString();
    final semantics = l10n.chartSemantics(
      DateFormat.MMMd(locale)
          .add_Hm()
          .format(widget.points.first.timestamp.toLocal()),
      DateFormat.MMMd(locale)
          .add_Hm()
          .format(widget.points.last.timestamp.toLocal()),
      _value(stats.min.value),
      _value(stats.max.value),
      _value(stats.latest.value),
    );

    return Semantics(
      container: true,
      label: semantics,
      child: ExcludeSemantics(
        child: Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: InteractiveHistoryChart.valueAxisWidth,
                    child: LayoutBuilder(
                      builder: (context, c) => CustomPaint(
                        painter: _ValueAxisPainter(
                          geometry: _geometry(1, c.maxHeight),
                          format: (v) => NumberFormatter.format(
                            v,
                            decimalPlaces: widget.decimalPlaces,
                          ),
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: _plot(context, locale)),
                ],
              ),
            ),
            SizedBox(
              height: 20,
              child: Row(
                children: [
                  const SizedBox(width: InteractiveHistoryChart.valueAxisWidth),
                  Expanded(child: _timeAxis(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _plot(BuildContext context, String locale) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      key: InteractiveHistoryChart.plotKey,
      builder: (context, constraints) {
        final geometry = _geometry(constraints.maxWidth, constraints.maxHeight);
        final external = widget.selectedTime == null
            ? null
            : geometry.nearestIndexForTime(widget.selectedTime!);
        final index = _touchIndex ?? external;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (d) => _touch(geometry, d.localPosition.dx),
          onLongPressMoveUpdate: (d) => _touch(geometry, d.localPosition.dx),
          onLongPressEnd: (_) => _release(),
          onLongPressCancel: _release,
          onHorizontalDragStart: (d) => _touch(geometry, d.localPosition.dx),
          onHorizontalDragUpdate: (d) => _touch(geometry, d.localPosition.dx),
          onHorizontalDragEnd: (_) => _release(),
          onHorizontalDragCancel: _release,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _PlotPainter(
                    geometry: geometry,
                    style: widget.style ?? const ChartStyle(fillArea: true),
                    overlays: widget.overlays,
                    lineColor: theme.colorScheme.primary,
                    gridColor: theme.colorScheme.outlineVariant,
                    cursorColor: theme.colorScheme.onSurface,
                    selectedIndex: index,
                  ),
                ),
              ),
              if (index != null && widget.showTooltip)
                _tooltip(
                  context,
                  geometry,
                  index,
                  constraints.maxWidth,
                  locale,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _tooltip(
    BuildContext context,
    ChartGeometry geometry,
    int index,
    double width,
    String locale,
  ) {
    final theme = Theme.of(context);
    final point = widget.points[index];
    const tooltipWidth = 150.0;
    final x = geometry.xAt(index);
    final left = (x - tooltipWidth / 2)
        .clamp(0.0, math.max(0.0, width - tooltipWidth))
        .toDouble();
    return Positioned(
      left: left,
      top: 0,
      width: tooltipWidth,
      child: IgnorePointer(
        child: Container(
          key: InteractiveHistoryChart.tooltipKey,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.inverseSurface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _value(point.value),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onInverseSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                DateFormat.MMMEd(locale)
                    .add_Hm()
                    .format(point.timestamp.toLocal()),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onInverseSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeAxis(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return LayoutBuilder(
      key: InteractiveHistoryChart.timeAxisKey,
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final geometry = _geometry(width, 1);
        final end = widget.points.last.timestamp;
        final ticks = TimeAxisTicks.compute(
          startMs: widget.points.first.timestamp.millisecondsSinceEpoch,
          endMs: end.millisecondsSinceEpoch,
          maxTicks: math.max(2, width ~/ 72),
          utcOffsetMinutes: end.toLocal().timeZoneOffset.inMinutes,
        ).ticks;
        const labelWidth = 48.0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final tick in ticks)
              Positioned(
                left:
                    (geometry.xForTime(
                              DateTime.fromMillisecondsSinceEpoch(
                                tick.epochMs,
                                isUtc: true,
                              ),
                            ) -
                            labelWidth / 2)
                        .clamp(
                          -InteractiveHistoryChart.valueAxisWidth / 2,
                          width - labelWidth / 2,
                        ),
                width: labelWidth,
                top: 2,
                child: Text(
                  tick.label,
                  style: style,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ValueAxisPainter extends CustomPainter {
  final ChartGeometry geometry;
  final String Function(double) format;
  final Color color;

  _ValueAxisPainter({
    required this.geometry,
    required this.format,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i <= 3; i++) {
      final value =
          geometry.minValue + (geometry.maxValue - geometry.minValue) * i / 3;
      final painter = TextPainter(
        text: TextSpan(
          text: format(value),
          style: TextStyle(color: color, fontSize: 10),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout(maxWidth: size.width - 4);
      final y = geometry.yForValue(value) - painter.height / 2;
      painter.paint(canvas, Offset(size.width - 6 - painter.width, y));
    }
  }

  @override
  bool shouldRepaint(covariant _ValueAxisPainter old) =>
      old.geometry.minValue != geometry.minValue ||
      old.geometry.maxValue != geometry.maxValue ||
      old.color != color;
}

class _PlotPainter extends CustomPainter {
  final ChartGeometry geometry;
  final ChartStyle style;
  final ChartOverlays overlays;
  final Color lineColor;
  final Color gridColor;
  final Color cursorColor;
  final int? selectedIndex;

  _PlotPainter({
    required this.geometry,
    required this.style,
    required this.overlays,
    required this.lineColor,
    required this.gridColor,
    required this.cursorColor,
    required this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final points = g.points;

    for (final span in overlays.spans) {
      final x1 = g.xForTime(span.start).clamp(g.left, g.right);
      final x2 = g.xForTime(span.end).clamp(g.left, g.right);
      canvas.drawRect(
        Rect.fromLTRB(x1, g.top, math.max(x2, x1 + 1), g.bottom),
        Paint()..color = span.color,
      );
    }
    for (final band in overlays.bands) {
      final y1 = g.yForValue(band.to).clamp(g.top, g.bottom);
      final y2 = g.yForValue(band.from).clamp(g.top, g.bottom);
      canvas.drawRect(
        Rect.fromLTRB(g.left, y1, g.right, y2),
        Paint()..color = band.color,
      );
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = g.top + (g.bottom - g.top) * i / 3;
      canvas.drawLine(Offset(g.left, y), Offset(g.right, y), gridPaint);
    }

    final gradient = buildGradient(
      style.colorStops,
      minValue: g.minValue,
      maxValue: g.maxValue,
    );
    ui.Gradient? shader(int alpha) => gradient == null
        ? null
        : ui.Gradient.linear(Offset(0, g.bottom), Offset(0, g.top), [
            for (final c in gradient.colors) Color(c).withAlpha(alpha),
          ], gradient.positions);

    final line = Path()..moveTo(g.xAt(0), g.yAt(0));
    for (var i = 1; i < points.length; i++) {
      line.lineTo(g.xAt(i), g.yAt(i));
    }

    if (style.fillArea) {
      final fill = Path.from(line)
        ..lineTo(g.xAt(points.length - 1), g.bottom)
        ..lineTo(g.xAt(0), g.bottom)
        ..close();
      final paint = Paint()..style = PaintingStyle.fill;
      final s = shader(0x59);
      if (s != null) {
        paint.shader = s;
      } else {
        paint.color = lineColor.withAlpha(0x40);
      }
      canvas.drawPath(fill, paint);
    }

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = style.lineWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final s = shader(0xFF);
    if (s != null) {
      linePaint.shader = s;
    } else {
      linePaint.color = lineColor;
    }
    canvas.drawPath(line, linePaint);

    for (final ref in overlays.lines) {
      final y = g.yForValue(ref.value);
      final paint = Paint()
        ..color = ref.color
        ..strokeWidth = 1.5;
      for (var x = g.left; x < g.right; x += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 4, g.right), y),
          paint,
        );
      }
      if (ref.label != null) {
        final tp = TextPainter(
          text: TextSpan(
            text: ref.label,
            style: TextStyle(
              color: ref.color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout(maxWidth: 160);
        tp.paint(canvas, Offset(g.right - tp.width - 2, y - tp.height - 1));
      }
    }

    final index = selectedIndex;
    if (index != null) {
      final x = g.xAt(index);
      canvas.drawLine(
        Offset(x, g.top),
        Offset(x, g.bottom),
        Paint()
          ..color = cursorColor.withAlpha(0x99)
          ..strokeWidth = 1,
      );
      final center = Offset(x, g.yAt(index));
      canvas.drawCircle(center, 6, Paint()..color = cursorColor);
      canvas.drawCircle(center, 4, Paint()..color = lineColor);
    }
  }

  @override
  bool shouldRepaint(covariant _PlotPainter old) => true;
}
