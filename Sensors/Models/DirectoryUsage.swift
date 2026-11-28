//
//  DirectoryUsage.swift
//  HAL
//
//  Modèle pour un répertoire consommateur d'espace disque.
//

import Foundation

/// Un répertoire parmi les plus gros consommateurs d'un volume monté
public struct DirectoryUsage: Sendable {
    /// Nom du dossier (« Vidéos »)
    public var name: String = ""
    /// Chemin complet (« /Users/arch/Vidéos »)
    public var path: String = ""
    /// Point de montage du volume qui le contient (« / », « /Volumes/… »)
    public var mountPoint: String = ""
    /// Périphérique du volume (« disk3s3s1 »)
    public var device: String = ""
    /// Taille occupée en octets
    public var size: UInt64 = 0
    /// Capacité totale du volume en octets
    public var total: UInt64 = 0

    /// Fraction de la capacité du volume (0...1)
    public var fraction: Double {
        total > 0 ? Double(size) / Double(total) : 0
    }

    public init() {}

    public init(name: String = "", path: String = "", mountPoint: String = "",
                device: String = "", size: UInt64 = 0, total: UInt64 = 0) {
        self.name = name
        self.path = path
        self.mountPoint = mountPoint
        self.device = device
        self.size = size
        self.total = total
    }
}
