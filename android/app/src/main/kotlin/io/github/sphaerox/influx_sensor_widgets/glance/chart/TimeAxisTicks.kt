package io.github.sphaerox.influx_sensor_widgets.glance.chart

import java.util.Locale
import kotlin.math.ceil
import kotlin.math.floor

/**
 * Time axis ticks, identical to Dart `TimeAxisTicks` and Swift `TimeAxisTicks`
 * (`fixtures/chart/time_axis_cases.json`).
 *
 * The smallest step of [LADDER_MINUTES] with at most `maxTicks` ticks in `[startMs, endMs]` wins.
 * Ticks sit on whole multiples of the step in local time (epoch + offset), so day steps start at
 * local midnight. Labels: `HH:mm` below one day, `dd.MM.` from one day on.
 */
object TimeAxisTicks {
    val LADDER_MINUTES = listOf(5, 10, 15, 30, 60, 120, 180, 360, 720, 1440, 2880, 10080)
    private const val MINUTE_MS = 60_000L

    data class Tick(
        val epochMs: Long,
        val label: String,
    )

    data class Result(
        val stepMinutes: Int?,
        val ticks: List<Tick>,
    )

    fun compute(
        startMs: Long,
        endMs: Long,
        maxTicks: Int,
        utcOffsetMinutes: Int,
    ): Result {
        if (endMs <= startMs || maxTicks < 1) return Result(null, emptyList())
        val offsetMs = utcOffsetMinutes * MINUTE_MS
        val localStart = startMs + offsetMs
        val localEnd = endMs + offsetMs

        var step = LADDER_MINUTES.firstOrNull { count(localStart, localEnd, it * MINUTE_MS) <= maxTicks } ?: LADDER_MINUTES.last()
        // Ranges beyond the ladder: double the largest step until it fits.
        while (count(localStart, localEnd, step * MINUTE_MS) > maxTicks) step *= 2

        val stepMs = step * MINUTE_MS
        val ticks = mutableListOf<Tick>()
        var t = ceilDiv(localStart, stepMs) * stepMs
        while (t <= localEnd) {
            ticks.add(Tick(t - offsetMs, label(t, step)))
            t += stepMs
        }
        return Result(if (ticks.isEmpty()) null else step, ticks)
    }

    private fun count(
        localStart: Long,
        localEnd: Long,
        stepMs: Long,
    ): Long = floorDiv(localEnd, stepMs) - ceilDiv(localStart, stepMs) + 1

    private fun floorDiv(
        a: Long,
        b: Long,
    ): Long = floor(a.toDouble() / b).toLong()

    private fun ceilDiv(
        a: Long,
        b: Long,
    ): Long = ceil(a.toDouble() / b).toLong()

    /** [localMs] is already shifted into local time, so it is read as UTC. */
    private fun label(
        localMs: Long,
        stepMinutes: Int,
    ): String {
        val totalMinutes = Math.floorDiv(localMs, MINUTE_MS)
        val minuteOfDay = Math.floorMod(totalMinutes, 1440L)
        if (stepMinutes < 1440) {
            return String.format(Locale.US, "%02d:%02d", minuteOfDay / 60, minuteOfDay % 60)
        }
        val date = java.time.LocalDate.ofEpochDay(Math.floorDiv(totalMinutes, 1440L))
        return String.format(Locale.US, "%02d.%02d.", date.dayOfMonth, date.monthValue)
    }
}
