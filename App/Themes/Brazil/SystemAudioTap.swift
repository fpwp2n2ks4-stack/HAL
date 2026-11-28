//
//  SystemAudioTap.swift
//  HAL
//
//  Le capteur réel du VU-mètre : un Process Tap Core Audio (macOS 14.2+)
//  qui capte la sortie son de tout le système, sans permission et sans
//  couper le son. C'est l'équivalent logiciel d'un VU-mètre branché sur
//  la sortie : notifications, navigateur et musique font danser la même
//  aiguille.
//
//  La plomberie : un tap global (tous les processus), glissé dans un
//  périphérique agrégé privé dont il est la seule entrée — le périphérique
//  de sortie par défaut ne sert que d'horloge. L'IOProc de l'agrégat
//  reçoit les échantillons sur un thread temps réel et n'y fait qu'un
//  calcul : une moyenne glissante du RMS. Tout le reste (balistique,
//  dessin) vit côté horloge du VU, sur le thread principal.
//
//  macOS < 14.2 ou Core Audio récalcitrant : le démarrage échoue,
//  l'horloge retombe sur la simulation — le cadran reste vivant, seul
//  le Ministère saura qu'il invente.
//


import CoreAudio
import Foundation
import ScreenCaptureKit

// MARK: - État partagé avec le thread temps réel

/// RMS récent du son système : écrit par l'IOProc (thread temps réel),
/// lu par l'horloge du VU (thread principal). La section critique est
/// minuscule, un verrou suffit.
final class TapLevelState: @unchecked Sendable {

    private let lock = NSLock()
    private var rmsEMA: Double = 0
    /// Dernier échantillon reçu, en nanosecondes monotones : quand tout
    /// se tait, le tap peut cesser d'appeler — un RMS périmé ne doit pas
    /// faire trembler l'aiguille.
    private var lastSampleNanoseconds: UInt64 = 0
    /// Nombre de fenêtres reçues : un diagnostic simple — zéro signifie
    /// que l'IOProc ne rend jamais.
    private var windows = 0
    /// Structure des tout premiers tampons reçus : combien de buffers,
    /// combien d'octets, quels canaux, quelle crête. Elle distingue un
    /// vrai flux stéréo d'un micro muet sans qu'on ait à y croire.
    private var firstBuffers: String?

    /// Met à jour la moyenne glissante. Appelé ~toutes les 10 ms depuis
    /// le thread temps réel : pas d'allocation, pas d'Objective-C.
    func ingest(windowRMS: Double, maxAmplitude: Double,
                 buffers: Int, bytes: Int, channels: Int) {
        let now = DispatchTime.now().uptimeNanoseconds
        lock.lock()
        let ema = rmsEMA
        rmsEMA = windowRMS > ema
            ? 0.6 * windowRMS + 0.4 * ema   // montée vive
            : 0.3 * windowRMS + 0.7 * ema   // redescente paresseuse
        lastSampleNanoseconds = now
        windows += 1
        if firstBuffers == nil {
            firstBuffers = String(
                format: "%d buffers, %d octets, %d canaux, crête %.3f",
                buffers, bytes, channels, maxAmplitude)
        }
        lock.unlock()
    }

    /// RMS lissé, `nil` si le silence dure ou si rien n'a jamais été capté.
    var rms: Double? {
        lock.lock()
        defer { lock.unlock() }
        guard lastSampleNanoseconds != 0,
              DispatchTime.now().uptimeNanoseconds - lastSampleNanoseconds
                < 500_000_000 else { return nil }
        return rmsEMA
    }

    /// Fenêtres reçues depuis le montage : pour les journaux.
    var windowCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return windows
    }

    /// Structure des premiers tampons : le diagnostic qui dit ce que
    /// l'agrégat livre vraiment.
    var bufferInfo: String {
        lock.lock()
        defer { lock.unlock() }
        return firstBuffers ?? "aucune fenêtre reçue"
    }
}

// MARK: - Le tap

@MainActor
final class SystemAudioTap {

    static let shared = SystemAudioTap()

    private(set) var isRunning = false
    private var state: TapLevelState?

