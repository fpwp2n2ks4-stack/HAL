//
//  ProcessUsage.swift
//  HAL
//
//  Modèle pour l'utilisation d'un processus.
//

/// Charge d'un processus
public struct ProcessUsage: Sendable {
    public var name: String = ""
    /// Identifiant du processus
    public var pid: Int32 = 0
    /// Charge CPU en pourcentage
    public var cpu: Double = 0
    /// Mémoire résidente (RSS) en octets
    public var memory: Double = 0
    /// Débit réseau entrant, en octets/seconde (0 si inconnu — userland)
    public var netInPerSecond: Double = 0
    /// Débit réseau sortant, en octets/seconde (0 si inconnu — userland)
    public var netOutPerSecond: Double = 0

    public init() {}

    public init(name: String, pid: Int32, cpu: Double, memory: Double,
                netInPerSecond: Double = 0, netOutPerSecond: Double = 0) {
        self.name = name
        self.pid = pid
        self.cpu = cpu
        self.memory = memory
        self.netInPerSecond = netInPerSecond
        self.netOutPerSecond = netOutPerSecond
    }
}
