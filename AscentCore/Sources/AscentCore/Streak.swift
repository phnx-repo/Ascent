import Foundation

/// The weekly streak: weeks in a row where you hit your training-day target.
/// Rest days never hurt it. A shield saves the streak once when a week falls short.
public struct StreakState: Codable, Equatable {
    public var weeks: Int = 0
    public var bestWeeks: Int = 0
    public var shields: Int = 0
    /// Total weeks where you hit the target (for shields, badges and Discipline).
    public var targetWeeks: Int = 0
    /// Monday of the first week NOT yet checked. Weeks before it are settled.
    public var nextWeekToCheck: Date?

    public init() {}
}

/// What happened when finished weeks were checked (shown on the home screen).
public struct StreakReport: Equatable {
    public var hitWeeks = 0
    public var shieldsUsed = 0
    public var shieldsEarned = 0
    public var streakLost = false

    public init() {}
}

public enum Streak {
    /// Checks every finished week since the last check. Call it whenever the app opens.
    /// The current (unfinished) week is never checked, so you always have until Sunday night.
    public static func settle(_ streak: inout StreakState, workouts: [WorkoutSession],
                              weeklyTarget: Int, now: Date, calendar: Calendar) -> StreakReport {
        var report = StreakReport()
        let thisWeek = GameCalendar.startOfWeek(now, calendar)
        guard var week = streak.nextWeekToCheck else {
            streak.nextWeekToCheck = thisWeek
            return report
        }
        var checked = 0
        // Safety limit: at most ~10 years of weeks in one go.
        while week < thisWeek, checked < 520 {
            let interval = GameCalendar.weekInterval(week, calendar)
            let days = GameCalendar.trainingDays(workouts, in: interval, calendar)
            if days >= weeklyTarget {
                streak.weeks += 1
                streak.targetWeeks += 1
                report.hitWeeks += 1
                if streak.targetWeeks % GameConfig.weeksPerShield == 0, streak.shields < GameConfig.maxShields {
                    streak.shields += 1
                    report.shieldsEarned += 1
                }
            } else if streak.weeks > 0 && streak.shields > 0 {
                streak.shields -= 1
                report.shieldsUsed += 1
            } else if streak.weeks > 0 {
                streak.weeks = 0
                report.streakLost = true
            }
            streak.bestWeeks = max(streak.bestWeeks, streak.weeks)
            week = interval.end
            checked += 1
        }
        streak.nextWeekToCheck = max(week, thisWeek)
        return report
    }
}