    /// Identifiants Core Audio de la chaîne montée. `nonisolated(unsafe)` :
    /// ils ne changent que sur le thread principal, pendant le montage
    /// et le démontage, jamais depuis le callback temps réel.
    private nonisolated(unsafe) var tapID: AudioObjectID = 0
    private nonisolated(unsafe) var aggregateID: AudioObjectID = 0
    private nonisolated(unsafe) var ioProcID: AudioDeviceIOProcID?

    /// Un échec de démarrage ne se relance pas toutes les secondes : la
    /// cause ne disparaît pas d'elle-même. L'horloge retombera sur la
    /// simulation, et le prochain panneau ouvert réessaiera.
    private var cooldownUntilNanoseconds: UInt64 = 0

    // MARK: Lecture

    /// Niveau courant 0...1 sur l'échelle du cadran : −54 dB de RMS
    /// donne le repos, 0 dB colle dans le rouge. La plage descend bas
    /// volontairement : la musique écoutée à volume modéré vit entre
    /// −40 et −20 dB, et une aiguille qui dort au repos alors que
    /// quelque chose joue serait un cadran mal étalonné.
    /// `nil` : rien de frais à mesurer — silence ou tap pas démarré.
    var level: Double? {
        guard isRunning, let rms = state?.rms else { return nil }
        guard rms > 0 else { return 0 }
        let decibels = 20 * log10(max(rms, 1e-6))
        return min(1, max(0, (decibels + 54) / 54))
    }

    /// Fenêtres reçues par l'IOProc depuis le montage : le compteur qui
    /// dit si le tap entend quoi que ce soit (diagnostic).
    var windowCount: Int {
        state?.windowCount ?? -1
    }

    /// Structure des premiers tampons reçus (diagnostic).
    var bufferInfo: String {
        state?.bufferInfo ?? "pas d'état"
    }

    // MARK: Cycle de vie

