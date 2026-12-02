import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/widget_launch/widget_launch_link.dart';

void main() {
  group('WidgetLaunchLink.parse', () {
    test('reads the widget id', () {
      final link = WidgetLaunchLink.parse('influxwidget://widget/widget_1');
      expect(link, isNotNull);
      expect(link!.widgetId, 'widget_1');
      expect(link.itemField, isNull);
    });

    test('decodes a percent-encoded id and item', () {
      final link = WidgetLaunchLink.parse(
        'influxwidget://widget/living%20room%2F1?item=temp%20%C2%B0C',
      );
      expect(link!.widgetId, 'living room/1');
      expect(link.itemField, 'temp °C');
    });

    test('ignores an empty item', () {
      final link = WidgetLaunchLink.parse('influxwidget://widget/w1?item=');
      expect(link!.itemField, isNull);
    });

    test('rejects other schemes, hosts and missing ids', () {
      for (final raw in [
        'https://widget/w1',
        'influxwidget://other/w1',
        'influxwidget://widget/',
        'influxwidget://widget',
        'influxwidget://widget/a/b',
        '',
        'not a link',
      ]) {
        expect(WidgetLaunchLink.parse(raw), isNull, reason: raw);
      }
    });

    test('null input yields null', () {
      expect(WidgetLaunchLink.parse(null), isNull);
    });
  });

  group('WidgetLaunchLink.toUriString', () {
    test('round-trips ids and items that need encoding', () {
      const link = WidgetLaunchLink(
        widgetId: 'living room/1',
        itemField: 'temp °C',
      );
      final raw = link.toUriString();
      expect(raw, startsWith('influxwidget://widget/'));
      expect(raw, isNot(contains(' ')));
      expect(WidgetLaunchLink.parse(raw), link);
    });

    test('omits the query without item', () {
      expect(
        const WidgetLaunchLink(widgetId: 'w1').toUriString(),
        'influxwidget://widget/w1',
      );
    });
  });
}
