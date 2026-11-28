//
//  CyberpunkVoice.swift
//  HAL
//
//  La voix du netrunner : un peu plus vive et plus aiguë que celle de la
//  Matrice, comme une console qui répond vite. Elle parle la langue de
//  l'application et n'empile pas les avertissements.
//

import AVFoundation

@MainActor
final class CyberpunkVoice: ThemeVoice {

    static let shared = CyberpunkVoice()

    private let synthesizer = AVSpeechSynthesizer()

    private static let preferredNames = [
        "Samantha", "Karen", "Victoria", "Susan", "Tessa", "Allison",
        "Daniel", "Alex", "Oliver", "Thomas", "Lucie", "Jorge", "Diego"
    ]

    /// Voix retenue à chaque phrase, selon la langue active.
    private var voice: AVSpeechSynthesisVoice? {
        let candidates = VoiceCatalog.voices

        let named = Self.preferredNames.lazy
            .compactMap { name in candidates.first { $0.name == name } }
            .first

        let female = candidates.first { $0.gender == .female && $0.quality == .enhanced }
            ?? candidates.first { $0.gender == .female }
        let male = candidates.first { $0.gender == .male && $0.quality == .enhanced }
            ?? candidates.first { $0.gender == .male }

        return named
            ?? female
            ?? male
            ?? candidates.first
            ?? VoiceCatalog.fallback
    }

    var voiceName: String {
        guard let voice else { return "aucune" }
        return "\(voice.name) (\(voice.language))"
    }

    func say(_ text: String) {
        guard let voice else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        // Vif et un peu haut perché : la console répond avant la fin de la phrase.
        utterance.rate = 0.48
        utterance.pitchMultiplier = 1.08
        synthesizer.speak(utterance)
    }

    func hush() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }
}
