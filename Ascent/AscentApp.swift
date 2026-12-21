import SwiftUI

/// The app's starting point. It creates the shared AppModel and shows RootView.
@main
struct AscentApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark) // Ascent is always dark.
                .tint(Theme.gold)
        }
    }
}

/// Picks which screen to show.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let problem = model.problem {
            ProblemView(message: problem)
        } else if let hero = model.save.hero {
            HomeView(hero: hero)
        } else {
            OnboardingView()
        }
    }
}

/// Shown only if the save file can't be opened. Nothing is overwritten.
struct ProblemView: View {
    let message: String

    var body: some View {
        ContentUnavailableView(
            "Can't open your save",
            systemImage: "exclamationmark.triangle",
            description: Text(message))
    }
}
