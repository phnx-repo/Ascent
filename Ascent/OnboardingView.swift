import SwiftUI
import AscentCore

/// First-launch screen: asks for the hero's name and the player's birthday.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var name = ""
    // Starts the date wheel about 20 years back, so there's less scrolling.
    @State private var birthDate = Calendar.current.date(byAdding: .year, value: -20, to: .now) ?? .now

    private var nameIsValid: Bool { HeroProfile.cleanName(name) != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Hero name", text: $name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                } header: {
                    Text("Your hero")
                } footer: {
                    Text("Up to \(GameConfig.maxNameLength) letters.")
                }

                Section {
                    DatePicker("Birthday", selection: $birthDate, in: ...Date.now, displayedComponents: .date)
                } footer: {
                    Text("Keeps your workouts right for your age. It stays on this phone.")
                }

                Section {
                    Button("Begin") {
                        model.createHero(name: name, birthDate: birthDate)
                    }
                    .frame(maxWidth: .infinity)
                    .fontWeight(.semibold)
                    .disabled(!nameIsValid)
                }
            }
            .navigationTitle("Ascent")
        }
    }
}
