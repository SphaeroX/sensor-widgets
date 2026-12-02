import 'package:flutter/material.dart';

/// Horizontal value band behind the line (e.g. a gauge color zone).
class ChartBand {
  final double from;
  final double to;
  final Color color;

  const ChartBand({required this.from, required this.to, required this.color});
}

/// Horizontal line at a value (threshold, aggregate value).
class ChartReferenceLine {
  final double value;
  final Color color;
  final String? label;

  const ChartReferenceLine({
    required this.value,
    required this.color,
    this.label,
  });
}

/// Shaded time span (e.g. an indicator lamp was on).
class ChartTimeSpan {
  final DateTime start;
  final DateTime end;
  final Color color;

  const ChartTimeSpan({
    required this.start,
    required this.end,
    required this.color,
  });
}

/// Everything drawn behind or across the line of an `InteractiveHistoryChart`.
class ChartOverlays {
  final List<ChartBand> bands;
  final List<ChartReferenceLine> lines;
  final List<ChartTimeSpan> spans;

  /// Fixed value range (e.g. gauge min/max); the data range widens it.
  final double? minValue;
  final double? maxValue;

  const ChartOverlays({
    this.bands = const [],
    this.lines = const [],
    this.spans = const [],
    this.minValue,
    this.maxValue,
  });

  static const ChartOverlays none = ChartOverlays();
}
