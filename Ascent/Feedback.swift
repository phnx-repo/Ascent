import UIKit
import AudioToolbox

/// Short sounds and buzzes. Uses iPhone's built-in system sounds, so no sound files.
/// Follows the Sounds and Haptics switches in Settings.
enum Feedback {
    enum Event { case set, restDone, questClaimed, levelUp }

    @MainActor
    static func play(_ event: Event, sounds: Bool, haptics: Bool) {
        if haptics {
            switch event {
            case .set: UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case .restDone: UINotificationFeedbackGenerator().notificationOccurred(.warning)
            case .questClaimed, .levelUp: UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
        if sounds {
            // System sound ids: 1104 = keyboard tick, 1005 = alarm-style chime,
            // 1057 = soft pop, 1025 = fanfare-like "new mail".
            let id: SystemSoundID
            switch event {
            case .set: id = 1104
            case .restDone: id = 1005
            case .questClaimed: id = 1057
            case .levelUp: id = 1025
            }
            AudioServicesPlaySystemSound(id)
        }
    }
}
