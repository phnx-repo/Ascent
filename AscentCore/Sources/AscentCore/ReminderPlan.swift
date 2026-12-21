import Foundation

/// Works out WHEN reminders should go off. The app only does the actual scheduling.
public enum ReminderPlan {
    /// Daily nudges for the next `days` days at the chosen time.
    /// Skips today if you already trained or the time has passed.
    public static func dailyDates(now: Date, trainedToday: Bool, hour: Int, minute: Int,
                                  days: Int = 7, calendar: Calendar) -> [Date] {
        (0..<days).compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let time = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) else { return nil }
            if offset == 0 && (trainedToday || time <= now) { return nil }
            return time
        }
    }

    /// The "you're falling behind" nudge: on the last day you can still hit your weekly
    /// target by training every remaining day. Nil if you're on track or it's too late.
    public static func behindDate(now: Date, workouts: [WorkoutSession], weeklyTarget: Int,
                                  hour: Int, minute: Int, calendar: Calendar) -> Date? {
        let week = GameCalendar.weekInterval(now, calendar)
        let trained = GameCalendar.trainingDays(workouts, in: week, calendar)
        let missing = weeklyTarget - trained
        guard missing > 0,
              let day = calendar.date(byAdding: .day, value: 7 - missing, to: week.start),
              let time = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
              time > now else { return nil }
        return time
    }
}
