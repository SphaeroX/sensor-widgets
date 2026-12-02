import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/models/detail_series.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';

SensorDataPoint p(int minute, double value) => SensorDataPoint(
  timestamp: DateTime.utc(2026, 12, 1, 12, minute),
  value: value,
  field: 'iaq',
);

void main() {
  group('SeriesStats.of', () {
    test('finds min, max with their points, mean and latest', () {
      final stats = SeriesStats.of([p(0, 30), p(1, 100), p(2, 1), p(3, 33)])!;

      expect(stats.min, p(2, 1));
      expect(stats.max, p(1, 100));
      expect(stats.mean, closeTo(41, 1e-9));
      expect(stats.latest, p(3, 33));
    });

    test('uses the first occurrence for repeated extremes', () {
      final stats = SeriesStats.of([p(0, 5), p(1, 9), p(2, 9), p(3, 5)])!;
      expect(stats.max.timestamp, p(1, 9).timestamp);
      expect(stats.min.timestamp, p(0, 5).timestamp);
    });

    test('a single point is min, max and latest', () {
      final stats = SeriesStats.of([p(0, 7)])!;
      expect(stats.min, stats.max);
      expect(stats.mean, 7);
    });

    test('no points, no statistics', () {
      expect(SeriesStats.of(const []), isNull);
    });
  });

  group('DetailSeries', () {
    test('exposes the statistics of its points', () {
      final series = DetailSeries(
        key: 'value',
        label: 'IAQ',
        unit: 'IAQ',
        points: [p(0, 1), p(1, 3)],
      );
      expect(series.stats!.mean, 2);
      expect(series.hasError, isFalse);
      expect(series.isEmpty, isFalse);
    });

    test('an error series has no points', () {
      const series = DetailSeries(
        key: 'co2',
        label: 'CO2',
        points: [],
        errorMessage: 'kaputt',
      );
      expect(series.hasError, isTrue);
      expect(series.isEmpty, isTrue);
      expect(series.stats, isNull);
    });
  });

  group('DetailRange', () {
    test('offers the fixed ranges', () {
      expect(DetailRange.options, ['1h', '6h', '24h', '7d', '30d']);
    });

    test('starts with the widget range when it is one of the options', () {
      expect(DetailRange.initialFor('7d'), '7d');
      expect(DetailRange.initialFor('12h'), '24h');
      expect(DetailRange.initialFor(null), '24h');
    });
  });
}
