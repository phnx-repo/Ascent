import SwiftUI
import AscentCore

/// The Train tab: today's plan, logging sets, the rest timer, and your history.
struct TrainView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Group {
                if let current = model.save.inProgress {
                    WorkoutLogger(current: current)
                } else {
                    StartWorkoutView()
                }
            }
            .navigationTitle("Train")
        }
    }
}

/// Shown when no workout is running: the next plan and your history.
private struct StartWorkoutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                let plan = model.save.nextPlan ?? Planner.nextPlan(history: model.save.workouts, isMinor: model.isMinor)
                Text(plan.title).font(.headline)
                if plan.fromCoach { Label("Planned by Coach", systemImage: "sparkles").font(.caption).foregroundStyle(.tint) }
                ForEach(plan.exercises) { item in
                    HStack {
                        Text(ExerciseCatalog.name(item.exerciseID))
                        Spacer()
                        Text("\(item.sets) × \(format(item.exerciseID, item.target))").foregroundStyle(.secondary)
                    }
                }
                if let note = plan.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                Button("Start Workout") {
                    model.update { $0.startWorkout(now: .now, calendar: model.calendar) }
                }
                .fontWeight(.semibold)
            } header: { Text("Next workout") }

            Section {
                if model.save.workouts.isEmpty {
                    Text("No workouts yet. Your first one shows up here.").foregroundStyle(.secondary)
                }
                ForEach(model.save.workouts.reversed()) { workout in
                    NavigationLink { WorkoutDetail(workout: workout) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(workout.date.formatted(date: .abbreviated, time: .shortened))
                            Text("\(workout.sets.count) sets · \(workout.durationSeconds / 60) min · +\(workout.xpEarned) XP")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: { Text("History") }
        }
    }
}

/// One past workout, with a delete button (which also takes back its XP).
private struct WorkoutDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let workout: WorkoutSession
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section {
                ForEach(Array(workout.sets.enumerated()), id: \.offset) { _, set in
                    HStack {
                        Text(ExerciseCatalog.name(set.exerciseID))
                        Spacer()
                        Text(format(set.exerciseID, set.value)).foregroundStyle(.secondary)
                        if workout.newRecords.contains(set.exerciseID) {
                            Image(systemName: "trophy.fill").foregroundStyle(.tint)
                        }
                    }
                }
            }
            Section {
                LabeledContent("XP earned", value: "+\(workout.xpEarned)")
                LabeledContent("Time", value: "\(workout.durationSeconds / 60) min")
            }
            Section {
                Button("Delete Workout", role: .destructive) { confirmDelete = true }
            } footer: {
                Text("Deleting takes back the XP and stats this workout gave.")
            }
        }
        .navigationTitle(workout.date.formatted(date: .abbreviated, time: .omitted))
        .confirmationDialog("Delete this workout?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                model.update { $0.deleteWorkout(workout.id) }
                dismiss()
            }
        }
    }
}

/// The running workout: log sets, rest between them, then finish.
private struct WorkoutLogger: View {
    @Environment(AppModel.self) private var model
    let current: InProgressWorkout
    @State private var restEnds: Date?
    @State private var showPicker = false
    @State private var confirmCancel = false

