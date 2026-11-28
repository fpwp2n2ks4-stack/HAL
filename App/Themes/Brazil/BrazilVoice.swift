//
//  BrazilVoice.swift
//  HAL
//
//  La voix du Ministère : monocorde, procédurière, l'ennui administratif
//  poussé dans le registre grave. Elle ne menace jamais — elle constate,
//  et c'est bien pire.
//
//  Ordre de préférence, dans la langue de l'application :
//    1. une voix masculine posée ;
//    2. une voix britannique, impérieuse ;
//    3. la voix système en dernier recours.
//

import AVFoundation

@MainActor
final class BrazilVoice: ThemeVoice {

    static let shared = BrazilVoice()

    private let synthesizer = AVSpeechSynthesizer()

    private static let preferredNames = [
        "Oliver", "Daniel", "Alex", "Fred"
    ]

    /// Voix retenue à chaque phrase, selon la langue active.
    private var voice: AVSpeechSynthesisVoice? {
        let candidates = VoiceCatalog.voices

        let named = Self.preferredNames.lazy
            .compactMap { name in candidates.first { $0.name == name } }
            .first

        let male = candidates.first { $0.gender == .male && $0.quality == .enhanced }
            ?? candidates.first { $0.gender == .male }
        let british = AVSpeechSynthesisVoice(language: VoiceCatalog.localized("en-GB"))
        let american = AVSpeechSynthesisVoice(language: VoiceCatalog.localized("en-US"))

        return named
            ?? male
            ?? british
            ?? american
            ?? candidates.first
            ?? VoiceCatalog.fallback
    }

    var voiceName: String {
        guard let voice else { return "aucune" }
        return "\(voice.name) (\(voice.language))"
    }

    /// Récite la phrase du ton dont on lit un formulaire à voix haute :
    /// lent, plat, définitif.
    func say(_ text: String) {
        guard let voice else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = 0.42
        utterance.pitchMultiplier = 0.82
        synthesizer.speak(utterance)
    }

    func hush() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }
}
