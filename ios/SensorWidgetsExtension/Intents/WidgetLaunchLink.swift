import Foundation

/// Link a widget tap opens the app with (contract shared with Dart and Kotlin `WidgetLaunchLink`):
/// `influxwidget://widget/<percent-encoded widgetId>[?item=<percent-encoded field>]`.
/// The app parses it in Dart; Swift only builds it.
public enum WidgetLaunchLink {
    public static let scheme = "influxwidget"
    public static let host = "widget"
    private static let prefix = "\(scheme)://\(host)/"

    /// Unreserved characters (RFC 3986), the set Dart's `Uri.encodeComponent` leaves as they are.
    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    public static func build(widgetId: String, itemField: String? = nil) -> String {
        let base = prefix + encode(widgetId)
        guard let item = itemField, !item.isEmpty else { return base }
        return "\(base)?item=\(encode(item))"
    }

    public static func url(widgetId: String, itemField: String? = nil) -> URL? {
        URL(string: build(widgetId: widgetId, itemField: itemField))
    }

    public static func isWidgetLink(_ raw: String) -> Bool {
        raw.hasPrefix(prefix)
    }

    private static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }
}
