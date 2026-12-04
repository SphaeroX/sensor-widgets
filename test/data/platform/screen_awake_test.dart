import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/data/platform/screen_awake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(ScreenAwake.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'tells the native side to keep the screen on and to release it',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });

      await ScreenAwake().set(true);
      await ScreenAwake().set(false);

      expect(calls.map((c) => c.method), [
        'setKeepScreenOn',
        'setKeepScreenOn',
      ]);
      expect(calls.map((c) => c.arguments), [true, false]);
    },
  );

  test('a missing native handler is ignored', () async {
    await ScreenAwake().set(true);
  });
}
