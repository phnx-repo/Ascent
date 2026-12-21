import SwiftUI
import AscentCore

/// The "Today" screen, laid out like the approved mockup.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Binding var tab: RootView.Tab

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if let hero = model.save.hero {
                        HeroCard(hero: hero, heroClass: model.heroClass)
                        StatsRow(hero: hero)
                    }
                    WeekCard()
                    dailyQuests
                    Button {
                        if model.save.inProgress == nil {
                            model.update { $0.startWorkout(now: .now, calendar: model.calendar) }
                        }
                        tab = .train
                    } label: {
                        Text(model.save.inProgress == nil ? "Start Workout" : "Continue Workout")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(.black)
                }
                .padding()
            }
            .navigationTitle("Today")
            .toolbar {
                NavigationLink { SettingsView() } label: { Image(systemName: "gearshape") }
            }
        }
    }

    private var dailyQuests: some View {
        VStack(alignment: .leading, spacing: 8) {
            let done = model.save.quests.daily.filter(\.claimed).count
            HStack {
                Text("DAILY QUESTS").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Text("\(done) OF \(model.save.quests.daily.count)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            Card {
                ForEach(model.save.quests.daily) { quest in
                    QuestRow(quest: quest)
                    if quest.id != model.save.quests.daily.last?.id { Divider() }
                }
            }
        }
    }
}

/// Avatar ring, name, title, level and XP.
struct HeroCard: View {
    let hero: HeroProfile
    let heroClass: HeroClass

    var body: some View {
        let progress = hero.levelProgress
        Card {
            HStack(spacing: 16) {
                AvatarRing(progress: progress.fraction, symbol: heroClass.symbol,
                           gear: Rewards.find(hero.gearID)?.symbol)
                VStack(alignment: .leading, spacing: 4) {
                    Text(hero.name).font(.title2.bold())
                    if let title = Rewards.find(hero.titleID)?.name {
                        Text(title).font(.subheadline).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 6) {
                        Chip(text: "Level \(progress.level)", accent: true)
                        Chip(text: heroClass.name, accent: false)
                    }
                    Text("\(progress.intoLevel) / \(progress.needed) XP")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// Small rounded label, like "Level 7" or "Climber".
struct Chip: View {
    let text: String
    let accent: Bool
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .foregroundStyle(accent ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .background(accent ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(Theme.track), in: Capsule())
    }
}

/// The four stats in one row.
struct StatsRow: View {
    let hero: HeroProfile
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Stat.allCases, id: \.self) { stat in
                let value = hero.statValue(stat)
                VStack(alignment: .leading, spacing: 6) {
                    Text(stat.short).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    Text("\(value)").font(.title3.bold())
                    // The bar shows progress towards the next stat point.
                    Bar(fraction: hero.statFraction(stat))
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}

/// This week's training days, streak and shields.
struct WeekCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let target = model.save.settings.weeklyTarget
        let week = GameCalendar.weekInterval(.now, model.calendar)
        let days = GameCalendar.trainingDays(model.save.workouts, in: week, model.calendar)
        let streak = model.save.streak
        Card {
            HStack {
                Text("This week").font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(days) of \(target) days").font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
            }
            HStack {
                HStack(spacing: 6) {
                    ForEach(0..<max(target, days), id: \.self) { index in
                        Image(systemName: index < days ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .foregroundStyle(index < days ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.track))
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("**\(streak.weeks)-week** streak").font(.footnote)
                    Text("\(streak.shields) shield\(streak.shields == 1 ? "" : "s")").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// The avatar: your class figure inside an XP ring, with your gear emblem as a badge.
struct AvatarRing: View {
    var progress: Double
    var symbol: String
    var gear: String?
    var size: CGFloat = 84

    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: 7)
            Circle()
                .trim(from: 0, to: max(0.02, progress))
                .stroke(.tint, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle().fill(Theme.track.opacity(0.5)).padding(12)
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.tint)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if let gear {
                Image(systemName: gear)
                    .font(.system(size: size * 0.16, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(6)
                    .background(.tint, in: Circle())
            }
        }
    }
}
