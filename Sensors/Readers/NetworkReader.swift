//
//  NetworkReader.swift
//  HAL
//
//  Lecteur de l'utilisation du réseau.
//  Utilise une file dédiée pour la synchronisation thread-safe.
//

import Foundation
import CoreWLAN

/// Lecteur de l'utilisation du réseau
/// Utilise un acteur pour la synchronisation thread-safe
public struct Counters: Sendable {
    var rxBytes: UInt32 = 0
    var txBytes: UInt32 = 0
}

private final actor NetworkReaderState {
    var previous: [String: Counters] = [:]
    var lastTimestamp: Date?
    /// Cumuls rx/tx accumulés delta par delta (le wrap 32 bits des
    /// compteurs d'interface est déjà géré par le `&-` du delta).
    var totals = (received: 0.0, sent: 0.0)

    func update(current: [String: Counters], timestamp: Date,
                totals: (received: Double, sent: Double)) {
        previous = current
        lastTimestamp = timestamp
        self.totals = totals
    }
}

public final class NetworkReader {
    private let state = NetworkReaderState()

    // Interfaces à ignorer
    private static let ignored: Set<String> = [
        "lo0", "awdl0", "llw0", "bridge0", "anpi0", "gif0", "stf0",
        "utun0", "utun1", "utun2", "utun3", "utun4", "utun5",
        "vmnet1", "vmnet2", "vmnet3", "vnic0", "ap1"
    ]

    private static let watchdog: TimeInterval = 5

    public init() {}

    // MARK: - Public Methods

    /// Lit l'utilisation actuelle du réseau
    /// - Returns: NetworkUsage avec les débits de téléchargement et upload
    public func read() async throws -> NetworkUsage {
        let current = try await Self.collect()
        let now = Date()

        // Lire les valeurs précédentes de manière thread-safe via l'acteur
        let previousCopy = await state.previous
        let lastTimestampCopy = await state.lastTimestamp
        let totalsCopy = await state.totals

        // Le débit a besoin d'un intervalle
        guard let last = lastTimestampCopy else {
            await state.update(current: current, timestamp: now, totals: totalsCopy)
            return NetworkUsage(totalReceived: totalsCopy.received,
                                totalSent: totalsCopy.sent,
                                ssid: Self.wifiSSID(),
                                publicIP: AppPreferences.showPublicIP ? await Self.fetchPublicIP() : nil)
        }

        let elapsed = now.timeIntervalSince(last)
        guard elapsed > 0 else {
            return NetworkUsage(totalReceived: totalsCopy.received,
                                totalSent: totalsCopy.sent)
        }

        var down: Double = 0
        var upload: Double = 0
        var best: (String, Double)?

        for (name, counters) in current where !Self.ignored.contains(name) {
            guard let old = previousCopy[name] else { continue }
            // Gestion du overflow des compteurs 32 bits
            let deltaDown = Double(counters.rxBytes &- old.rxBytes)
            let deltaUp = Double(counters.txBytes &- old.txBytes)
            down += deltaDown
            upload += deltaUp
            let total = deltaDown + deltaUp
            if total > 0, best == nil || total > best!.1 {
                best = (name, total)
            }
        }

        // Cumuls : les deltas de l'intervalle s'ajoutent aux totaux.
        let newTotals = (received: totalsCopy.received + down,
                         sent: totalsCopy.sent + upload)
        // Mettre à jour de manière thread-safe
        await state.update(current: current, timestamp: now, totals: newTotals)

        return NetworkUsage(
            downloadPerSecond: down / elapsed,
            uploadPerSecond: upload / elapsed,
            totalReceived: newTotals.received,
            totalSent: newTotals.sent,
            activeInterface: best?.0,
            ssid: Self.wifiSSID(),
            publicIP: AppPreferences.showPublicIP ? await Self.fetchPublicIP() : nil
        )
    }

    // MARK: - Wi-Fi et IP publique

    /// SSID du réseau Wi-Fi actif : CoreWLAN d'abord, `networksetup` en repli.
    private static func wifiSSID() -> String? {
        if let ssid = CWWiFiClient.shared().interface()?.ssid(), !ssid.isEmpty {
            return ssid
        }
        return networksetupSSID()
    }

    /// Repli `networksetup -getairportnetwork en0` : la sortie contient
    /// « Current Wi-Fi Network: <ssid> ».
    private static func networksetupSSID() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        process.arguments = ["-getairportnetwork", "en0"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let output = String(data: data, encoding: .utf8),
              let line = output.split(separator: "\n")
                  .first(where: { $0.contains("Current Wi-Fi Network:") }),
              let ssid = line.split(separator: ":").last?
                  .trimmingCharacters(in: .whitespaces),
              !ssid.isEmpty
        else { return nil }
        return ssid
    }

    private static let ipLock = NSLock()
    nonisolated(unsafe) private static var publicIPCache: (date: Date, value: String?)?
    private static let ipCacheTTL: TimeInterval = 300

    /// IP publique, interrogée au plus une fois toutes les 5 min. Appel
    /// externe optionnel (désactivé par défaut, voir `AppPreferences.showPublicIP`).
    private static func fetchPublicIP() async -> String? {
        let cached = ipLock.withLock {
            publicIPCache.flatMap { Date().timeIntervalSince($0.date) < ipCacheTTL ? $0.value : nil }
        }
        if let cached { return cached }

        guard let url = URL(string: "https://api.ipify.org") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let ip = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ipLock.withLock { publicIPCache = (Date(), ip) }
            return ip
        } catch {
            // On met en cache le nil aussi, pour ne pas retenter à chaque tick.
            ipLock.withLock { publicIPCache = (Date(), nil) }
            return nil
        }
    }

    // MARK: - Private Methods

    /// Collecte les compteurs réseau de toutes les interfaces
    private static func collect() async throws -> [String: Counters] {
        var list: [String: Counters] = [:]

        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else {
            throw ReaderError.systemCallFailed(code: errno, function: "getifaddrs")
        }
        defer { freeifaddrs(head) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let node = cursor {
            let interface = node.pointee
            if let data = interface.ifa_data?.assumingMemoryBound(to: if_data.self) {
                let name = String(cString: interface.ifa_name)
                // ifi_ibytes/ifi_obytes sont des entiers 32 bits signés
                list[name] = Counters(
                    rxBytes: UInt32(truncatingIfNeeded: data.pointee.ifi_ibytes),
                    txBytes: UInt32(truncatingIfNeeded: data.pointee.ifi_obytes)
                )
            }
            cursor = interface.ifa_next
        }

        return list
    }
}
