//
//  SystemVitals.swift
//  HAL
//
//  Modèle pour les métriques système globales : charge (load average),
//  uptime, fréquence CPU courante.
//

import Foundation

/// Métriques système globales (pas rattachées à un composant précis)
public struct SystemVitals: Sendable {
    /// Load average 1 / 5 / 15 minutes (vide si indisponible)
    public var loadAverage: [Double] = []
    /// Uptime en secondes
    public var uptime: TimeInterval = 0
    /// Date du boot
    public var bootTime: Date = .distantPast
    /// Fréquence CPU courante, en MHz (0 si indisponible)
    public var cpuFrequencyMHz: Double = 0

    public init() {}

    public init(loadAverage: [Double], uptime: TimeInterval, bootTime: Date, cpuFrequencyMHz: Double) {
        self.loadAverage = loadAverage
        self.uptime = uptime
        self.bootTime = bootTime
        self.cpuFrequencyMHz = cpuFrequencyMHz
    }
}
