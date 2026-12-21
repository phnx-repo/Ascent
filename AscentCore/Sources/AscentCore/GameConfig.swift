// GameConfig: every game number lives here, so they are easy to tune.
// Change a number, push to GitHub, and the next build uses it.

public enum GameConfig {
    // MARK: Hero
    /// Heroes younger than this get lighter plans, and the AI stays off.
    public static let adultAge = 18
    /// Longest hero name allowed (in letters).
    public static let maxNameLength = 20

    // MARK: Levels ("fast, then slower")
    /// XP to go from level 1 to 2. Each level after that costs `levelStepXP` more.
    /// With these numbers, level 10 takes about 5-6 weeks of 4 workouts a week.
    public static let levelBaseXP = 150
    public static let levelStepXP = 50

    // MARK: XP from workouts
    /// Flat reward for finishing any workout.
    public static let finishWorkoutXP = 50
    /// Work XP: 1 XP per rep, and 1 XP per this many seconds of holds or cardio.
    public static let xpPerRep = 1
    public static let secondsPerXP = 5
    /// Most work XP you can earn in one day (stops "farming" with huge sets).
    public static let dailyWorkXPCap = 150
    /// Bonus for beating a personal record, and the most records paid per workout.
    public static let recordXP = 25
    public static let maxRecordsPaidPerWorkout = 3

    // MARK: Stats
    /// A stat's value grows with the square root of its XP, so it slows down over time.
    /// value = 1 + sqrt(statXP / statXPDivisor)
    public static let statXPDivisor = 20.0
    /// Discipline only grows from showing up: per workout day, and per week you hit your target.
    public static let disciplinePerWorkoutDay = 20
    public static let disciplinePerTargetWeek = 60

    // MARK: Quests
    public static let dailyQuestXP = 20
    public static let dailyAnyWorkoutXP = 15
    public static let weeklyDaysQuestXP = 100
    public static let weeklyRepsQuestXP = 75
    public static let weeklyBodyLogQuestXP = 30
    public static let bossXP = 150
    public static let chainStepXP = 50

    // MARK: Streak
    /// Default target, changeable in Settings.
    public static let defaultWeeklyTarget = 4
    /// Every this many target weeks earns a shield. You can hold at most `maxShields`.
    public static let weeksPerShield = 4
    public static let maxShields = 2

    // MARK: Workouts
    public static let setsPerExercise = 3
    public static let defaultRestSeconds = 60
    /// Under 18: targets stop at this share of an exercise's adult maximum,
    /// and go up in half-size steps.
    public static let minorTargetCapShare = 0.6

    // MARK: Class
    // MARK: Coach (AI)
    /// Google's free Gemini model. "latest" follows Google's newest Flash model.
    public static let defaultCoachModel = "gemini-flash-latest"
    /// Most chat lines kept in the save, and most sent to the Coach as memory.
    public static let maxChatLines = 60
    public static let chatLinesSentToCoach = 12
    /// A Coach plan may raise a target at most this much above your best set.
    public static let coachMaxRaise = 1.15
    /// Most exercises and sets the Coach may put in one plan.
    public static let coachMaxExercises = 8
    public static let coachMaxSets = 5

    /// Days of training used to pick your class, and the share one area needs to win.
    public static let classWindowDays = 28
    public static let classMinShare = 0.35
}
