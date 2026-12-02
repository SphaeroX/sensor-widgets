import 'package:sensor_widgets/domain/models/sensor_data_point.dart';

/// Time ranges offered by the detail screen.
class DetailRange {
  const DetailRange._();

  static const List<String> options = ['1h', '6h', '24h', '7d', '30d'];
  static const String fallback = '24h';

  /// The widget's own range when it is one of [options], else [fallback].
  static String initialFor(String? widgetRange) =>
      options.contains(widgetRange) ? widgetRange! : fallback;
}

/// Statistics of one series: extremes with their points, mean, latest point.
class SeriesStats {
  final SensorDataPoint min;
  final SensorDataPoint max;
  final double mean;
  final SensorDataPoint latest;

  const SeriesStats({
    required this.min,
    required this.max,
    required this.mean,
    required this.latest,
  });

  /// Null for an empty list; extremes use their first occurrence.
  static SeriesStats? of(List<SensorDataPoint> points) {
    if (points.isEmpty) return null;
    var min = points.first;
    var max = points.first;
    var sum = 0.0;
    for (final p in points) {
      if (p.value < min.value) min = p;
      if (p.value > max.value) max = p;
      sum += p.value;
    }
    return SeriesStats(
      min: min,
      max: max,
      mean: sum / points.length,
      latest: points.last,
    );
  }
}

/// One line of the detail screen (a widget, or one multi-value row).
class DetailSeries {
  /// `value` for single-series widgets, the row field for multi-value rows.
  final String key;
  final String label;
  final String? unit;
  final int? decimalPlaces;
  final List<SensorDataPoint> points;

  /// Non-fatal per-bucket formula problems, already as readable text.
  final List<String>? bucketErrors;

  /// Readable error when the series could not be loaded.
  final String? errorMessage;

  const DetailSeries({
    required this.key,
    required this.label,
    required this.points,
    this.unit,
    this.decimalPlaces,
    this.bucketErrors,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null;
  bool get isEmpty => points.isEmpty;
  SeriesStats? get stats => SeriesStats.of(points);
}
