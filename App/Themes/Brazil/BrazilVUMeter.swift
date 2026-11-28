//
//  BrazilVUMeter.swift
//  HAL
//
//  L'aiguille analogique du Ministère : un VU-mètre à aiguille unique,
//  comme un appareil mono vintage.
//
//  Le niveau vient en priorité du son réel : `SystemAudioTap` capte la
//  sortie du système (macOS 14.2+, sans permission). Quand le capteur
//  manque à l'appel — macOS plus ancien ou Core Audio récalcitrant —
//  une simulation prend le relais : une somme de sinus bat à un tempo
//  crédible, et la balistique de l'aiguille fait le reste. À l'œil,
//  seul un auditeur du Ministère y verrait une différence.
//
//  L'horloge ne redessine que le rectangle de la bande son, et seulement
//  quand il y a quelque chose à animer : panneau fermé, onglet changé
//  ou silence prolongé, elle ralentit puis se range d'elle-même.
//

import AppKit

// MARK: - Simulation

/// Niveau simulé, pour les machines sans capteur réel. Déterministe :
/// le même instant donne toujours la même valeur, si bien qu'un redraw
/// ne fait jamais « sauter » l'aiguille.
enum VUSignal {

    /// Niveau 0...1 à l'instant `t` (en secondes), `seed` distinguant les
    /// deux canaux. Un temps fort périodique (le « beat »), une dérive lente
    /// (les couplets) et un léger tremblement (le vinyle).
    static func level(at t: Double, seed: Double) -> Double {
        let beat = pow(max(0, sin(2 * .pi * 1.9 * t + seed)), 3) * 0.5
        let drift = 0.26
            + 0.18 * sin(2 * .pi * 0.11 * t + seed * 2.7)
            + 0.12 * sin(2 * .pi * 0.37 * t + seed * 0.9)
        let flutter = 0.08 * sin(2 * .pi * 6.3 * t + seed * 5.1)
        return min(1, max(0, drift + beat + flutter))
    }
}

/// Balistique d'une aiguille : attaque vive, retour paresseux. C'est
/// l'inertie qui vend l'illusion — une aiguille qui saute au niveau sans
/// transition ne paraît pas analogique.
struct VUNeedle {

    /// Position courante, 0 (repos) à 1 (zone rouge).
    private(set) var position: Double = 0

    private let attack: Double
    private let release: Double

    /// - Parameters:
    ///   - attack: constante de temps de montée, en secondes.
    ///   - release: constante de temps de redescente, en secondes.
    init(attack: Double = 0.07, release: Double = 0.45) {
        self.attack = attack
        self.release = release
    }

    /// Pousse l'aiguille vers sa cible pendant `dt` secondes.
    mutating func advance(toward target: Double, dt: Double) {
        let tau = target > position ? attack : release
        let step = 1 - exp(-dt / tau)
        position += (target - position) * step
        if position < 0.001 { position = 0 }
    }

    var isAtRest: Bool { position < 0.005 }
}

// MARK: - Horloge d'animation

/// Fait vivre l'aiguille et redessine la bande son. À pleine cadence
/// (~15 Hz) quand le son bat ; au repos mesuré, elle ralentit à 4 Hz —
/// juste assez pour repérer le retour du bruit sans réveiller le CPU.
/// Un seul exemplaire pour tout le thème : le panneau est unique.
@MainActor
final class BrazilVUClock {

    static let shared = BrazilVUClock()

    private var task: Task<Void, Never>?
    private weak var view: PanelView?

    /// Le cadran, seule chose que l'horloge fait vivre : ses ~15 Hz ne
    /// redessinent que ces quelques dizaines de points.
    private weak var gauge: BrazilVUGaugeView?

    private var hasTrack = false
    private var playing = false
    private var lastTick: Date = .distantPast

    /// Le capteur réel est-il branché ? `false` : simulation.
    private var measuring = false

    /// Le capteur est-il monté mais sourd ? C'est la signature de la
    /// censure de confidentialité : sans l'autorisation « Enregistrement
    /// de l'écran et de l'audio », macOS livre un flux muet, sans erreur
    /// ni invite. L'aiguille retombe alors sur la simulation, et la bande
    /// son affiche la signalétique.
    private(set) var muted = false

    /// La première mesure non nulle n'est journalisée qu'une fois.
    private var loggedFirstMeasurement = false

    /// Compteur de pas d'horloge, pour espacer les rebranchements.
    private var diagnosticTicks = 0

    /// Depuis quand le capteur n'entend rien alors que ça devrait
    /// jouer — l'indice d'une censure de confidentialité.
    private var silenceSince: Date?

    /// Position d'aiguille au dernier dessin du cadran, et l'instant :
    /// redessiner une aiguille immobile est du gaspillage.
    private var drawnPosition = -1.0
    private var lastGaugeDraw = Date.distantPast

    private var needle = VUNeedle()

    /// Amplitude actuelle de l'aiguille, 0...1 : le renderer lit,
    /// l'horloge écrit.
    var level: Double { needle.position }

    /// Y a-t-il une raison de rester en vie ?
    /// - pas de piste : on ne fait que retomber au repos ;
    /// - une piste à l'affiche : l'horloge vit, point. Le capteur réel
    ///   ne peut démarrer qu'ici, et il doit pouvoir guetter tout son
    ///   du système — musique en pause, vidéo dans un navigateur, le
    ///   Ministère écoute tout. (Sinon l'horloge attendrait le capteur,
    ///   qui attendrait l'horloge : aiguille figée.)
    /// Au repos mesuré, elle ralentit à 4 Hz : guetter ne coûte presque rien.
    private var isAnimating: Bool {
        guard hasTrack else { return !needle.isAtRest }
        return true
    }

