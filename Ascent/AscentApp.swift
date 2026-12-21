import SwiftUI
import AscentCore

/// The app's starting point.
@main
struct AscentApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark) // always dark
        }
    }
}

/// Picks the first screen: a warning if the save can't be read, the hero setup, or the tabs.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = Tab.today

    enum Tab { case today, quests, train, coach, hero }

    var body: some View {
        Group {
            if let problem = model.loadProblem {
                ContentUnavailableView("Save not loaded", systemImage: "exclamationmark.triangle", description: Text(problem))
            } else if model.save.hero == nil {
                OnboardingView()
            } else {
                TabView(selection: $tab) {
                    HomeView(tab: $tab).tabItem { Label("Today", systemImage: "house.fill") }.tag(Tab.today)
                    QuestsView().tabItem { Label("Quests", systemImage: "scroll.fill") }.tag(Tab.quests)
                    TrainView().tabItem { Label("Train", systemImage: "figure.strengthtraining.traditional") }.tag(Tab.train)
                    CoachView().tabItem { Label("Coach", systemImage: "bubble.left.and.bubble.right.fill") }.tag(Tab.coach)
                    HeroView().tabItem { Label("Hero", systemImage: "person.crop.circle.fill") }.tag(Tab.hero)
                }
            }
        }
        .tint(Theme.accent(model.save.hero?.themeID))
        .overlay(alignment: .top) { BannerView() }
        .sheet(item: Bindable(model).workoutResult) { box in
            WorkoutResultView(result: box.result)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refresh() }
        }
    }
}

/// A small message that slides in at the top, then hides by itself.
struct BannerView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let text = model.banner {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Theme.card, in: Capsule())
                .overlay(Capsule().stroke(.tint.opacity(0.6)))
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .onTapGesture { model.banner = nil }
                .task(id: text) {
                    try? await Task.sleep(for: .seconds(3.5))
                    withAnimation { model.banner = nil }
                }
        }
    }
}
