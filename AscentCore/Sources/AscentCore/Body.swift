import Foundation

/// One body check-in. Every field is optional: log only what you want.
/// Always stored in kg and cm; the screen converts if you pick pounds and inches.
public struct BodyLog: Codable, Identifiable, Equatable {
    public var id: UUID
    public var date: Date
    public var weightKg: Double?
    public var waistCm: Double?
    public var chestCm: Double?
    public var armCm: Double?
    public var thighCm: Double?

    public init(id: UUID = UUID(), date: Date, weightKg: Double? = nil, waistCm: Double? = nil,
                chestCm: Double? = nil, armCm: Double? = nil, thighCm: Double? = nil) {
        self.id = id
        self.date = date
        self.weightKg = weightKg
        self.waistCm = waistCm
        self.chestCm = chestCm
        self.armCm = armCm
        self.thighCm = thighCm
    }

    /// True when at least one number was filled in.
    public var hasAnyValue: Bool {
        [weightKg, waistCm, chestCm, armCm, thighCm].contains { $0 != nil }
    }
}

/// Metric (kg, cm) or imperial (lb, in).
public enum Units: String, Codable, CaseIterable {
    case metric, imperial

    public var weightLabel: String { self == .metric ? "kg" : "lb" }
    public var lengthLabel: String { self == .metric ? "cm" : "in" }

    /// From stored kg to what the screen shows.
    public func showWeight(_ kg: Double) -> Double { self == .metric ? kg : kg / 0.45359237 }
    /// From what you typed to stored kg.
    public func storeWeight(_ value: Double) -> Double { self == .metric ? value : value * 0.45359237 }
    public func showLength(_ cm: Double) -> Double { self == .metric ? cm : cm / 2.54 }
    public func storeLength(_ value: Double) -> Double { self == .metric ? value : value * 2.54 }
}
