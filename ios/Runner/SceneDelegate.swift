import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {

  /// Cold start: a widget tap that launched the app arrives in the connection options.
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for context in connectionOptions.urlContexts {
      WidgetLaunchRelay.shared.receive(context.url)
    }
  }

  /// Warm start: a widget tap while the app is running.
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    for context in URLContexts {
      WidgetLaunchRelay.shared.receive(context.url)
    }
  }
}

/// `sensor_widgets/widget_launch`: hands widget links (`influxwidget://widget/<id>`) to Dart.
/// Links that arrive before Dart asked for `getInitialLink` are kept and returned there,
/// later ones are pushed with `onLink`.
final class WidgetLaunchRelay {
  static let shared = WidgetLaunchRelay()
  static let channelName = "sensor_widgets/widget_launch"
  private static let linkPrefix = "influxwidget://widget/"

  private var channel: FlutterMethodChannel?
  private var pendingLink: String?
  private var dartReady = false

  func attach(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, call.method == "getInitialLink" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.dartReady = true
      result(self.pendingLink)
      self.pendingLink = nil
    }
    self.channel = channel
  }

  func receive(_ url: URL) {
    let raw = url.absoluteString
    guard raw.hasPrefix(Self.linkPrefix) else { return }
    if dartReady, let channel {
      channel.invokeMethod("onLink", arguments: raw)
    } else {
      pendingLink = raw
    }
  }
}
