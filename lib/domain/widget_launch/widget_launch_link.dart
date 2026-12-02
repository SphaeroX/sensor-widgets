/// Link a home screen widget opens the app with.
///
/// Format (shared with Android and iOS):
/// `influxwidget://widget/<percent-encoded widgetId>[?item=<percent-encoded field>]`.
/// `item` selects one row of a multi-value widget.
class WidgetLaunchLink {
  static const String scheme = 'influxwidget';
  static const String host = 'widget';

  final String widgetId;
  final String? itemField;

  const WidgetLaunchLink({required this.widgetId, this.itemField});

  /// Parses [raw]; returns null for anything that is not a widget link.
  static WidgetLaunchLink? parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final Uri uri;
    try {
      uri = Uri.parse(raw);
    } on FormatException {
      return null;
    }
    if (uri.scheme != scheme || uri.host != host) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length != 1) return null;
    final item = uri.queryParameters['item'];
    return WidgetLaunchLink(
      widgetId: segments.single,
      itemField: item == null || item.isEmpty ? null : item,
    );
  }

  String toUriString() {
    final base = '$scheme://$host/${Uri.encodeComponent(widgetId)}';
    final item = itemField;
    if (item == null || item.isEmpty) return base;
    return '$base?item=${Uri.encodeComponent(item)}';
  }

  @override
  bool operator ==(Object other) =>
      other is WidgetLaunchLink &&
      other.widgetId == widgetId &&
      other.itemField == itemField;

  @override
  int get hashCode => Object.hash(widgetId, itemField);

  @override
  String toString() => 'WidgetLaunchLink(${toUriString()})';
}
