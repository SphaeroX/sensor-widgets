/// One label on the time axis.
class TimeTick {
  /// UTC epoch milliseconds.
  final int epochMs;
  final String label;

  const TimeTick(this.epochMs, this.label);

  @override
  bool operator ==(Object other) =>
      other is TimeTick && other.epochMs == epochMs && other.label == label;

  @override
  int get hashCode => Object.hash(epochMs, label);

  @override
  String toString() => 'TimeTick($epochMs, $label)';
}

class TimeAxisResult {
  /// Chosen step, or null when there are no ticks.
  final int? stepMinutes;
  final List<TimeTick> ticks;

  const TimeAxisResult(this.stepMinutes, this.ticks);
}

/// Time axis ticks, identical in Dart, Kotlin and Swift
/// (`fixtures/chart/time_axis_cases.json`).
///
/// The smallest step of [ladderMinutes] with at most `maxTicks` ticks in
/// `[startMs, endMs]` wins. Ticks sit on whole multiples of the step in local
/// time (epoch + offset), so day steps start at local midnight. Labels are
/// `HH:mm` below one day and `dd.MM.` from one day on.
class TimeAxisTicks {
  const TimeAxisTicks._();

  static const List<int> ladderMinutes = [
    5,
    10,
    15,
    30,
    60,
    120,
    180,
    360,
    720,
    1440,
    2880,
    10080,
  ];

  static const int _minuteMs = 60000;

  static TimeAxisResult compute({
    required int startMs,
    required int endMs,
    required int maxTicks,
    required int utcOffsetMinutes,
  }) {
    if (endMs <= startMs || maxTicks < 1) return const TimeAxisResult(null, []);
    final offsetMs = utcOffsetMinutes * _minuteMs;
    final localStart = startMs + offsetMs;
    final localEnd = endMs + offsetMs;

    var step = ladderMinutes.last;
    for (final candidate in ladderMinutes) {
      if (_count(localStart, localEnd, candidate * _minuteMs) <= maxTicks) {
        step = candidate;
        break;
      }
    }
    // Ranges beyond the ladder: multiply the largest step until it fits.
    while (_count(localStart, localEnd, step * _minuteMs) > maxTicks) {
      step *= 2;
    }

    final stepMs = step * _minuteMs;
    final ticks = <TimeTick>[];
    for (
      var t = _ceilDiv(localStart, stepMs) * stepMs;
      t <= localEnd;
      t += stepMs
    ) {
      ticks.add(TimeTick(t - offsetMs, _label(t, step)));
    }
    return TimeAxisResult(ticks.isEmpty ? null : step, ticks);
  }

  static int _count(int localStart, int localEnd, int stepMs) =>
      _floorDiv(localEnd, stepMs) - _ceilDiv(localStart, stepMs) + 1;

  static int _floorDiv(int a, int b) => (a / b).floor();
  static int _ceilDiv(int a, int b) => (a / b).ceil();

  /// [localMs] is already shifted into local time, so it is read as UTC.
  static String _label(int localMs, int stepMinutes) {
    final t = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
    String two(int v) => v.toString().padLeft(2, '0');
    if (stepMinutes < 1440) return '${two(t.hour)}:${two(t.minute)}';
    return '${two(t.day)}.${two(t.month)}.';
  }
}
