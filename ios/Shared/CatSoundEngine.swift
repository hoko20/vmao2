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
    /// Per-row tap sounds (Tactly-style: row1/2/3 distinct timbre),
    /// keyed by row index for the active CatSkinStore sound pack.
    private var rowSoundIDs: [Int: SystemSoundID] = [:]
    /// Combo-threshold cat purr (procedurally generated WAV).
    private var purrSound: SystemSoundID = 0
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
        setupAVPlayback(bundle: bundle)
        reloadRowSounds(bundle: bundle)
        if let url = bundle.url(forResource: "cat_purr", withExtension: "wav") {
            var id: SystemSoundID = 0
            if AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError {
                purrSound = id
            }
        }
        lightHaptic.prepare()
        mediumHaptic.prepare()
    }

    // AVAudioPlayer path: `.playback` ignores the silent switch and
    // works where AudioServices silently stopped playing inside
    // extensions (observed on iOS 26). Category setup is best-effort:
    // without Full Access it may throw, then we fall back to
    // AudioServices.
    private var avPlayers: [String: AVAudioPlayer] = [:]
    private var avPlaybackReady = false

    private func setupAVPlayback(bundle: Bundle) {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, options: [.mixWithOthers])
            avPlaybackReady = true
        } catch {
            avPlaybackReady = false
            return
        }
        for name in ["key_tap", "key_delete", "key_action", "cat_purr"] {
            loadAVPlayer(name, bundle: bundle)
        }
        reloadRowPlayers(bundle: bundle)
    }

    private func loadAVPlayer(_ name: String, bundle: Bundle) {
        guard let url = bundle.url(forResource: name, withExtension: "wav"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.prepareToPlay()
        player.volume = 0.8
        avPlayers[name] = player
    }

    private func reloadRowPlayers(bundle: Bundle) {
        let prefix = CatSkinStore.shared.catSoundPack == "bright"
            ? "key_tap_b_r" : "key_tap_r"
        for row in 1...3 {
            loadAVPlayer(prefix + String(row), bundle: bundle)
        }
    }

    private func playAV(_ name: String) {
        guard let player = avPlayers[name] else { return }
        player.currentTime = 0
        player.play()
    }

    private func avName(for type: KeyFeedbackType) -> String {
        switch type {
        case .delete: return "key_delete"
        case .space, .action: return "key_action"
        default: return "key_tap"
        }
    }

    /// (Re)load the row-variant tap sounds for the active pack
    /// ("standard" / "bright"). Called from init and on pack change.
    func reloadRowSounds(bundle: Bundle = .main) {
        rowSoundIDs.removeAll()
        let prefix = CatSkinStore.shared.catSoundPack == "bright"
            ? "key_tap_b_r" : "key_tap_r"
        for row in 1...3 {
            guard let url = bundle.url(forResource: prefix + String(row),
                                       withExtension: "wav") else { continue }
            var id: SystemSoundID = 0
            if AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError {
                rowSoundIDs[row] = id
            }
        }
        reloadRowPlayers(bundle: bundle)
    }

    /// Cat purr on combo thresholds (independent of the tap-sound
    /// pack; still gated by the master sound switch).
    func playPurr() {
        guard soundEnabled else { return }
        if avPlaybackReady {
            playAV("cat_purr")
            return
        }
        guard purrSound != 0 else { return }
        AudioServicesPlaySystemSound(purrSound)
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
        if avPlaybackReady {
            playAV(avName(for: type))
            return
        }
        guard let id = soundIDs[type] ?? soundIDs[.letter] else { return }
        AudioServicesPlaySystemSound(id)
    }

    /// Row-aware tap: letter keys get their row timbre (falls back
    /// to the plain tap when a row variant is missing).
    func playTapSound(row: Int) {
        guard soundEnabled else { return }
        if CatSkinStore.shared.isSystemClickEnabled {
            UIDevice.current.playInputClick()
            return
        }
        if muteOnBluetooth && bluetoothConnected { return }
        if avPlaybackReady {
            let prefix = CatSkinStore.shared.catSoundPack == "bright"
                ? "key_tap_b_r" : "key_tap_r"
            playAV(prefix + String(max(1, min(3, row))))
            return
        }
        let id = rowSoundIDs[row] ?? soundIDs[.letter]
        guard let id, id != 0 else { return }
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
