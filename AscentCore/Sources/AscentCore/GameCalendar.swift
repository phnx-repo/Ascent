import Foundation

/// Day and week helpers. Weeks start on Monday.
public enum GameCalendar {
    /// The calendar the game uses: Gregorian, Monday first, in the phone's time zone.
    public static func make(timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2 // Monday
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    /// Midnight at the start of the Monday of this date's week.
    public static func startOfWeek(_ date: Date, _ calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        // weekday: 1 = Sunday ... 7 = Saturday. Days since Monday: Mon 0 ... Sun 6.
        let sinceMonday = (calendar.component(.weekday, from: day) + 5) % 7
        return calendar.date(byAdding: .day, value: -sinceMonday, to: day) ?? day
    }

    /// 0 for Monday ... 6 for Sunday.
    public static func weekdayIndex(_ date: Date, _ calendar: Calendar) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    /// Text key for a day, for example "2026-12-21".
    public static func dayKey(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Text key for a week: the day key of its Monday.
    public static func weekKey(_ date: Date, _ calendar: Calendar) -> String {
        dayKey(startOfWeek(date, calendar), calendar)
    }

    /// The whole day containing `date`.
    public static func dayInterval(_ date: Date, _ calendar: Calendar) -> DateInterval {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return DateInterval(start: start, end: end)
    }

    /// The whole Monday-to-Sunday week containing `date`.
    public static func weekInterval(_ date: Date, _ calendar: Calendar) -> DateInterval {
        let start = startOfWeek(date, calendar)
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        return DateInterval(start: start, end: end)
    }

    /// Number of different days with at least one workout inside `interval`.
    public static func trainingDays(_ workouts: [WorkoutSession], in interval: DateInterval,
                                    _ calendar: Calendar) -> Int {
        Set(workouts.filter { interval.contains($0.date) && $0.date < interval.end }
            .map { dayKey($0.date, calendar) }).count
    }
}
