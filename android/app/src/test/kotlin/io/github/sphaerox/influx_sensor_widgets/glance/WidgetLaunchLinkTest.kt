package io.github.sphaerox.influx_sensor_widgets.glance

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetLaunchLinkTest {
    @Test
    fun buildsTheWidgetLink() {
        assertEquals("influxwidget://widget/widget_1", WidgetLaunchLink.build("widget_1"))
    }

    @Test
    fun percentEncodesIdAndItemLikeDart() {
        // Same string Dart's WidgetLaunchLink.toUriString() produces (spaces as %20, never '+').
        assertEquals(
            "influxwidget://widget/living%20room%2F1?item=temp%20%C2%B0C",
            WidgetLaunchLink.build("living room/1", "temp °C"),
        )
    }

    @Test
    fun omitsAnEmptyItem() {
        assertEquals("influxwidget://widget/w1", WidgetLaunchLink.build("w1", ""))
        assertEquals("influxwidget://widget/w1", WidgetLaunchLink.build("w1", null))
    }

    @Test
    fun recognizesWidgetLinksOnly() {
        assertTrue(WidgetLaunchLink.isWidgetLink("influxwidget://widget/w1"))
        assertTrue(WidgetLaunchLink.isWidgetLink("influxwidget://widget/w1?item=a"))
        assertFalse(WidgetLaunchLink.isWidgetLink(null))
        assertFalse(WidgetLaunchLink.isWidgetLink(""))
        assertFalse(WidgetLaunchLink.isWidgetLink("https://widget/w1"))
        assertFalse(WidgetLaunchLink.isWidgetLink("influxwidget://other/w1"))
    }
}
