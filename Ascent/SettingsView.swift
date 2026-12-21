import SwiftUI
import UniformTypeIdentifiers
import AscentCore

/// Settings: your hero, training, sounds, reminders, the Coach, and backups.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var keyDraft = ""
    @State private var keySaved = false
    @State private var importing = false
    @State private var pendingRestore: SaveData?
    @State private var importError: String?

    var body: some View {
        Form {
            heroSection
            trainingSection
            feedbackSection
            remindersSection
            coachSection
            backupSection
            #if DEBUG_MENU
            debugSection
            #endif
            Section {
                LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")
                LabeledContent("Build", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?")
            }
        }
        .navigationTitle("Settings")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            switch model.readBackup(at: url) {
            case .success(let backup): pendingRestore = backup
            case .failure(let problem): importError = problem.message
            }
        }
        .alert("Replace everything with this backup?", isPresented: Binding(
            get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } })) {
            Button("Replace", role: .destructive) {
                if let backup = pendingRestore { model.restore(backup) }
                pendingRestore = nil
            }
            Button("Cancel", role: .cancel) { pendingRestore = nil }
        } message: {
            Text("Hero \(pendingRestore?.hero?.name ?? ""), level \(pendingRestore?.hero?.level ?? 1), \(pendingRestore?.workouts.count ?? 0) workouts. Your current save is copied first, just in case.")
        }
        .alert("Can't import", isPresented: Binding(
            get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK") { importError = nil }
        } message: {
            Text(importError ?? "")
        }
    }

    // MARK: Sections

    private var heroSection: some View {
        Section("Hero") {
            if let hero = model.save.hero {
                TextField("Name", text: Binding(
                    get: { hero.name },
                    set: { new in
                        if let clean = HeroProfile.cleanName(new) { model.update { $0.hero?.name = clean } }
                    }))
                DatePicker("Birthday", selection: Binding(
                    get: { hero.birthDate },
                    set: { new in model.update { $0.hero?.birthDate = new } }),
                    in: ...Date.now, displayedComponents: .date)
                LabeledContent("Age", value: "\(hero.age(on: .now, calendar: model.calendar))")
            }
        }
    }

    private var trainingSection: some View {
        Section {
            Stepper("Weekly target: \(model.save.settings.weeklyTarget) days",
                    value: setting(\.weeklyTarget), in: 1...7)
            Stepper("Rest timer: \(model.save.settings.restSeconds) s",
                    value: setting(\.restSeconds), in: 15...300, step: 15)
            Picker("Units", selection: setting(\.units)) {
                Text("kg / cm").tag(Units.metric)
                Text("lb / in").tag(Units.imperial)
            }
        } header: { Text("Training") } footer: {
            if model.isMinor { Text("Under 18: plans stay lighter and go up in smaller steps.") }
        }
    }

    private var feedbackSection: some View {
        Section("Sounds & haptics") {
            Toggle("Sounds", isOn: setting(\.sounds))
            Toggle("Haptics", isOn: setting(\.haptics))
        }
    }

    private var remindersSection: some View {
        Section {
            Toggle("Daily reminder", isOn: setting(\.dailyReminder))
            if model.save.settings.dailyReminder {
                DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
            }
            Toggle("Nudge when behind my weekly target", isOn: setting(\.behindReminder))
        } header: { Text("Reminders") } footer: {
            Text("If no reminders arrive, allow notifications for Ascent in the iPhone Settings app.")
        }
        .onChange(of: model.save.settings.dailyReminder) { if model.save.settings.dailyReminder { Reminders.requestPermission() } }
        .onChange(of: model.save.settings.behindReminder) { if model.save.settings.behindReminder { Reminders.requestPermission() } }
    }

    private var coachSection: some View {
        Section {
            if model.isMinor {
                Text("The AI Coach is for ages 18 and up, so it's off. Everything else works without it.")
                    .foregroundStyle(.secondary)
            } else {
                Toggle("Use the AI Coach", isOn: setting(\.coachEnabled))
                if model.hasCoachKey {
                    LabeledContent("Gemini key", value: keySaved ? "Saved ✓" : "Saved")
                    Button("Remove key", role: .destructive) {
                        Keychain.deleteKey()
                        keySaved = false
                        model.update { _ in } // redraw screens that check the key
                    }
                } else {
                    SecureField("Paste your Gemini API key", text: $keyDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save key") {
                        let key = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if Keychain.saveKey(key) {
                            keyDraft = ""
                            keySaved = true
                            model.update { _ in }
                        }
                    }
                    .disabled(keyDraft.trimmingCharacters(in: .whitespaces).count < 20)
                }
                TextField("Model", text: setting(\.coachModel))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.footnote.monospaced())
            }
        } header: { Text("Coach (AI)") } footer: {
            if !model.isMinor {
                Text("Get a free key at aistudio.google.com. It's stored only in this iPhone's Keychain, never in the app's code or backups. The Coach sees only your workouts, stats and age.")
            }
        }
    }

    private var backupSection: some View {
        Section {
            if let url = model.makeBackupFile() {
                ShareLink(item: url) { Label("Export backup", systemImage: "square.and.arrow.up") }
            }
            Button { importing = true } label: { Label("Import backup", systemImage: "square.and.arrow.down") }
        } header: { Text("Backup") } footer: {
            Text("Export now and then, and save the file in Files or send it to yourself. If anything goes wrong, import it to get everything back.")
        }
    }

    #if DEBUG_MENU
    private var debugSection: some View {
        Section("Debug (test builds only)") {
            Button("Add 500 XP") { model.debugAddXP(500) }
            Button("Erase everything", role: .destructive) { model.debugReset() }
        }
    }
    #endif

    // MARK: Helpers

    /// A two-way link between a control and one setting. Changing it saves straight away.
    private func setting<V>(_ path: WritableKeyPath<AppSettings, V>) -> Binding<V> {
        Binding(get: { model.save.settings[keyPath: path] },
                set: { new in model.update { $0.settings[keyPath: path] = new } })
    }

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                model.calendar.date(bySettingHour: model.save.settings.reminderHour,
                                    minute: model.save.settings.reminderMinute, second: 0, of: .now) ?? .now
            },
            set: { new in
                let parts = model.calendar.dateComponents([.hour, .minute], from: new)
                model.update {
                    $0.settings.reminderHour = parts.hour ?? 18
                    $0.settings.reminderMinute = parts.minute ?? 0
                }
            })
    }
}
