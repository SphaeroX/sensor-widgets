package io.github.sphaerox.influx_sensor_widgets.glance.chart

import io.github.sphaerox.influx_sensor_widgets.model.ChartStyle
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Time axis (Task_39): same ticks as Dart `TimeAxisTicks` via the shared fixture. */
class TimeAxisTicksTest {
    private fun fixture(): JSONObject {
        val relative = "chart/time_axis_cases.json"
        val file = listOf(File("../../fixtures/$relative"), File("../fixtures/$relative"), File("fixtures/$relative")).first { it.exists() }
        return JSONObject(file.readText())
    }

    @Test
    fun ladderMatchesTheFixture() {
        val ladder = fixture().getJSONArray("ladderMinutes")
        assertEquals((0 until ladder.length()).map { ladder.getInt(it) }, TimeAxisTicks.LADDER_MINUTES)
    }

    @Test
    fun ticksMatchTheSharedFixture() {
        val cases = fixture().getJSONArray("cases")
        assertTrue(cases.length() > 0)
        for (i in 0 until cases.length()) {
            val c = cases.getJSONObject(i)
            val name = c.getString("name")
            val result =
                TimeAxisTicks.compute(
                    startMs = c.getLong("startMs"),
                    endMs = c.getLong("endMs"),
                    maxTicks = c.getInt("maxTicks"),
                    utcOffsetMinutes = c.getInt("utcOffsetMinutes"),
                )
            val expectedStep = if (c.isNull("stepMinutes")) null else c.getInt("stepMinutes")
            assertEquals(name, expectedStep, result.stepMinutes)
            val ms = c.getJSONArray("tickMs")
            assertEquals(name, (0 until ms.length()).map { ms.getLong(it) }, result.ticks.map { it.epochMs })
            val labels = c.getJSONArray("labels")
            assertEquals(name, (0 until labels.length()).map { labels.getString(it) }, result.ticks.map { it.label })
        }
    }

    @Test
    fun neverMoreThanMaxTicksForVeryLongRanges() {
        val result = TimeAxisTicks.compute(0L, 400L * 24 * 3600 * 1000, 4, 0)
        assertTrue(result.ticks.size in 1..4)
    }

    // 2026-12-01T00:00Z .. 06:00Z, one point per hour, a gap between 01:00 and 05:00.
    private val start = 1796083200000L
    private val hour = 3_600_000L
    private val times = listOf(start, start + hour, start + 5 * hour, start + 6 * hour)
    private val values = listOf(10.0, 20.0, 30.0, 40.0)

    @Test
    fun planWithAxesPlacesPointsByTimeAndAddsTimeLabels() {
        val plan = ChartRenderPlan.create(values, ChartStyle(showAxes = true), 300, 120, times, utcOffsetMinutes = 0)!!

        val xs = plan.points.map { it.first }
        val span = plan.right - plan.left
        assertEquals(plan.left + span / 6, xs[1], 0.01f)
        assertEquals(plan.left + span * 5 / 6, xs[2], 0.01f)

        assertTrue(plan.xTicks.isNotEmpty())
        assertTrue(plan.xTicks.size <= 3)
        assertEquals("00:00", plan.xTicks.first().second)
        assertEquals(plan.left, plan.xTicks.first().first, 0.01f)
        assertTrue("room for the labels below the line", plan.bottom < 120 - 6f - 10f)
    }

    @Test
    fun planWithoutAxesIsUnchanged() {
        val withTimes = ChartRenderPlan.create(values, ChartStyle(), 300, 120, times, utcOffsetMinutes = 0)!!
        val without = ChartRenderPlan.create(values, ChartStyle(), 300, 120)!!

        assertEquals(without.points, withTimes.points)
        assertEquals(without.bottom, withTimes.bottom, 0f)
        assertTrue(withTimes.xTicks.isEmpty())
    }

    @Test
    fun planWithAxesButWithoutUsableTimesKeepsTheIndexLayout() {
        val plan = ChartRenderPlan.create(values, ChartStyle(showAxes = true), 300, 120, listOf(1L, 2L), utcOffsetMinutes = 0)!!
        assertTrue(plan.xTicks.isEmpty())
        assertNull(plan.xTicks.firstOrNull())
    }
}
