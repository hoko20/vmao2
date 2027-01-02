import AudioToolbox
import AVFoundation
import UIKit

/// iOS port of CatSoundEngine.kt.
/// - Bundled WAV key sounds play through System Sound Services (single voice, ringer-switch aware).
/// - Optional standard system click through `UIDevice.playInputClick()` (needs a visible input view
///   conforming to UIInputViewAudioFeedback, and Settings > Sounds > Keyboard Clicks enabled).
/// - Haptics use two pre-warmed UIImpactFeedbackGenerator instances; only the container fires them,
///   so a key press never produces a double vibration.
final class CatSoundEngine {
    private var soundIDs: [KeyFeedbackType: SystemSoundID] = [:]
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)

    var soundEnabled: Bool { CatSkinStore.shared.isSoundEnabled }
    var hapticEnabled: Bool { CatSkinStore.shared.isHapticEnabled }
    var muteOnBluetooth: Bool { CatSkinStore.shared.isMuteOnBluetooth }

    init(bundle: Bundle = .main) {
        let names: [KeyFeedbackType: String] = [
            .letter: "key_tap",
            .delete: "key_delete",
            .space: "key_action",
            .action: "key_action"
        ]
        for (type, name) in names {
            guard let url = bundle.url(forResource: name, withExtension: "wav") else { continue }
            var id: SystemSoundID = 0
            let status = AudioServicesCreateSystemSoundID(url as CFURL, &id)
            if status == kAudioServicesNoError { soundIDs[type] = id }
        }
        lightHaptic.prepare()
        mediumHaptic.prepare()
    }

    private var bluetoothConnected: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { output in
            switch output.portType {
            case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE: return true
            default: return false
            }
        }
    }

    func playKeySound(_ type: KeyFeedbackType) {
        guard soundEnabled else { return }
        if muteOnBluetooth && bluetoothConnected { return }
        if CatSkinStore.shared.isSystemClickEnabled {
            // Plays only when the visible input view is enabled for clicks and the user turned on
            // Settings > Sounds > Keyboard Clicks. No Full Access required.
            UIDevice.current.playInputClick()
            return
        }
        guard let id = soundIDs[type] ?? soundIDs[.letter] else { return }
        AudioServicesPlaySystemSound(id)
    }

    func playHaptic(_ type: KeyFeedbackType = .letter) {
        guard hapticEnabled else { return }
        let intensity = CGFloat(CatSkinStore.shared.hapticIntensity)
        switch type {
        case .letter, .other:
            lightHaptic.impactOccurred(intensity: intensity)
        case .delete, .space, .action:
            mediumHaptic.impactOccurred(intensity: min(1.0, intensity * 1.15))
        }
    }

    deinit {
        for id in soundIDs.values { AudioServicesDisposeSystemSoundID(id) }
    }
}
