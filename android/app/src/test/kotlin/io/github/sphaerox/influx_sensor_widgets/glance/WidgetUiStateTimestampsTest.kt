package io.github.sphaerox.influx_sensor_widgets.glance

import io.github.sphaerox.influx_sensor_widgets.l10n.TestTexts
import io.github.sphaerox.influx_sensor_widgets.model.WidgetDefinition
import io.github.sphaerox.influx_sensor_widgets.model.WidgetType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** The history chart keeps the point times for the time axis (Task_39). */
class WidgetUiStateTimestampsTest {
    private val widget =
        WidgetDefinition(
            id = "w1",
            type = WidgetType.HISTORY_CHART,
            title = "IAQ",
            connectionId = "c1",
            measurement = "air",
            field = "iaq",
        )

    private fun map(cacheJson: String) =
        WidgetUiStateMapper.mapToUiState(
            appWidgetId = 1,
            boundWidgetId = "w1",
            widget = widget,
            cacheJson = cacheJson,
            texts = TestTexts.german,
        )

    @Test
    fun readsThePointTimes() {
        val state = map("""{"points": [{"t": 1730352000000, "v": 19.8}, {"t": 1730370000000, "v": 21.5}]}""")
        assertEquals(listOf(1730352000000L, 1730370000000L), state.chartTimestamps)
    }

    @Test
    fun oldCachesWithoutTimesHaveNoTimestamps() {
        val state = map("""{"points": [{"v": 19.8}, {"v": 21.5}]}""")
        assertNull(state.chartTimestamps)
        assertEquals(listOf(19.8, 21.5), state.chartValues)
    }
}
