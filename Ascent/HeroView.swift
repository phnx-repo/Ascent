import SwiftUI
import AscentCore

/// The Hero tab: your stats, class, rewards (titles, emblems, themes, badges),
/// body log, workout history and settings.
struct HeroView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                if let hero = model.save.hero {
                    Section {
                        HeroCard(hero: hero, heroClass: model.heroClass)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                    Section("Stats") {
                        ForEach(Stat.allCases, id: \.self) { stat in
                            HStack {
                                Text(stat.name).frame(width: 90, alignment: .leading)
                                Bar(fraction: hero.statFraction(stat))
                                Text("\(hero.statValue(stat))").monospacedDigit().frame(width: 32, alignment: .trailing)
                            }
                        }
                    }
                    Section {
                        Label(model.heroClass.name, systemImage: model.heroClass.symbol)
                        Text(model.heroClass.detail).font(.footnote).foregroundStyle(.secondary)
                    } header: { Text("Class") } footer: { Text("Your class follows what you trained most in the last few weeks.") }
                }

                Section("Rewards") {
                    NavigationLink { RewardsView() } label: {
                        Label("Titles, emblems, themes & badges", systemImage: "trophy")
                    }
                }
                Section("Records & body") {
                    NavigationLink { RecordsView() } label: { Label("Personal records", systemImage: "medal") }
                    NavigationLink { BodyView() } label: { Label("Body weight & measurements", systemImage: "scalemass") }
                    NavigationLink { HistoryView() } label: { Label("Workout history", systemImage: "clock.arrow.circlepath") }
                }
                Section {
                    NavigationLink { SettingsView() } label: { Label("Settings & backup", systemImage: "gearshape") }
                }
            }
            .navigationTitle("Hero")
        }
    }
}

// MARK: Rewards

/// Every reward, locked or unlocked. Tap an unlocked title, emblem or theme to use it.
struct RewardsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let milestones = Milestones(save: model.save)
        let hero = model.save.hero
        List {
            rewardSection("Titles", Rewards.titles, milestones, selected: hero?.titleID) { id in
                model.update { $0.hero?.titleID = id }
            }
            rewardSection("Avatar emblems", Rewards.gear, milestones, selected: hero?.gearID) { id in
                let current = model.save.hero?.gearID
                model.update { $0.hero?.gearID = (current == id) ? nil : id } // tap again to take it off
            }
            rewardSection("Color themes", Rewards.themes, milestones, selected: hero?.themeID) { id in
                model.update { $0.hero?.themeID = id }
            }
            rewardSection("Badges", Rewards.badges, milestones, selected: nil, choose: nil)
        }
        .navigationTitle("Rewards")
    }

    private func rewardSection(_ title: String, _ rewards: [Reward], _ m: Milestones,
                               selected: String?, choose: ((String) -> Void)?) -> some View {
        Section(title) {
            ForEach(rewards) { reward in
                let open = reward.unlocked(m)
                Button {
                    if open { choose?(reward.id) }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: open ? (reward.symbol.isEmpty ? "star.fill" : reward.symbol) : "lock.fill")
                            .frame(width: 26)
                            .foregroundStyle(open ? AnyShapeStyle(reward.kind == .theme ? AnyShapeStyle(Theme.accent(reward.id)) : AnyShapeStyle(.tint)) : AnyShapeStyle(.secondary))
                        VStack(alignment: .leading) {
                            Text(reward.name).foregroundStyle(open ? .primary : .secondary)
                            Text(reward.how).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if selected == reward.id { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                }
                .disabled(!open || choose == nil)
            }
        }
    }
}

// MARK: Records

/// Your best single set for every exercise you've done.
struct RecordsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let best = Progression.bestSets(in: model.save.workouts)
        List {
            if best.isEmpty {
                Text("Finish a workout to set your first records.").foregroundStyle(.secondary)
            }
            ForEach(ExerciseCatalog.all.filter { best[$0.id] != nil }) { exercise in
                HStack {
                    Text(exercise.name)
                    Spacer()
                    Text(exercise.kind.format(best[exercise.id] ?? 0)).foregroundStyle(.tint).monospacedDigit()
                }
            }
        }
        .navigationTitle("Records")
    }
}

// MARK: History

