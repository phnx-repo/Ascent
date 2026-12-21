import SwiftUI
import AscentCore

/// The Quests tab: daily quests, weekly quests, this week's boss, and challenge chains.
struct QuestsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.save.quests.daily) { QuestRow(quest: $0) }
                } header: { Text("Daily") } footer: { Text("New ones every morning.") }

                Section {
                    ForEach(model.save.quests.weekly) { QuestRow(quest: $0) }
                } header: { Text("Weekly") } footer: { Text("New ones every Monday.") }

                if let boss = model.save.quests.boss {
                    Section {
                        QuestRow(quest: boss)
                    } header: {
                        Label("Boss of the week", systemImage: "bolt.shield.fill")
                    } footer: {
                        Text(model.isMinor
                             ? "Steady challenges only. Keep good form and stop if anything hurts."
                             : "Warm up well first. Stop if anything hurts.")
                    }
                }

                Section {
                    ForEach(model.save.chainQuests) { QuestRow(quest: $0) }
                    let finished = Quests.chains.filter { (model.save.quests.chainSteps[$0.id] ?? 0) >= $0.steps.count }
                    ForEach(finished, id: \.id) { chain in
                        Label("\(chain.name): all \(chain.steps.count) steps done", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.secondary)
                    }
                } header: { Text("Challenge chains") } footer: { Text("Each step unlocks the next, harder one.") }
            }
            .navigationTitle("Quests")
        }
    }
}

/// One quest: a tick when claimed, the title, a progress bar, and a Claim button when ready.
struct QuestRow: View {
    @Environment(AppModel.self) private var model
    let quest: Quest

    var body: some View {
        let progress = model.progress(quest)
        let ready = !quest.claimed && progress >= quest.target
        HStack(spacing: 12) {
            Image(systemName: quest.claimed ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(quest.claimed ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.track))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(quest.title)
                        .strikethrough(quest.claimed)
                        .foregroundStyle(quest.claimed ? .secondary : .primary)
                    if quest.fromCoach { Image(systemName: "sparkles").font(.caption).foregroundStyle(.tint) }
                }
                if !quest.claimed {
                    Bar(fraction: Double(progress) / Double(max(1, quest.target)))
                    Text("\(min(progress, quest.target)) / \(quest.target)").font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if ready {
                Button("Claim") { model.claim(quest) }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(.black)
                    .font(.footnote.weight(.semibold))
            } else {
                Text("+\(quest.xp) XP").font(.footnote.weight(.semibold)).foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 2)
    }
}