    /// Appelé à chaque dessin de la bande son : rafraîchit l'état connu
    /// de la lecture et relance l'animation s'il y a quelque chose à
    /// animer.
    func attach(view: PanelView, gauge: BrazilVUGaugeView?,
                 hasTrack: Bool, playing: Bool) {
        self.view = view
        self.gauge = gauge
        self.hasTrack = hasTrack
        self.playing = playing
        gauge?.isHidden = !hasTrack
        if isAnimating { start() }
    }

    private func start() {
        guard task == nil else { return }
        // Le capteur réel d'abord : présent en général, la simulation
        // n'existe que pour les machines qu'il délaisse.
        measuring = SystemAudioTap.shared.start()
        if hasTrack {
            Logger.info("VU : horloge démarre (\(measuring ? "son réel" : "simulation"), "
                         + "piste \(playing ? "en lecture" : "en pause"))",
                         category: .display)
        }
        lastTick = Date()
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let sounding = self.tick()
                if !self.isAnimating {
                    self.shutdown()
                    return
                }
                // Silence au repos : 4 Hz suffisent pour guetter le
                // retour du son ; pleine cadence dès qu'on entend.
                let idle = !sounding && self.needle.isAtRest
                try? await Task.sleep(
                    nanoseconds: idle ? 250_000_000 : 66_666_667)
            }
        }
    }

    /// Un pas d'animation. Renvoie `true` si du son se fait entendre.
    private func tick() -> Bool {
        // Panneau fermé ou onglet détourné : aucun redraw à cette cadence
        // n'est justifié, l'aiguille attendra son retour. Un popover
        // fermé garde sa fenêtre — invisible ≠ inexistante — c'est la
        // visibilité qui compte, pas la présence.
        guard let view, let window = view.window, window.isVisible,
              view.tab == .dashboard else {
            Logger.info("VU : horloge interrompue (panneau fermé ou onglet détourné)",
                        category: .display)
            shutdown()
            return false
        }

        let now = Date()
        let dt = min(0.1, now.timeIntervalSince(lastTick))
        lastTick = now

        // Le capteur entend-il ? La censure de confidentialité se
        // détecte en creux : la musique joue, mais le flux mesuré est
        // rigoureusement nul. On le constate dix secondes, puis on
        // déclare le capteur sourd — l'aiguille retombe sur la
        // simulation et la bande son porte la signalétique.
        let heard = measuring ? (SystemAudioTap.shared.level ?? 0) : 0
        if measuring {
            if heard > 0.01 {
                if muted {
                    muted = false
                    Logger.info("VU : le son réel coule à nouveau", category: .display)
                }
                silenceSince = nil
            } else if playing {
                if silenceSince == nil { silenceSince = now }
                if now.timeIntervalSince(silenceSince!) > 10, !muted {
                    muted = true
                    Logger.warning("VU : le capteur n'entend rien alors que la musique joue — "
                                   + "censure de confidentialité probable : autorisez "
                                   + "« Enregistrement de l'écran et de l'audio » pour HAL "
                                   + "(Réglages Système > Confidentialité et sécurité)",
                                   category: .display)
                }
            } else {
                silenceSince = nil   // rien ne joue : le silence est légitime
            }
        }

        // La cible : le niveau mesuré quand le capteur est branché et
        // entendant ; en capteur sourd comme sans capteur, la simulation
        // reprend du service. Les deux canaux simulés sont moyennés —
        // leurs phases décalées ne s'annulent que rarement, la moyenne
        // respire comme une vraie stéréo.
        let target: Double
        if measuring, !muted, heard > 0 {
            target = heard
            if !loggedFirstMeasurement {
                loggedFirstMeasurement = true
                Logger.info(String(
                    format: "VU : première mesure réelle, niveau %.2f", heard),
                    category: .display)
            }
        } else if playing {
            let t = now.timeIntervalSinceReferenceDate
            target = (VUSignal.level(at: t, seed: 0)
                      + VUSignal.level(at: t, seed: 1.7)) / 2
        } else {
            target = 0
        }
        needle.advance(toward: target, dt: dt)

        // Permission accordée entre-temps ? On rebranche le capteur
        // sans attendre la réouverture du panneau.
        diagnosticTicks += 1
        if diagnosticTicks % 60 == 1, !measuring {
            measuring = SystemAudioTap.shared.start()
        }

        // On ne redessine que si l'aiguille a visiblement bougé : au
        // repos ou en pause, elle s'arrête net au lieu de battre vingt
        // fois par seconde sur place. Une garde temps au cas où la
        // position resterait poignée à un cheveu de la cible.
        let moved = abs(needle.position - drawnPosition) > 0.0025
        if moved || now.timeIntervalSince(lastGaugeDraw) > 0.5 {
            drawnPosition = needle.position
            lastGaugeDraw = now
            gauge?.needsDisplay = true
        }
        return target > 0.01
    }
    /// Fin de vie : l'horloge s'arrête, le capteur réel est démonté, le
    /// cadran se cache — rien de tout ça ne vit sans un panneau ouvert
    /// qui regarde.
    private func shutdown() {
        task?.cancel()
        task = nil
        measuring = false
        gauge?.isHidden = true
        SystemAudioTap.shared.stop()
    }
}
