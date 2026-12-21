import SwiftUI
import AscentCore

/// First launch: choose your hero's name and enter your birthday (for age-safe plans).
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var name = ""
    @State private var birthDate = Calendar.current.date(byAdding: .year, value: -20, to: .now) ?? .now

    private var cleanName: String? { HeroProfile.cleanName(name) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Hero name", text: $name)
                        .textInputAutocapitalization(.words)
                } header: {
                    Text("Your hero")
                } footer: {
                    Text("Up to \(GameConfig.maxNameLength) letters. You can change it later in Settings.")
                }
                Section {
                    DatePicker("Birthday", selection: $birthDate, in: ...Date.now, displayedComponents: .date)
                } footer: {
                    Text("Your age keeps workouts safe for you. Under 18, plans are lighter and the AI Coach stays off. Only your age (never your birthday) is shared with the Coach.")
                }
                Section {
                    Button("Begin") {
                        guard let cleanName else { return }
                        model.createHero(name: cleanName, birthDate: birthDate)
                        Reminders.requestPermission()
                    }
                    .disabled(cleanName == nil)
                    .frame(maxWidth: .infinity)
                    .fontWeight(.semibold)
                }
            }
            .navigationTitle("Ascent")
        }
    }
}