    var body: some View {
        List {
            if let restEnds {
                Section { RestTimer(ends: restEnds) { self.restEnds = nil } }
            }
            if let note = current.plan.note {
                Section { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            ForEach(current.plan.exercises) { item in
                ExerciseCard(item: item, done: current.sets.filter { $0.exerciseID == item.exerciseID }) { value in
                    model.update { $0.logSet(LoggedSet(exerciseID: item.exerciseID, value: value)) }
                    Feedback.play(.set, sounds: model.save.settings.sounds, haptics: model.save.settings.haptics)
                    restEnds = Date().addingTimeInterval(TimeInterval(model.save.settings.restSeconds))
                }
            }
            Section {
                Button { showPicker = true } label: { Label("Add Exercise", systemImage: "plus") }
                if !current.sets.isEmpty {
                    Button { model.update { $0.undoLastSet() } } label: { Label("Undo Last Set", systemImage: "arrow.uturn.backward") }
                }
            }
            Section {
                Button("Finish Workout") { model.finishWorkout() }
                    .fontWeight(.semibold)
                    .disabled(current.sets.isEmpty)
                Button("Cancel Workout", role: .destructive) { confirmCancel = true }
            } footer: {
                Text("Your sets are saved as you go, so closing the app loses nothing.")
            }
        }
        .sheet(isPresented: $showPicker) {
            ExercisePicker { id in
                model.update { $0.addExercise(id, now: .now, calendar: model.calendar) }
            }
        }
        .confirmationDialog("Cancel this workout? Logged sets are thrown away.", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel Workout", role: .destructive) { model.update { $0.cancelWorkout() } }
        }
    }
}

/// One exercise in the running workout: target, sets done, and a stepper to log the next set.
private struct ExerciseCard: View {
    let item: PlannedExercise
    let done: [LoggedSet]
    let log: (Int) -> Void
    @State private var value: Int?

    var body: some View {
        let exercise = ExerciseCatalog.find(item.exerciseID)
        let step = exercise?.kind == .seconds ? 5 : 1
        let current = value ?? item.target
        Section {
            HStack {
                Text("Target \(item.sets) × \(format(item.exerciseID, item.target))").foregroundStyle(.secondary)
                Spacer()
                Text("\(done.count)/\(item.sets)").foregroundStyle(done.count >= item.sets ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            }
            if !done.isEmpty {
                Text(done.map { format(item.exerciseID, $0.value) }.joined(separator: " · "))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            HStack {
                Stepper(format(item.exerciseID, current), value: Binding(get: { current }, set: { value = max(1, $0) }),
                        in: 1...999, step: step)
                Button("Log") { log(current) }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(.black)
            }
        } header: {
            Text(ExerciseCatalog.name(item.exerciseID))
        }
    }
}

/// Counts down the rest between sets. Buzzes and chimes when it ends.
private struct RestTimer: View {
    @Environment(AppModel.self) private var model
    let ends: Date
    let finished: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(ends.timeIntervalSince(context.date).rounded(.up)))
            HStack {
                Label("Rest", systemImage: "timer")
                Spacer()
                Text("\(left / 60):" + String(format: "%02d", left % 60)).font(.title2.monospacedDigit().bold())
                Button("Skip") { finished() }.buttonStyle(.bordered)
            }
            .onChange(of: left == 0) { _, isDone in
                if isDone {
                    Feedback.play(.restDone, sounds: model.save.settings.sounds, haptics: model.save.settings.haptics)
                    finished()
                }
            }
        }
    }
}

/// A list of every exercise, grouped by body area.
struct ExercisePicker: View {
    @Environment(\.dismiss) private var dismiss
    let pick: (String) -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(MuscleGroup.allCases, id: \.self) { group in
                    Section(group.rawValue.capitalized) {
                        ForEach(ExerciseCatalog.all.filter { $0.group == group }) { exercise in
                            Button(exercise.name) { pick(exercise.id); dismiss() }
                        }
                    }
                }
            }
            .navigationTitle("Add Exercise")
            .toolbar { Button("Close") { dismiss() } }
        }
    }
}

/// The sheet after finishing a workout: XP breakdown, records, level-ups and unlocks.
struct WorkoutResultView: View {
    @Environment(\.dismiss) private var dismiss
    let result: WorkoutResult

    var body: some View {
        NavigationStack {
            List {
                if result.leveledUp {
                    Section {
                        VStack(spacing: 6) {
                            Image(systemName: "star.circle.fill").font(.system(size: 56)).foregroundStyle(.tint)
                            Text("Level \(result.levelAfter)!").font(.largeTitle.bold())
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                Section("XP") {
                    LabeledContent("Workout finished", value: "+\(result.finishXP)")
                    LabeledContent("Work done", value: "+\(result.workXP)")
                    if result.recordXP > 0 { LabeledContent("Personal records", value: "+\(result.recordXP)") }
                    LabeledContent("Total", value: "+\(result.totalXP)").fontWeight(.semibold)
                    if result.hitDailyCap {
                        Text("You reached today's work XP limit. Rest counts too!").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if !result.records.isEmpty {
                    Section("New records") {
                        ForEach(result.records, id: \.self) { id in
                            Label(ExerciseCatalog.name(id), systemImage: "trophy.fill")
                        }
                    }
                }
                let gains = Stat.allCases.filter { (result.statGain[$0] ?? 0) > 0 }
                if !gains.isEmpty {
                    Section("Stats trained") {
                        ForEach(gains, id: \.self) { stat in
                            LabeledContent(stat.name, value: "+\(result.statGain[stat] ?? 0) stat XP")
                        }
                    }
                }
                if !result.unlocked.isEmpty {
                    Section("Unlocked") {
                        ForEach(result.unlocked.compactMap { Rewards.find($0) }) { reward in
                            Label(reward.name, systemImage: rewardIcon(reward))
                        }
                    }
                }
            }
            .navigationTitle("Workout Complete")
            .toolbar { Button("Done") { dismiss() }.fontWeight(.semibold) }
        }
    }
}

/// "12 reps" or "30 s" for an exercise id.
func format(_ exerciseID: String, _ value: Int) -> String {
    (ExerciseCatalog.find(exerciseID)?.kind ?? .reps).format(value)
}

/// Icon for a reward in lists. Gear and badges have their own symbol; titles and themes use a shared one.
func rewardIcon(_ reward: Reward) -> String {
    switch reward.kind {
    case .gear, .badge: return reward.symbol
    case .title: return "textformat"
    case .theme: return "paintpalette.fill"
    }
}
