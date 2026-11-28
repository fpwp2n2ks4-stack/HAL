//
//  FileSystemUsage.swift
//  HAL
//
//  Modèle pour un point de montage : un volume physique monté.
//

import Foundation

/// Un système de fichiers monté (volume physique /dev/...)
public struct FileSystemUsage: Sendable {
    /// Nom court du périphérique (« disk3s1s1 » pour /dev/disk3s1s1)
    public var device: String = ""
    /// Point de montage (« / », « /Volumes/Disque »…)
    public var mountPoint: String = ""
    /// Type de partition / système de fichiers (« apfs », « exfat »…)
    public var fileSystemType: String = ""
    /// Capacité totale en octets
    public var total: Double = 0
    /// Espace disponible pour l'utilisateur en octets (f_bavail)
    public var available: Double = 0
    /// Espace occupé en octets
    public var used: Double = 0

    /// Fraction utilisée (0...1)
    public var fraction: Double {
        total > 0 ? used / total : 0
    }

    public init() {}

    public init(device: String = "", mountPoint: String = "", fileSystemType: String = "",
                total: Double = 0, available: Double = 0, used: Double = 0) {
        self.device = device
        self.mountPoint = mountPoint
        self.fileSystemType = fileSystemType
        self.total = total
        self.available = available
        self.used = used
    }
}
