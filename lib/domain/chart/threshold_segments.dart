import 'package:sensor_widgets/domain/models/sensor_data_point.dart';
import 'package:sensor_widgets/domain/models/threshold_rule.dart';

/// A stretch of time in which an indicator lamp rule matched ([on]) or not.
/// [end] is the first point of the next phase (the last point for the final one).
class ThresholdPhase {
  final DateTime start;
  final DateTime end;
  final bool on;

  const ThresholdPhase({
    required this.start,
    required this.end,
    required this.on,
  });
}

/// The lamp switched [on] or off at [time].
class ThresholdSwitch {
  final DateTime time;
  final bool on;

  const ThresholdSwitch({required this.time, required this.on});
}

/// On/off phases of an indicator lamp over a series, using
/// [ThresholdRule.matches] exactly like the widgets do.
class ThresholdPhases {
  const ThresholdPhases._();

  static List<ThresholdPhase> of(
    List<SensorDataPoint> points,
    ThresholdRule rule,
  ) {
    if (points.isEmpty) return const [];
    final phases = <ThresholdPhase>[];
    var start = points.first.timestamp;
    var on = rule.matches(points.first.value);
    for (final point in points.skip(1)) {
      final matches = rule.matches(point.value);
      if (matches == on) continue;
      phases.add(ThresholdPhase(start: start, end: point.timestamp, on: on));
      start = point.timestamp;
      on = matches;
    }
    phases.add(
      ThresholdPhase(start: start, end: points.last.timestamp, on: on),
    );
    return phases;
  }

  /// Every change of state, oldest first.
  static List<ThresholdSwitch> switches(
    List<SensorDataPoint> points,
    ThresholdRule rule,
  ) {
    final phases = of(points, rule);
    return [
      for (final phase in phases.skip(1))
        ThresholdSwitch(time: phase.start, on: phase.on),
    ];
  }
}

/// A colored value zone of a gauge (`#RRGGBB`).
class GaugeBand {
  final double from;
  final double to;
  final String color;

  const GaugeBand({required this.from, required this.to, required this.color});
}

/// Value zones of a gauge between [minValue] and [maxValue]: each interval
/// between threshold values gets the color the widget would use for a value
/// inside it. Intervals without a colored match are left out.
List<GaugeBand> gaugeBands(
  List<ThresholdRule> rules, {
  required double minValue,
  required double maxValue,
}) {
  if (rules.isEmpty || maxValue <= minValue) return const [];
  final edges = <double>{
    minValue,
    maxValue,
    for (final r in rules)
      if (r.value > minValue && r.value < maxValue) r.value,
  }.toList()..sort();

  final bands = <GaugeBand>[];
  for (var i = 0; i < edges.length - 1; i++) {
    final from = edges[i];
    final to = edges[i + 1];
    final mid = (from + to) / 2;
    String? color;
    // Same as the widgets: the first matching rule that has a color.
    for (final rule in rules) {
      if (rule.matches(mid) && rule.color != null) {
        color = rule.color;
        break;
      }
    }
    if (color == null) continue;
    if (bands.isNotEmpty &&
        bands.last.color == color &&
        bands.last.to == from) {
      bands[bands.length - 1] = GaugeBand(
        from: bands.last.from,
        to: to,
        color: color,
      );
    } else {
      bands.add(GaugeBand(from: from, to: to, color: color));
    }
  }
  return bands;
}
