//
//  MemoryUsage.swift
//  HAL
//
//  Modèle pour l'utilisation de la mémoire.
//

/// Représente l'utilisation de la mémoire
public struct MemoryUsage: Sendable {
    /// Mémoire utilisée en octets
    public var used: Double = 0
    /// Mémoire totale en octets
    public var total: Double = 0
    /// Mémoire compressée en octets
    public var compressed: Double = 0
    /// Mémoire wired en octets
    public var wired: Double = 0
    /// Mémoire libre en octets
    public var free: Double = 0
    /// Mémoire inactive en octets
    public var inactive: Double = 0
    /// Mémoire speculative en octets
    public var speculative: Double = 0
    /// Swap utilisé en octets
    public var swapUsed: Double = 0
    /// Swap total en octets
    public var swapTotal: Double = 0

    /// Fraction de mémoire utilisée (0...1)
    public var fraction: Double {
        total > 0 ? used / total : 0
    }

    public init() {}

    public init(used: Double, total: Double, compressed: Double, wired: Double,
                free: Double = 0, inactive: Double = 0, speculative: Double = 0,
                swapUsed: Double = 0, swapTotal: Double = 0) {
        self.used = used
        self.total = total
        self.compressed = compressed
        self.wired = wired
        self.free = free
        self.inactive = inactive
        self.speculative = speculative
        self.swapUsed = swapUsed
        self.swapTotal = swapTotal
    }
}
