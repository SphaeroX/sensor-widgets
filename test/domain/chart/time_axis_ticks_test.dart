import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/chart/time_axis_ticks.dart';

void main() {
  final fixture = jsonDecode(
    File('fixtures/chart/time_axis_cases.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('ladder matches the shared fixture', () {
    expect(TimeAxisTicks.ladderMinutes, fixture['ladderMinutes']);
  });

  for (final raw in fixture['cases'] as List<dynamic>) {
    final c = raw as Map<String, dynamic>;
    test(c['name'] as String, () {
      final ticks = TimeAxisTicks.compute(
        startMs: c['startMs'] as int,
        endMs: c['endMs'] as int,
        maxTicks: c['maxTicks'] as int,
        utcOffsetMinutes: c['utcOffsetMinutes'] as int,
      );

      expect(ticks.stepMinutes, c['stepMinutes']);
      expect(ticks.ticks.map((t) => t.epochMs).toList(), c['tickMs']);
      expect(ticks.ticks.map((t) => t.label).toList(), c['labels']);
    });
  }

  test('never returns more than maxTicks, even for very long ranges', () {
    final ticks = TimeAxisTicks.compute(
      startMs: 0,
      endMs: 400 * 24 * 3600 * 1000,
      maxTicks: 4,
      utcOffsetMinutes: 0,
    );
    expect(ticks.ticks.length, lessThanOrEqualTo(4));
    expect(ticks.ticks, isNotEmpty);
  });
}
