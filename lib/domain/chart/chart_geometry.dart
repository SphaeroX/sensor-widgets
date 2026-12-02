import 'package:sensor_widgets/domain/models/sensor_data_point.dart';

/// Pixel geometry of a time series chart: x proportional to time (gaps stay
/// visible), y from the value range with the maximum on top.
class ChartGeometry {
  final List<SensorDataPoint> points;
  final double left;
  final double right;
  final double top;
  final double bottom;
  late final double minValue;
  late final double maxValue;
  late final int _startMs;
  late final int _endMs;

  ChartGeometry({
    required this.points,
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    double? minValue,
    double? maxValue,
  }) {
    var lo = minValue;
    var hi = maxValue;
    if (lo == null || hi == null) {
      final values = points.map((p) => p.value);
      lo ??= values.isEmpty ? 0 : values.reduce((a, b) => a < b ? a : b);
      hi ??= values.isEmpty ? 1 : values.reduce((a, b) => a > b ? a : b);
    }
    if (hi == lo) {
      lo = lo - 1;
      hi = hi + 1;
    }
    this.minValue = lo;
    this.maxValue = hi;
    _startMs = points.isEmpty
        ? 0
        : points.first.timestamp.millisecondsSinceEpoch;
    _endMs = points.isEmpty ? 0 : points.last.timestamp.millisecondsSinceEpoch;
  }

  DateTime get startTime =>
      DateTime.fromMillisecondsSinceEpoch(_startMs, isUtc: true);
  DateTime get endTime =>
      DateTime.fromMillisecondsSinceEpoch(_endMs, isUtc: true);

  double xForTime(DateTime time) {
    if (_endMs == _startMs) return (left + right) / 2;
    final f = (time.millisecondsSinceEpoch - _startMs) / (_endMs - _startMs);
    return left + (right - left) * f;
  }

  double xAt(int index) => xForTime(points[index].timestamp);

  double yForValue(double value) =>
      bottom - (bottom - top) * (value - minValue) / (maxValue - minValue);

  double yAt(int index) => yForValue(points[index].value);

  /// Index of the point closest in time to the pixel column [x].
  int nearestIndex(double x) {
    if (points.length < 2) return 0;
    final ms =
        _startMs +
        ((x.clamp(left, right) - left) / (right - left)) * (_endMs - _startMs);
    return nearestIndexForTime(
      DateTime.fromMillisecondsSinceEpoch(ms.round(), isUtc: true),
    );
  }

  /// Index of the point closest to [time] (binary search; points are sorted).
  int nearestIndexForTime(DateTime time) {
    final ms = time.millisecondsSinceEpoch;
    var lo = 0;
    var hi = points.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (points[mid].timestamp.millisecondsSinceEpoch < ms) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo > 0) {
      final before = ms - points[lo - 1].timestamp.millisecondsSinceEpoch;
      final after = points[lo].timestamp.millisecondsSinceEpoch - ms;
      if (before <= after) return lo - 1;
    }
    return lo;
  }
}
