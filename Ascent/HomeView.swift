import SwiftUI
import AscentCore

/// Home screen. Phase 1 shows only the hero card; later phases add stats and quests.
struct HomeView: View {
    let hero: HeroProfile

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    heroCard
                    Text("Build \(Self.buildNumber)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("Today")
        }
    }

    private var heroCard: some View {
        HStack(spacing: 16) {
            AvatarRing(progress: 0) // XP arrives in Phase 3, so the ring starts empty.
            VStack(alignment: .leading, spacing: 6) {
                Text(hero.name)
                    .font(.title2.bold())
                HStack(spacing: 6) {
                    Text("Level \(hero.level)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.gold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Theme.gold.opacity(0.18), in: Capsule())
                    Text("Age \(hero.age())")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
    }

    /// The build number GitHub stamps on each .ipa, so you can tell builds apart.
    private static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
    }
}

/// A person icon inside a ring that fills up with XP (0 = empty, 1 = full).
struct AvatarRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90)) // start filling from the top
            Image(systemName: "person.fill")
                .font(.system(size: 30))
                .foregroundStyle(Theme.gold)
        }
        .frame(width: 76, height: 76)
    }
}
