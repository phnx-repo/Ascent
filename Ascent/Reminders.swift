import Foundation
import UserNotifications
import AscentCore

/// Local reminders (made on the phone, no internet or push service needed).
/// ReminderPlan in AscentCore decides the times; this file only schedules them.
enum Reminders {
    /// Asks for permission once. iPhone shows its own "Allow notifications?" popup.
    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Clears old reminders and schedules fresh ones from the current save.
    static func reschedule(for save: SaveData, calendar: Calendar) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard save.hero != nil else { return }
        let settings = save.settings
        let now = Date()

        if settings.dailyReminder {
            let today = GameCalendar.dayInterval(now, calendar)
            let trainedToday = save.workouts.contains { $0.date >= today.start && $0.date < today.end }
            let dates = ReminderPlan.dailyDates(now: now, trainedToday: trainedToday,
                                                hour: settings.reminderHour, minute: settings.reminderMinute, calendar: calendar)
            for (index, date) in dates.enumerated() {
                add(center, id: "daily-\(index)", date: date, calendar: calendar,
                    title: "Time to train", body: "A short workout keeps your streak growing.")
            }
        }
        if settings.behindReminder,
           let date = ReminderPlan.behindDate(now: now, workouts: save.workouts, weeklyTarget: settings.weeklyTarget,
                                              hour: settings.reminderHour, minute: settings.reminderMinute, calendar: calendar) {
            add(center, id: "behind", date: date, calendar: calendar,
                title: "Your weekly target is close",
                body: "Train today and every day left this week to hit \(settings.weeklyTarget) days. A shield can also save you.")
        }
    }

    private static func add(_ center: UNUserNotificationCenter, id: String, date: Date, calendar: Calendar,
                            title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
