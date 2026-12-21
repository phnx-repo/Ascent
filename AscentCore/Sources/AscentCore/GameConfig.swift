// GameConfig: every game number lives here, so they are easy to tune.
// Later phases add the XP curve, stat gains and quest rewards to this file.

public enum GameConfig {
    /// The level a brand-new hero starts at.
    public static let startingLevel = 1

    /// Heroes younger than this get lighter plans, and the AI stays off.
    public static let adultAge = 18

    /// Longest hero name allowed (in letters).
    public static let maxNameLength = 20
}
