import SwiftUI
import AscentCore

/// The app's colors, from the approved mockup (iOS-native, always dark, gold accent).
/// Unlocked color themes swap the accent.
enum Theme {
    static let card = Color(white: 0.11)    // raised panels
    static let track = Color(white: 0.22)   // empty part of rings and bars

    /// The accent color for a theme reward id (see Rewards.themes in AscentCore).
    static func accent(_ themeID: String?) -> Color {
        switch Rewards.find(themeID)?.symbol {
        case "teal": return Color(red: 0.20, green: 0.82, blue: 0.75)
        case "violet": return Color(red: 0.62, green: 0.52, blue: 1.00)
        case "ember": return Color(red: 0.98, green: 0.42, blue: 0.24)
        case "ice": return Color(red: 0.55, green: 0.80, blue: 1.00)
        default: return Color(red: 0.96, green: 0.72, blue: 0.24) // gold
        }
    }
}

/// A rounded dark card, used all over the app.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// A thin progress bar in the accent color.
struct Bar: View {
    var fraction: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(.tint).frame(width: geo.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: 5)
    }
}
