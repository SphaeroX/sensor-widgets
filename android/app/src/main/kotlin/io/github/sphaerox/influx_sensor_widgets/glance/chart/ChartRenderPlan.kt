package io.github.sphaerox.influx_sensor_widgets.glance.chart

import io.github.sphaerox.influx_sensor_widgets.model.ChartStyle
import java.util.Locale

/**
 * Pure geometry of a styled history chart. The bitmap renderer only draws what
 * this plan describes, so the layout is unit-testable without Android classes.
 */
data class ChartRenderPlan(
    val width: Int,
    val height: Int,
    val left: Float,
    val top: Float,
    val right: Float,
    val bottom: Float,
    /** Pixel positions (x, y) of the data points; y grows downward. */
    val points: List<Pair<Float, Float>>,
    val gradient: ChartGradient?,
    val gridYs: List<Float>,
    val minIndex: Int,
    val maxIndex: Int,
    /** (top label, bottom label) when axis labels are enabled. */
    val axisLabels: Pair<String, String>?,
    /** Time axis labels (x, text) below the chart; empty without axes or point times. */
    val xTicks: List<Pair<Float, String>> = emptyList(),
) {
    companion object {
        /** Dimension caps; the pixel budget itself is enforced by WidgetSizing.chartBitmapSize. */
        const val MAX_WIDTH = 800
        const val MAX_HEIGHT = 600

        private const val PADDING = 6f
        private const val AXIS_LEFT = 34f

        /** Height reserved below the line for the time labels. */
        const val TIME_AXIS_HEIGHT = 16f

        /** Horizontal room per time label; small widgets get at most 3 labels. */
        private const val PX_PER_TIME_LABEL = 90f

        /**
         * With axes and one increasing time per value ([timestamps], epoch ms), points are placed
         * by time (gaps stay visible) and the time axis is filled; otherwise the layout is the
         * index-based one of before.
         */
        fun create(
            values: List<Double>,
            style: ChartStyle,
            width: Int,
            height: Int,
            timestamps: List<Long>? = null,
            utcOffsetMinutes: Int = 0,
        ): ChartRenderPlan? {
            if (values.size < 2) return null
            val w = width.coerceIn(1, MAX_WIDTH)
            val h = height.coerceIn(1, MAX_HEIGHT)
            val times =
                timestamps?.takeIf { t ->
                    style.showAxes && t.size == values.size && t.zipWithNext().all { (a, b) -> b > a }
                }

            val dataMin = values.min()
            val dataMax = values.max()
            var minValue = dataMin
            var maxValue = dataMax
            if (maxValue == minValue) {
                minValue -= 1.0
                maxValue += 1.0
            }

            val left = if (style.showAxes) AXIS_LEFT else PADDING
            val top = PADDING
            val right = w - PADDING
            val bottom = h - PADDING - (if (times != null) TIME_AXIS_HEIGHT else 0f)
            val drawWidth = right - left
            val drawHeight = bottom - top

            fun xAt(i: Int): Float =
                if (times == null) {
                    left + drawWidth * i / (values.size - 1)
                } else {
                    left + drawWidth * ((times[i] - times.first()).toFloat() / (times.last() - times.first()))
                }

            val points =
                values.mapIndexed { i, v ->
                    val y = bottom - (drawHeight * (v - minValue) / (maxValue - minValue)).toFloat()
                    xAt(i) to y
                }

            val xTicks =
                if (times == null) {
                    emptyList()
                } else {
                    val span = (times.last() - times.first()).toFloat()
                    TimeAxisTicks
                        .compute(
                            startMs = times.first(),
                            endMs = times.last(),
                            maxTicks = (drawWidth / PX_PER_TIME_LABEL).toInt().coerceIn(2, 4),
                            utcOffsetMinutes = utcOffsetMinutes,
                        ).ticks
                        .map { tick -> left + drawWidth * ((tick.epochMs - times.first()).toFloat() / span) to tick.label }
                }

            return ChartRenderPlan(
                width = w,
                height = h,
                left = left,
                top = top,
                right = right,
                bottom = bottom,
                points = points,
                gradient = ChartColor.buildGradient(style.colorStops, minValue, maxValue),
                gridYs = if (style.showGrid) (0..3).map { top + drawHeight * it / 3 } else emptyList(),
                minIndex = values.indexOf(dataMin),
                maxIndex = values.indexOf(dataMax),
                axisLabels =
                    if (style.showAxes) {
                        String.format(Locale.US, "%.1f", dataMax) to String.format(Locale.US, "%.1f", dataMin)
                    } else {
                        null
                    },
                xTicks = xTicks,
            )
        }
    }
}
