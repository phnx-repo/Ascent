# Ascent

A personal workout RPG for iPhone (SwiftUI, iOS 17+). Built for one person and sideloaded. It's not on the App Store.

- `Ascent/`: the app's screens.
- `AscentCore/`: game logic and saving, with tests (`swift test`).
- `project.yml`: the XcodeGen recipe for the Xcode project.
- `.github/workflows/build.yml`: runs the tests and builds an unsigned `Ascent.ipa`.

No API keys are stored in this repo. The app keeps them in the iPhone Keychain.
