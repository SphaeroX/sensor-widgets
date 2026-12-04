import 'package:flutter/services.dart';

/// Keeps the screen on while the local MCP server runs: the server stops when
/// the app leaves the foreground, and a screen that turns off would do that.
///
/// Platform channel instead of a plugin: Android `MainActivity` answers
/// `setKeepScreenOn` by setting or clearing `FLAG_KEEP_SCREEN_ON`.
class ScreenAwake {
  static const String channelName = 'sensor_widgets/screen';
  static const MethodChannel _channel = MethodChannel(channelName);

  Future<void> set(bool keepOn) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', keepOn);
    } on MissingPluginException {
      // Platforms without the handler simply let the screen turn off.
    } on PlatformException {
      // Same: not keeping the screen on is harmless.
    }
  }
}
