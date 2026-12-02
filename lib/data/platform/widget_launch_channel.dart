import 'dart:async';

import 'package:flutter/services.dart';

/// Source of widget launch links (see `WidgetLaunchLink`).
abstract class WidgetLaunchSource {
  /// Link the app was started with, or null.
  Future<String?> initialLink();

  /// Links that arrive while the app is running.
  Stream<String> get links;
}

/// Platform channel instead of `home_widget`'s launch API: the iOS app runs
/// on `FlutterSceneDelegate`, whose URLs `home_widget` does not see.
///
/// Android `MainActivity` and iOS `SceneDelegate` answer `getInitialLink`
/// and call `onLink` with each new link.
class WidgetLaunchChannel implements WidgetLaunchSource {
  static const String channelName = 'sensor_widgets/widget_launch';
  static const MethodChannel _channel = MethodChannel(channelName);

  final StreamController<String> _links = StreamController.broadcast();

  WidgetLaunchChannel() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink' && call.arguments is String) {
        _links.add(call.arguments as String);
      }
      return null;
    });
  }

  @override
  Future<String?> initialLink() async {
    try {
      return await _channel.invokeMethod<String>('getInitialLink');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Stream<String> get links => _links.stream;
}
