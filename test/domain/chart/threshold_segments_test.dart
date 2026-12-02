import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/chart/threshold_segments.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';
import 'package:sensor_widgets/domain/models/threshold_rule.dart';

SensorDataPoint p(int minute, double value) => SensorDataPoint(
  timestamp: DateTime.utc(2026, 12, 1, 12, minute),
  value: value,
  field: 'f',
);

DateTime t(int minute) => DateTime.utc(2026, 12, 1, 12, minute);

void main() {
  const above50 = ThresholdRule(
    operator: ThresholdOperator.greaterThan,
    value: 50,
  );

  group('ThresholdPhases.of', () {
    test('groups consecutive points by whether the rule matches', () {
      final phases = ThresholdPhases.of([
        p(0, 10),
        p(1, 60),
        p(2, 70),
        p(3, 20),
        p(4, 80),
      ], above50);

      expect(phases.map((ph) => ph.on), [false, true, false, true]);
      expect(phases.map((ph) => ph.start), [t(0), t(1), t(3), t(4)]);
      expect(phases.map((ph) => ph.end), [t(1), t(3), t(4), t(4)]);
    });

    test('follows ThresholdRule.matches, so the threshold itself is off', () {
      final phases = ThresholdPhases.of([p(0, 50), p(1, 50.1)], above50);
      expect(phases.map((ph) => ph.on), [false, true]);
    });

    test('works with lessThan', () {
      const below = ThresholdRule(
        operator: ThresholdOperator.lessThan,
        value: 5,
      );
      final phases = ThresholdPhases.of([p(0, 1), p(1, 2), p(2, 9)], below);
      expect(phases.map((ph) => ph.on), [true, false]);
      expect(phases.first.end, t(2));
    });

    test('no points, no phases', () {
      expect(ThresholdPhases.of(const [], above50), isEmpty);
    });

    test('switches list each change with its time, oldest first', () {
      final switches = ThresholdPhases.switches([
        p(0, 10),
        p(1, 60),
        p(2, 70),
        p(3, 20),
      ], above50);

      expect(switches.map((s) => s.on), [true, false]);
      expect(switches.map((s) => s.time), [t(1), t(3)]);
    });

    test('a series that never changes has no switches', () {
      expect(ThresholdPhases.switches([p(0, 60), p(1, 70)], above50), isEmpty);
    });
  });

  group('gaugeBands', () {
    const rules = [
      ThresholdRule(
        operator: ThresholdOperator.greaterThan,
        value: 80,
        color: '#FF0000',
      ),
      ThresholdRule(
        operator: ThresholdOperator.greaterThan,
        value: 50,
        color: '#FFCC00',
      ),
    ];

    test('colors each value interval with the first matching rule', () {
      final bands = gaugeBands(rules, minValue: 0, maxValue: 100);

      expect(bands.map((b) => (b.from, b.to, b.color)), [
        (50.0, 80.0, '#FFCC00'),
        (80.0, 100.0, '#FF0000'),
      ]);
    });

    test('clips thresholds outside the visible range', () {
      final bands = gaugeBands(rules, minValue: 60, maxValue: 90);
      expect(bands.map((b) => (b.from, b.to, b.color)), [
        (60.0, 80.0, '#FFCC00'),
        (80.0, 90.0, '#FF0000'),
      ]);
    });

    test('lessThan zones and rules without color', () {
      final bands = gaugeBands(
        const [
          ThresholdRule(
            operator: ThresholdOperator.lessThan,
            value: 10,
            color: '#0000FF',
          ),
          ThresholdRule(operator: ThresholdOperator.greaterThan, value: 90),
        ],
        minValue: 0,
        maxValue: 100,
      );
      expect(bands.map((b) => (b.from, b.to, b.color)), [
        (0.0, 10.0, '#0000FF'),
      ]);
    });

    test('nothing to draw without thresholds or range', () {
      expect(gaugeBands(const [], minValue: 0, maxValue: 1), isEmpty);
      expect(gaugeBands(rules, minValue: 5, maxValue: 5), isEmpty);
    });
  });
}
