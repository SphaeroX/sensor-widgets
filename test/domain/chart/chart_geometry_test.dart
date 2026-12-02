import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/chart/chart_geometry.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';

SensorDataPoint p(int minute, double value) => SensorDataPoint(
  timestamp: DateTime.utc(2026, 12, 1, 12).add(Duration(minutes: minute)),
  value: value,
  field: 'f',
);

void main() {
  // 0..60 minutes over 100..700 px, values 10..30 over 200..0 px.
  final points = [p(0, 10), p(10, 30), p(60, 20)];
  final geometry = ChartGeometry(
    points: points,
    left: 100,
    right: 700,
    top: 0,
    bottom: 200,
  );

  test('x follows time, not the point index', () {
    expect(geometry.xAt(0), 100);
    expect(geometry.xAt(1), closeTo(200, 1e-9));
    expect(geometry.xAt(2), 700);
  });

  test('y spans the value range with the maximum on top', () {
    expect(geometry.yForValue(30), 0);
    expect(geometry.yForValue(10), 200);
    expect(geometry.yAt(2), closeTo(100, 1e-9));
  });

  test('a flat series is centered instead of dividing by zero', () {
    final flat = ChartGeometry(
      points: [p(0, 5), p(10, 5)],
      left: 0,
      right: 100,
      top: 0,
      bottom: 100,
    );
    expect(flat.yAt(0), 50);
  });

  test('explicit value bounds override the data range', () {
    final bounded = ChartGeometry(
      points: points,
      left: 0,
      right: 100,
      top: 0,
      bottom: 100,
      minValue: 0,
      maxValue: 100,
    );
    expect(bounded.yForValue(30), 70);
  });

  test('nearestIndex snaps to the closest point in time', () {
    expect(geometry.nearestIndex(90), 0);
    expect(geometry.nearestIndex(140), 0);
    expect(geometry.nearestIndex(160), 1);
    expect(geometry.nearestIndex(460), 2);
    expect(geometry.nearestIndex(5000), 2);
  });

  test('xForTime maps timestamps outside the points as well', () {
    expect(geometry.xForTime(p(30, 0).timestamp), closeTo(400, 1e-9));
  });

  test('a single point sits in the middle', () {
    final one = ChartGeometry(
      points: [p(0, 1)],
      left: 0,
      right: 100,
      top: 0,
      bottom: 100,
    );
    expect(one.xAt(0), 50);
    expect(one.nearestIndex(3), 0);
  });
}
