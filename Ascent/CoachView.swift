import SwiftUI
import AscentCore

/// The Coach tab: chat with the AI, and ask it for a plan, quests or a weekly review.
/// Every Coach answer is checked by AscentCore before it can change anything.
struct CoachView: View {
    @Environment(AppModel.self) private var model
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            Group {
                if model.isMinor {
                    ContentUnavailableView(
                        "Coach is off",
                        systemImage: "person.badge.shield.checkmark",
                        description: Text("The AI Coach is for ages 18 and up. Your built-in plans and quests work fully without it."))
                } else if !model.save.settings.coachEnabled {
                    ContentUnavailableView(
                        "Coach is switched off",
                        systemImage: "bubble.left.and.exclamationmark.bubble.right",
                        description: Text("Turn it on in Settings. Built-in plans and quests keep working either way."))
                } else if !model.hasCoachKey {
                    ContentUnavailableView {
                        Label("Add your Gemini key", systemImage: "key.fill")
                    } description: {
                        Text("Get a free key at aistudio.google.com, then paste it in Settings. It's stored only in this iPhone's Keychain.")
                    } actions: {
                        NavigationLink("Open Settings") { SettingsView() }
                    }
                } else {
                    chat
                }
            }
            .navigationTitle("Coach")
        }
    }

    private var chat: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                List {
                    Section {
                        actionButtons
                    } footer: {
                        Text("The Coach only sees your workouts, stats and age. It isn't a doctor: for pain or injury, rest and see a doctor or physio.")
                    }
                    if let review = model.save.lastReview {
                        Section("Weekly review") { Text(review.text) }
                    }
                    if let error = model.coachError {
                        Section { Label(error, systemImage: "wifi.exclamationmark").foregroundStyle(.secondary) }
                    }
                    Section {
                        ForEach(model.save.chat) { message in
                            ChatBubble(message: message).id(message.id)
                        }
                        if model.coachBusy {
                            HStack { ProgressView(); Text("Coach is thinking…").foregroundStyle(.secondary) }
                        }
                    }
                }
                .onChange(of: model.save.chat.count) {
                    if let last = model.save.chat.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            HStack {
                TextField("Ask Coach anything", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.roundedBorder)
                Button {
                    let text = draft
                    draft = ""
                    Task { await model.sendChat(text) }
                } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title)
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || model.coachBusy)
            }
            .padding(10)
            .background(.bar)
        }
    }

    private var actionButtons: some View {
        Group {
            Button { Task { await model.coachPlan() } } label: {
                Label("Plan my next workout", systemImage: "list.bullet.clipboard")
            }
            Button { Task { await model.coachQuests() } } label: {
                Label("Make today's quests", systemImage: "scroll")
            }
            Button { Task { await model.coachReview() } } label: {
                Label("Review my week", systemImage: "chart.line.uptrend.xyaxis")
            }
        }
        .disabled(model.coachBusy)
    }
}

/// One chat line. Your messages on the right, the Coach's on the left.
private struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        let mine = message.role == .me
        HStack {
            if mine { Spacer(minLength: 40) }
            Text(message.text)
                .padding(10)
                .foregroundStyle(mine ? .black : .primary)
                .background(mine ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.track), in: RoundedRectangle(cornerRadius: 14))
            if !mine { Spacer(minLength: 40) }
        }
        .listRowSeparator(.hidden)
    }
}
