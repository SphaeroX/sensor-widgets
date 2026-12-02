package io.github.sphaerox.influx_sensor_widgets.glance

import java.net.URLEncoder

/**
 * Link a widget tap opens the app with (contract shared with Dart `WidgetLaunchLink` and iOS):
 * `influxwidget://widget/<percent-encoded widgetId>[?item=<percent-encoded field>]`.
 * The app parses it in Dart; Kotlin only builds and recognizes it.
 */
object WidgetLaunchLink {
    const val SCHEME = "influxwidget"
    const val HOST = "widget"
    private const val PREFIX = "$SCHEME://$HOST/"

    fun build(
        widgetId: String,
        itemField: String? = null,
    ): String {
        val base = PREFIX + encode(widgetId)
        return if (itemField.isNullOrEmpty()) base else "$base?item=${encode(itemField)}"
    }

    fun isWidgetLink(raw: String?): Boolean = raw != null && raw.startsWith(PREFIX)

    /** Percent-encoding like Dart's `Uri.encodeComponent`: spaces become `%20`, never `+`. */
    private fun encode(value: String): String = URLEncoder.encode(value, Charsets.UTF_8.name()).replace("+", "%20")
}
