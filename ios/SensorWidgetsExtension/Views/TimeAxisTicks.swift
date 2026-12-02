import Foundation

/// Time axis ticks, identical to Dart and Kotlin `TimeAxisTicks` (`fixtures/chart/time_axis_cases.json`).
///
/// The smallest step of `ladderMinutes` with at most `maxTicks` ticks in `[startMs, endMs]` wins.
/// Ticks sit on whole multiples of the step in local time (epoch + offset), so day steps start at
/// local midnight. Labels: `HH:mm` below one day, `dd.MM.` from one day on.
public enum TimeAxisTicks {
    public static let ladderMinutes = [5, 10, 15, 30, 60, 120, 180, 360, 720, 1440, 2880, 10080]
    private static let minuteMs: Int64 = 60_000

    public struct Tick: Equatable {
        public let epochMs: Int64
        public let label: String

        public var date: Date { Date(timeIntervalSince1970: Double(epochMs) / 1000) }
    }

    public struct Result: Equatable {
        public let stepMinutes: Int?
        public let ticks: [Tick]
    }

    public static func compute(startMs: Int64, endMs: Int64, maxTicks: Int, utcOffsetMinutes: Int) -> Result {
        guard endMs > startMs, maxTicks >= 1 else { return Result(stepMinutes: nil, ticks: []) }
        let offsetMs = Int64(utcOffsetMinutes) * minuteMs
        let localStart = startMs + offsetMs
        let localEnd = endMs + offsetMs

        var step = ladderMinutes.first { count(localStart, localEnd, Int64($0) * minuteMs) <= maxTicks } ?? ladderMinutes.last!
        // Ranges beyond the ladder: double the largest step until it fits.
        while count(localStart, localEnd, Int64(step) * minuteMs) > maxTicks {
            step *= 2
        }

        let stepMs = Int64(step) * minuteMs
        var ticks: [Tick] = []
        var tick = ceilDiv(localStart, stepMs) * stepMs
        while tick <= localEnd {
            ticks.append(Tick(epochMs: tick - offsetMs, label: label(localMs: tick, stepMinutes: step)))
            tick += stepMs
        }
        return Result(stepMinutes: ticks.isEmpty ? nil : step, ticks: ticks)
    }

    /// Ticks for a chart of `series` in the device time zone (offset at the last point).
    public static func forSeries(_ series: [SensorDataPoint], maxTicks: Int) -> [Tick] {
        guard let first = series.first?.timestamp, let last = series.last?.timestamp else { return [] }
        let offset = TimeZone.current.secondsFromGMT(for: last) / 60
        return compute(
            startMs: Int64((first.timeIntervalSince1970 * 1000).rounded()),
            endMs: Int64((last.timeIntervalSince1970 * 1000).rounded()),
            maxTicks: maxTicks,
            utcOffsetMinutes: offset
        ).ticks
    }

    private static func count(_ localStart: Int64, _ localEnd: Int64, _ stepMs: Int64) -> Int {
        Int(floorDiv(localEnd, stepMs) - ceilDiv(localStart, stepMs) + 1)
    }

    private static func floorDiv(_ a: Int64, _ b: Int64) -> Int64 {
        Int64((Double(a) / Double(b)).rounded(.down))
    }

    private static func ceilDiv(_ a: Int64, _ b: Int64) -> Int64 {
        Int64((Double(a) / Double(b)).rounded(.up))
    }

    /// `localMs` is already shifted into local time, so it is read as UTC.
    private static func label(localMs: Int64, stepMinutes: Int) -> String {
        let totalMinutes = floorDiv(localMs, minuteMs)
        let minuteOfDay = ((totalMinutes % 1440) + 1440) % 1440
        if stepMinutes < 1440 {
            return String(format: "%02d:%02d", Int(minuteOfDay / 60), Int(minuteOfDay % 60))
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = Date(timeIntervalSince1970: Double(floorDiv(totalMinutes, 1440)) * 86_400)
        let parts = calendar.dateComponents([.day, .month], from: date)
        return String(format: "%02d.%02d.", parts.day ?? 0, parts.month ?? 0)
    }
}
