import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/data/platform/widget_launch_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(WidgetLaunchChannel.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('asks the native side for the link the app was started with', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getInitialLink');
      return 'influxwidget://widget/w1';
    });

    expect(
      await WidgetLaunchChannel().initialLink(),
      'influxwidget://widget/w1',
    );
  });

  test('a missing native handler means no initial link', () async {
    expect(await WidgetLaunchChannel().initialLink(), isNull);
  });

  test('forwards links the native side pushes while running', () async {
    final launch = WidgetLaunchChannel();
    final received = <String>[];
    final sub = launch.links.listen(received.add);
    addTearDown(sub.cancel);

    await messenger.handlePlatformMessage(
      WidgetLaunchChannel.channelName,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onLink', 'influxwidget://widget/w2'),
      ),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);

    expect(received, ['influxwidget://widget/w2']);
  });
}