    /// Monte toute la chaîne. `false` : indisponible ou en échec, la
    /// simulation prendra le relais.
    func start() -> Bool {
        guard !isRunning else { return true }
        guard #available(macOS 14.2, *) else {
            Logger.debug("VU : Process Tap indisponible (macOS < 14.2), simulation",
                         category: .display)
            return false
        }
        guard DispatchTime.now().uptimeNanoseconds > cooldownUntilNanoseconds else {
            return false
        }
        // La permission qui déverrouille le son réel se demande une fois
        // par installation : l'invite ScreenCaptureKit apparaît au tout
        // premier usage du VU.
        Self.requestScreenCaptureAccessIfNeeded()
        guard mount() else {
            cooldownUntilNanoseconds =
                DispatchTime.now().uptimeNanoseconds + 30_000_000_000 // 30 s
            return false
        }
        isRunning = true
        return true
    }

    /// Démonte la chaîne dans l'ordre inverse du montage. L'IOProc est
    /// arrêté avant la libération de l'état qu'il écrit.
    func stop() {
        dismount()
        state = nil
        isRunning = false
    }

    /// Démontage effectif, partagé par `stop` et les échecs de `mount` :
    /// au milieu d'un montage raté, `isRunning` est encore faux et les
    /// identifiants déjà posés doivent pourtant être rendus.
    private func dismount() {
        if let ioProcID {
            AudioDeviceStop(aggregateID, ioProcID)
            AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
            self.ioProcID = nil
        }
        if aggregateID != 0 {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = 0
        }
        if tapID != 0 {
            if #available(macOS 14.2, *) {
                AudioHardwareDestroyProcessTap(tapID)
            }
            tapID = 0
        }
    }

    // MARK: Plomberie Core Audio

    /// Demande une fois par installation l'invite « Enregistrement de
    /// l'écran et de l'audio » : le Process Tap ne la déclenche jamais
    /// lui-même — sans ça, macOS se contente de livrer un flux muet,
    /// et le silence est la seule signature du refus.
    private static func requestScreenCaptureAccessIfNeeded() {
        let key = "vuScreenCaptureRequested"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        Logger.info("VU : demande de l'autorisation « Enregistrement de l'écran et de l'audio »",
                    category: .display)
        // Une requête ScreenCaptureKit suffit à faire apparaître
        /// l'invite système ; son résultat ne nous intéresse pas.
        Task {
            _ = try? await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: false)
        }
    }

    /// Construit tap + agrégat + IOProc. Tout ou rien : au moindre
    /// échec, ce qui a été construit est démonté et on rend `false`.
    @available(macOS 14.2, *)
    private func mount() -> Bool {
        // 1. Le tap global : tous les processus, mixage stéréo, non
        //    muet — le son continue de sortir normalement.
        let description = CATapDescription()
        description.isExclusive = true
        description.isMixdown = true
        description.muteBehavior = .unmuted
        description.isPrivate = true
        description.name = "HAL VU Meter"

        var tap: AudioObjectID = 0
        let tapStatus = AudioHardwareCreateProcessTap(description, &tap)
        guard tapStatus == noErr, tap != 0 else {
            Logger.warning("VU : création du tap refusée (status \(tapStatus))",
                           category: .display)
            return false
        }
        tapID = tap

        // 2. Le périphérique de sortie par défaut : horloge de l'agrégat,
        //    et l'UID du tap, nécessaire à l'attache.
        guard let deviceUID = Self.defaultOutputDeviceUID(),
              let tapUID = Self.stringProperty(of: tap, selector: kAudioTapPropertyUID)
        else {
            Logger.warning("VU : propriétés du tap ou du device illisibles",
                           category: .display)
            dismount()
            return false
        }

        // 3. L'agrégat privé, configuré pour la lecture (le device de
        //    sortie par défaut comme horloge) mais SANS tap : la recette
        //    d'Apple attache le tap après coup, par propriété.
        let composition: [String: Any] = [
            kAudioAggregateDeviceNameKey: "HAL VU Aggregate",
            kAudioAggregateDeviceUIDKey: "local.hal.vu.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceMainSubDeviceKey: deviceUID
        ]
        var aggregate: AudioObjectID = 0
        let aggregateStatus = AudioHardwareCreateAggregateDevice(composition as CFDictionary,
                                                                &aggregate)
        guard aggregateStatus == noErr, aggregate != 0 else {
            Logger.warning("VU : agrégat refusé (status \(aggregateStatus))",
                           category: .display)
            dismount()
            return false
        }
        aggregateID = aggregate

        // 4. L'attache du tap : la recette d'Apple — lire la liste des
        //    taps de l'agrégat, y ajouter l'UID du nôtre, la réécrire.
        //    C'est cette propriété, et non une clé de création, qui
        //    branche le flux du tap en entrée de l'agrégat.
        var tapListAddress = AudioObjectPropertyAddress(
            mSelector: kAudioAggregateDevicePropertyTapList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var listSize = UInt32(0)
        var attached = false
        if AudioObjectGetPropertyDataSize(aggregate, &tapListAddress, 0, nil,
                                         &listSize) == noErr {
            var existing: CFArray?
            let existingStatus = withUnsafeMutablePointer(to: &existing) {
                AudioObjectGetPropertyData(aggregate, &tapListAddress, 0, nil,
                                          &listSize, $0)
            }
            var updated = existingStatus == noErr ? (existing as? [String]) ?? [] : []
            if !updated.contains(tapUID) {
                updated.append(tapUID)
            }
            var array: CFArray? = updated as CFArray
            let setStatus = withUnsafeMutablePointer(to: &array) { pointer in
                AudioObjectSetPropertyData(aggregate, &tapListAddress, 0, nil,
                                           UInt32(MemoryLayout<CFArray?>.size), pointer)
            }
            guard setStatus == noErr else {
                Logger.warning("VU : attache du tap refusée (status \(setStatus))",
                               category: .display)
                dismount()
                return false
            }
            attached = true
        }
        guard attached else {
            Logger.warning("VU : liste des taps illisible",
                           category: .display)
            dismount()
            return false
        }

        // 5. L'IOProc : reçoit les échantillons du tap, rend le silence
        //    en sortie — ce panneau mesure, il ne parle pas.
        let levelState = TapLevelState()
        let context = Unmanaged.passRetained(levelState).toOpaque()
        var procID: AudioDeviceIOProcID?
        let procStatus = AudioDeviceCreateIOProcID(aggregate, Self.ioProc, context, &procID)
        guard procStatus == noErr, let procID else {
            Logger.warning("VU : IOProc refusé (status \(procStatus))",
                           category: .display)
            dismount()
            return false
        }
        ioProcID = procID

        let startStatus = AudioDeviceStart(aggregate, procID)
        guard startStatus == noErr else {
            Logger.warning("VU : démarrage du device refusé (status \(startStatus))",
                           category: .display)
            dismount()
            return false
        }
        state = levelState
        Logger.info("VU : Process Tap monté, capture du son système en cours — "
                    + Self.aggregateDiagnostics(aggregate),
                    category: .display)
        return true
    }

    /// L'état de l'agrégat au montage : combien de flux d'entrée il
    /// expose. C'est le diagnostic qui distingue un agrégat qui entend
    /// du son (le tap y apporte des flux) d'un agrégat qui écoute le
    /// vide (aucun flux : le tap n'y est pas attaché).
    private static func aggregateDiagnostics(_ aggregate: AudioObjectID) -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(aggregate, &address, 0, nil, &size) == noErr,
              size >= UInt32(MemoryLayout<AudioBufferList>.size)
        else { return "flux d'entrée illisibles" }

        let buffer = UnsafeMutableRawPointer.allocate(
            byteCount: Int(size),
            alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { buffer.deallocate() }
        guard AudioObjectGetPropertyData(aggregate, &address, 0, nil,
                                         &size, buffer) == noErr
        else { return "flux d'entrée illisibles" }

        let list = buffer.assumingMemoryBound(to: AudioBufferList.self)
        let streams = list.pointee.mNumberBuffers
        var channels = 0
        if streams > 0 {
            channels = Int(list.pointee.mBuffers.mNumberChannels)
        }
        return "\(streams) flux d'entrée, \(channels) canaux au premier"
    }

    /// Le callback temps réel : RMS de la fenêtre, lissé dans l'état.
    /// Aucune capture — le contexte passe par `clientData`.
    private static let ioProc: AudioDeviceIOProc = { _, _, inputData, _, _, _, clientData in
        guard let clientData,
              let state = Unmanaged<TapLevelState>
                .fromOpaque(clientData).takeUnretainedValue() as TapLevelState? else {
            return noErr
        }

        var sum = 0.0
        var count = 0
        var maxAmplitude = 0.0
        var bufferCount = 0
        var byteCount = 0
        var channels = 0
        let buffers = UnsafeRawPointer(inputData)
            .advanced(by: MemoryLayout<AudioBufferList>
                .offset(of: \AudioBufferList.mBuffers)!)
            .assumingMemoryBound(to: AudioBuffer.self)
        for index in 0..<Int(inputData.pointee.mNumberBuffers) {
            let buffer = buffers[index]
            bufferCount += 1
            byteCount += Int(buffer.mDataByteSize)
            channels = max(channels, Int(buffer.mNumberChannels))
            guard let data = buffer.mData else { continue }
            let frames = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
            let samples = data.bindMemory(to: Float.self, capacity: frames)
            for frame in 0..<frames {
                let value = Double(samples[frame])
                sum += value * value
                let magnitude = abs(value)
                if magnitude > maxAmplitude { maxAmplitude = magnitude }
            }
            count += frames
        }
        state.ingest(windowRMS: count > 0 ? sqrt(sum / Double(count)) : 0,
                     maxAmplitude: maxAmplitude,
                     buffers: bufferCount, bytes: byteCount, channels: channels)
        return noErr
    }

    /// Le périphérique de sortie par défaut du système, par son UID.
    private static func defaultOutputDeviceUID() -> String? {
        var device = AudioObjectID(0)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),
                                         &address, 0, nil, &size, &device) == noErr,
              device != 0 else { return nil }
        return stringProperty(of: device, selector: kAudioDevicePropertyDeviceUID)
    }

    /// Une propriété `CFString` d'un objet audio. La valeur sort dans une
    /// `CFTypeRef` non-possédée par le Swift idiomatique : on alloue le
    /// stockage à la main — pointer sur une optionnelle de référence par
    /// `&` est le genre de raccourci que le compilateur refuse avec
    /// raison, et la désinitialisation équilibre la référence +1 rendue
    /// par Core Audio.
    private static func stringProperty(of object: AudioObjectID,
                                       selector: AudioObjectPropertySelector) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        let storage = UnsafeMutablePointer<CFTypeRef?>.allocate(capacity: 1)
        storage.initialize(to: nil)
        defer {
            storage.deinitialize(count: 1)
            storage.deallocate()
        }
        var size = UInt32(MemoryLayout<CFTypeRef?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil,
                                         &size, storage) == noErr,
              let value = storage.pointee else { return nil }
        return value as? String
    }
}
