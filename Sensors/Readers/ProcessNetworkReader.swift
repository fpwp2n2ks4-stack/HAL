//
//  ProcessNetworkReader.swift
//  HAL
//
//  Débit réseau **par processus**, via `nettop -P -L 1` (résumé par processus,
//  sortie CSV, un échantillon puis sortie).
//
//  ## Limite assumée : userland
//
//  Sans privilèges, `nettop` ne voit que les sockets des processus de
//  l'utilisateur courant — exactement comme `lsof -i` (voir
//  `ConnectionReader`). Un processus système ou d'un autre utilisateur
//  apparaîtra avec 0 octet, pas avec son vrai débit. Le cockpit affiche donc
//  ce qu'il voit réellement, plutôt qu'une totalité inaccessible.
//
//  `nettop -P -L 1` renvoie les compteurs **cumulés** du noyau ; le débit est
//  le delta entre deux relevés, comme pour les interfaces (`NetworkReader`).
//  Une seule invocation pour tous les processus — jamais un nettop par PID.
//

import Foundation

/// Débit réseau d'un processus, en octets/seconde
public struct ProcessNetworkRate: Sendable {
    public var bytesInPerSecond: Double = 0
    public var bytesOutPerSecond: Double = 0

    public init() {}

    public init(bytesInPerSecond: Double, bytesOutPerSecond: Double) {
        self.bytesInPerSecond = bytesInPerSecond
        self.bytesOutPerSecond = bytesOutPerSecond
    }
}

/// Lecteur du débit réseau par PID (`nettop -P -L 1`, userland).
public final class ProcessNetworkReader: @unchecked Sendable {

    /// Délai au-delà duquel `nettop` est tué (il doit rendre la main en ~1 s).
    private static let watchdog: TimeInterval = 5

    private var previous: [Int32: (in: UInt64, out: UInt64)] = [:]
    private var lastDate: Date?
    private let lock = NSLock()

    public init() {}

    /// Débits réseau par PID (octets/s), par delta entre deux relevés.
    /// La première lecture (pas de passé) renvoie un dictionnaire vide.
    public func read() async -> [Int32: ProcessNetworkRate] {
        let now = Date()
        guard let output = Self.runNettop() else { return [:] }
        let totals = Self.parse(output)

        return lock.withLock {
            let old = previous
            let oldDate = lastDate
            previous = totals
            lastDate = now
            guard let oldDate, now.timeIntervalSince(oldDate) > 0 else { return [:] }
            let elapsed = now.timeIntervalSince(oldDate)
            var rates: [Int32: ProcessNetworkRate] = [:]
            rates.reserveCapacity(totals.count)
            for (pid, current) in totals {
                // Un PID réutilisé peut avoir un compteur plus petit : on
                // repart de zéro plutôt que d'afficher un débit absurde.
                let oldIn = current.in >= (old[pid]?.in ?? 0) ? (old[pid]?.in ?? 0) : 0
                let oldOut = current.out >= (old[pid]?.out ?? 0) ? (old[pid]?.out ?? 0) : 0
                rates[pid] = ProcessNetworkRate(
                    bytesInPerSecond: Double(current.in &- oldIn) / elapsed,
                    bytesOutPerSecond: Double(current.out &- oldOut) / elapsed
                )
            }
            return rates
        }
    }

    // MARK: - nettop

    /// Une passe `nettop -P -L 1` : résumé par processus, CSV, un échantillon.
    private static func runNettop() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/nettop")
        process.arguments = ["-P", "-L", "1"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        // Chien de garde : un nettop figé ne doit pas bloquer la file de fond.
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + watchdog) {
            if process.isRunning { process.terminate() }
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(data: data, encoding: .utf8)
    }

    /// Parse la sortie CSV de `nettop -P -L 1`.
    ///
    /// Header : `time,,interface,state,bytes_in,bytes_out,...`
    /// Lignes : `11:56:04.943987,syslogd.365,,,0,10122,0,0,0,...`
    /// — champ 2 = `nom.pid`, champs 5 et 6 = octets in/out cumulés.
    static func parse(_ output: String) -> [Int32: (in: UInt64, out: UInt64)] {
        var totals: [Int32: (in: UInt64, out: UInt64)] = [:]
        for line in output.split(separator: "\n", omittingEmptySubsequences: true) {
            // `omittingEmptySubsequences: false` : les champs vides (interface,
            // state) doivent compter pour garder les indices alignés.
            let fields = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard fields.count > 5,
                  let dot = fields[1].lastIndex(of: "."),
                  let pid = Int32(fields[1][fields[1].index(after: dot)...]),
                  let bytesIn = UInt64(fields[4]),
                  let bytesOut = UInt64(fields[5])
            else { continue }
            let old = totals[pid] ?? (0, 0)
            totals[pid] = (old.in &+ bytesIn, old.out &+ bytesOut)
        }
        return totals
    }
}
