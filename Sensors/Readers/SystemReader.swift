//
//  SystemReader.swift
//  HAL
//
//  Métriques système globales : load average (1/5/15 min), uptime via
//  `kern.boottime`, fréquence CPU courante via `hw.cpufrequency`.
//  Tout est en lecture seule via sysctl / getloadavg — aucun sous-processus.
//

import Foundation
import Darwin

/// Lecteur des métriques système globales
public final class SystemReader: @unchecked Sendable {

    /// Fréquence CPU lue en arrière-plan (IOReport bloque ~1,1 s pour son
    /// delta de samples) : cache avec TTL, `read()` ne bloque jamais.
    private var cachedFrequencyMHz: Double = 0
    private var cachedAt: Date = .distantPast
    private let lock = NSLock()
    private var backgroundTask: Task<Void, Never>?

    public init() {
        backgroundTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                let mhz = CPUFrequency.ioReportMHzBlocking()
                if mhz > 0 {
                    self.lock.withLock {
                        self.cachedFrequencyMHz = mhz
                        self.cachedAt = Date()
                    }
                }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    deinit {
        backgroundTask?.cancel()
    }

    /// Lit les métriques système actuelles
    public func read() -> SystemVitals {
        var vitals = SystemVitals()

        // Load average 1 / 5 / 15 minutes.
        var loads = [Double](repeating: 0, count: 3)
        if getloadavg(&loads, 3) == 3 {
            vitals.loadAverage = loads
        }

        // Boot time → uptime.
        var size = 0
        sysctlbyname("kern.boottime", nil, &size, nil, 0)
        if size == MemoryLayout<timeval>.size {
            var boot = timeval()
            sysctlbyname("kern.boottime", &boot, &size, nil, 0)
            vitals.bootTime = Date(timeIntervalSince1970: TimeInterval(boot.tv_sec))
            vitals.uptime = Date().timeIntervalSince(vitals.bootTime)
        }

        // Fréquence CPU courante : sysctl `hw.cpufrequency` (Intel), sinon
        // cache IOReport lu en arrière-plan (Apple Silicon, macOS <= 25).
        // 0 (affiché « — ») si aucune source n'existe — ex. macOS 26+ où
        // IOReport.framework a été supprimé et hw.cpufrequency n'existe pas
        // sur Apple Silicon.
        let sysctlMHz = CPUFrequency.sysctlMHz()
        let ioMHz = lock.withLock {
            Date().timeIntervalSince(cachedAt) < 5 ? cachedFrequencyMHz : 0
        }
        vitals.cpuFrequencyMHz = sysctlMHz > 0 ? sysctlMHz : ioMHz

        return vitals
    }
}