/// Past workouts, newest first. Swipe left to delete one (its XP and stats are taken back).
struct HistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.save.workouts.isEmpty {
                Text("No workouts yet.").foregroundStyle(.secondary)
            }
            ForEach(model.save.workouts.reversed()) { workout in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(workout.date, format: .dateTime.weekday(.wide).day().month())
                            .font(.headline)
                        Spacer()
                        Text("+\(workout.xpEarned) XP").foregroundStyle(.tint).font(.subheadline)
                    }
                    let ids = workout.sets.map(\.exerciseID).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                    ForEach(ids, id: \.self) { id in
                        let kind = ExerciseCatalog.find(id)?.kind ?? .reps
                        let values = workout.sets.filter { $0.exerciseID == id }.map { String($0.value) }
                        Text("\(ExerciseCatalog.name(id)): \(values.joined(separator: ", ")) \(kind == .reps ? "reps" : "s")")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if !workout.newRecords.isEmpty {
                        Label("\(workout.newRecords.count) new record\(workout.newRecords.count == 1 ? "" : "s")", systemImage: "medal.fill")
                            .font(.caption).foregroundStyle(.tint)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) {
                        model.update { $0.deleteWorkout(workout.id) }
                    }
                }
            }
        }
        .navigationTitle("History")
    }
}

// MARK: Body

/// Log body weight and measurements, and see past entries.
struct BodyView: View {
    @Environment(AppModel.self) private var model
    @State private var weight = ""
    @State private var waist = ""
    @State private var chest = ""
    @State private var arm = ""
    @State private var thigh = ""

    var body: some View {
        let units = model.save.settings.units
        List {
            Section {
                field("Weight", $weight, units.weightLabel)
                field("Waist", $waist, units.lengthLabel)
                field("Chest", $chest, units.lengthLabel)
                field("Arm", $arm, units.lengthLabel)
                field("Thigh", $thigh, units.lengthLabel)
                Button("Save entry") { saveEntry(units) }
                    .disabled([weight, waist, chest, arm, thigh].allSatisfy { number($0) == nil })
            } header: { Text("New entry") } footer: { Text("Fill in any you like. Blank ones are skipped.") }

            Section("Past entries") {
                if model.save.bodyLogs.isEmpty { Text("Nothing logged yet.").foregroundStyle(.secondary) }
                ForEach(model.save.bodyLogs.reversed()) { log in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(log.date, format: .dateTime.day().month().year()).font(.subheadline.weight(.semibold))
                        Text(summary(log, units)).font(.footnote).foregroundStyle(.secondary)
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) {
                            model.update { $0.bodyLogs.removeAll { $0.id == log.id } }
                        }
                    }
                }
            }
        }
        .navigationTitle("Body")
    }

    private func field(_ title: String, _ text: Binding<String>, _ unit: String) -> some View {
        HStack {
            Text(title)
            TextField("–", text: text).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
            Text(unit).foregroundStyle(.secondary).frame(width: 26, alignment: .leading)
        }
    }

    /// Reads a typed number. Accepts "70,5" as well as "70.5". Only sensible values count.
    private func number(_ text: String) -> Double? {
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".")), value > 0, value < 1000 else { return nil }
        return value
    }

    private func saveEntry(_ units: Units) {
        let log = BodyLog(date: .now,
                          weightKg: number(weight).map(units.storeWeight),
                          waistCm: number(waist).map(units.storeLength),
                          chestCm: number(chest).map(units.storeLength),
                          armCm: number(arm).map(units.storeLength),
                          thighCm: number(thigh).map(units.storeLength))
        guard log.hasAnyValue else { return }
        model.update { $0.bodyLogs.append(log) }
        weight = ""; waist = ""; chest = ""; arm = ""; thigh = ""
    }

    private func summary(_ log: BodyLog, _ units: Units) -> String {
        var parts: [String] = []
        func add(_ name: String, _ value: Double?, _ show: (Double) -> Double, _ label: String) {
            if let value { parts.append("\(name) \(String(format: "%.1f", show(value))) \(label)") }
        }
        add("Weight", log.weightKg, units.showWeight, units.weightLabel)
        add("Waist", log.waistCm, units.showLength, units.lengthLabel)
        add("Chest", log.chestCm, units.showLength, units.lengthLabel)
        add("Arm", log.armCm, units.showLength, units.lengthLabel)
        add("Thigh", log.thighCm, units.showLength, units.lengthLabel)
        return parts.joined(separator: " · ")
    }
}
