//
//  DiskReader.swift
//  HAL
//
//  Lecteur de l'utilisation du disque.
//

import Foundation
import Darwin

/// Lecteur de l'utilisation du disque
public struct DiskReader: Sendable {

    public init() {}

    /// Lit l'utilisation actuelle du disque
    /// - Returns: DiskUsage avec toutes les informations du disque
    public func read() async throws -> DiskUsage {
        var usage = DiskUsage()
        usage.isPresent = false

        // Lire le volume racine
        var statBuffer = statfs()
        guard statfs("/", &statBuffer) == 0 else {
            return usage
        }

        let blockSize = Double(statBuffer.f_bsize)
        usage.used = Double(statBuffer.f_blocks - statBuffer.f_bfree) * blockSize
        usage.total = Double(statBuffer.f_blocks) * blockSize
        usage.free = Double(statBuffer.f_bfree) * blockSize
        usage.isPresent = true

        // Type de système de fichiers
        // Note: f_fsid est de type fsid_t, on utilise une représentation simple
        usage.fileSystem = "APFS"

        // Activité disque réelle : cumul des octets lus/écrits depuis le
        // boot (IOKit `IOBlockStorageDriver` → `Statistics`), rapporté à
        // l'intervalle entre deux lectures pour le débit, et exposé tel
        // quel pour les totaux.
        let now = Date()
        let io = Self.ioLock.withLock { () -> (rates: (read: Double, write: Double)?, totals: (read: UInt64, write: UInt64))? in
            guard let io = Self.cumulativeIOBytes() else { return nil }
            let old = Self.previousIO
            Self.previousIO = (now, io.read, io.write)
            let rates: (read: Double, write: Double)?
            if let old, now.timeIntervalSince(old.date) > 0 {
                let elapsed = now.timeIntervalSince(old.date)
                rates = (Double(io.read &- old.read) / elapsed,
                         Double(io.write &- old.write) / elapsed)
            } else {
                rates = nil
            }
            return (rates, io)
        }
        if let io {
            if let rates = io.rates {
                usage.readPerSecond = rates.read
                usage.writePerSecond = rates.write
            }
            usage.totalRead = Double(io.totals.read)
            usage.totalWritten = Double(io.totals.write)
        }

        // S.M.A.R.T. : non exposé par les SSD NVMe Apple en userland, on
        // laisse nil plutôt que d'inventer une valeur.
        usage.smartTemperature = nil
        usage.smartHealth = nil

        return usage
    }

    // MARK: - Points de montage

    /// Nombre maximal de volumes affichés (racine comprise).
    public static let maxFileSystems = 5

    /// Systèmes de fichiers des volumes « importants » : la racine `/` et
    /// les volumes montés sous `/Volumes/` (volumes physiques /dev/...),
    /// un point de montage retenu par périphérique, triés par espace occupé
    /// décroissant (les plus gros consommateurs d'abord), limités à
    /// `maxFileSystems`. Vide si `getmntinfo` échoue.
    public func readFileSystems() -> [FileSystemUsage] {
        var mounts: UnsafeMutablePointer<statfs>?
        let count = getmntinfo(&mounts, MNT_NOWAIT)
        guard count > 0, let list = mounts else { return [] }

        // Un seul point de montage retenu par périphérique : la racine
        // d'abord, puis /Volumes/..., puis le chemin le plus court.
        var bestByDevice: [String: FileSystemUsage] = [:]
        for i in 0..<Int(count) {
            let stat = list[i]
            let fromName = Self.fixedCString(stat.f_mntfromname)
            guard fromName.hasPrefix("/dev/") else { continue }
            let mountPoint = Self.fixedCString(stat.f_mntonname)
            // Les volumes système (/System/Volumes/...) encombreraient le
            // tableau sans rien apporter : racine et /Volumes/ suffisent.
            guard mountPoint == "/" || mountPoint.hasPrefix("/Volumes/") else { continue }
            let blockSize = Double(stat.f_bsize)
            let total = Double(stat.f_blocks) * blockSize
            guard total > 0 else { continue }
            let free = Double(stat.f_bfree) * blockSize
            let entry = FileSystemUsage(
                device: (fromName as NSString).lastPathComponent,
                mountPoint: mountPoint,
                fileSystemType: Self.fixedCString(stat.f_fstypename).lowercased(),
                total: total,
                available: Double(stat.f_bavail) * blockSize,
                used: total - free
            )
            if let existing = bestByDevice[entry.device] {
                if Self.mountRank(entry.mountPoint) < Self.mountRank(existing.mountPoint)
                    || (Self.mountRank(entry.mountPoint) == Self.mountRank(existing.mountPoint)
                        && entry.mountPoint.count < existing.mountPoint.count) {
                    bestByDevice[entry.device] = entry
                }
            } else {
                bestByDevice[entry.device] = entry
            }
        }

        return bestByDevice.values
            .sorted { lhs, rhs in
                // Les plus gros consommateurs d'espace d'abord.
                if lhs.used != rhs.used { return lhs.used > rhs.used }
                return lhs.total > rhs.total
            }
            .prefix(Self.maxFileSystems)
            .map { $0 }
    }

    /// Rang d'importance d'un point de montage pour le dédoublonnage par
    /// périphérique : 0 = racine, 1 = /Volumes/…, 2 = autre.
    private static func mountRank(_ path: String) -> Int {
        if path == "/" { return 0 }
        if path.hasPrefix("/Volumes/") { return 1 }
        return 2
    }

    /// Chaîne C d'un champ fixe de `statfs` (tuple de CChar).
    private static func fixedCString<T>(_ tuple: T) -> String {
        withUnsafeBytes(of: tuple) { raw in
            guard let base = raw.bindMemory(to: CChar.self).baseAddress else { return "" }
            return String(cString: base)
        }
    }

    // MARK: - Plus gros dossiers

    /// Nombre maximal de dossiers affichés.
    public static let maxTopDirectories = 5
    /// Durée de validité du cache du scan (un parcours récursif de `/`
    /// coûte plusieurs secondes, on ne le refait pas à chaque snapshot).
    public static let topDirectoriesTTL: TimeInterval = 90
    /// Budget temps de la partie utilisateur (/Users/…) : toujours prioritaire.
    private static let userScanTimeBudget: TimeInterval = 30
    /// Budget temps du scan complet : au-delà, on s'arrête (tailles partielles)
    /// et il ne reste que la partie utilisateur.
    private static let scanTimeBudget: TimeInterval = 45

    private static let topDirLock = NSLock()
    nonisolated(unsafe) private static var topDirsCache: (date: Date, value: [DirectoryUsage])?
    nonisolated(unsafe) private static var topDirsScanning = false

    /// Top `maxTopDirectories` des dossiers les plus consommateurs, sur tous
    /// les volumes importants (racine + /Volumes/…). Renvoie le cache si
    /// frais, sinon déclenche un scan en arrière-plan et renvoie la valeur
    /// courante (vide au premier appel).
    public func readTopDirectories() -> [DirectoryUsage] {
        let cached = Self.topDirLock.withLock { Self.topDirsCache }
        if let cached, Date().timeIntervalSince(cached.date) < Self.topDirectoriesTTL {
            return cached.value
        }
        let shouldScan = Self.topDirLock.withLock { () -> Bool in
            if Self.topDirsScanning { return false }
            Self.topDirsScanning = true
            return true
        }
        if shouldScan {
            let mounts = readFileSystems()
            Task.detached(priority: .utility) {
                let result = Self.scanTopDirectories(mounts: mounts)
                Self.topDirLock.withLock {
                    Self.topDirsCache = (Date(), result)
                    Self.topDirsScanning = false
                }
            }
        }
        return cached?.value ?? []
    }

    /// Identifiant disque (device, inode) : les firmlinks APFS partagent
    /// l'inode de leur cible, ce qui permet de ne jamais scanner deux fois
    /// le même dossier (et d'éviter les boucles via firmlinks).
    private struct FileID: Hashable {
        let device: UInt64
        let inode: UInt64
    }

    private static func fileID(of url: URL) -> FileID? {
        var st = stat()
        guard stat(url.path, &st) == 0 else { return nil }
        return FileID(device: UInt64(bitPattern: Int64(st.st_dev)), inode: st.st_ino)
    }

    /// Scan : sous-dossiers directs de chaque point de montage. Pour la
    /// racine, la partie utilisateur (/Users/<user>/…, ~/Vidéos…) passe
    /// d'abord avec son propre budget ; si le scan prend trop de temps, il
    /// ne reste que cette partie utilisateur. /System (volume scellé) est
    /// exclu de la racine.
    private static func scanTopDirectories(mounts: [FileSystemUsage]) -> [DirectoryUsage] {
        let fm = FileManager.default
        let start = Date()
        let userDeadline = start.addingTimeInterval(Self.userScanTimeBudget)
        let deadline = start.addingTimeInterval(Self.scanTimeBudget)
        var entries: [DirectoryUsage] = []
        var visited = Set<FileID>()
        // Un point de montage est scanné via son propre volume : on ne le
        // rescanne pas en tant que sous-dossier de /Volumes.
        let mountPoints = Set(mounts.map { $0.mountPoint })

        func scan(_ dir: URL, until limit: Date, mount: FileSystemUsage) {
            if Date() > limit { return }
            // Firmlink vers un dossier déjà vu : on saute.
            if let id = Self.fileID(of: dir), !visited.insert(id).inserted { return }
            let size = Self.directorySize(of: dir, deadline: limit, visited: &visited)
            guard size > 0 else { return }
            entries.append(DirectoryUsage(
                name: dir.lastPathComponent,
                path: dir.path,
                mountPoint: mount.mountPoint,
                device: mount.device,
                size: size,
                total: UInt64(Swift.max(mount.total, 0))
            ))
        }

        for mount in mounts {
            let root = URL(fileURLWithPath: mount.mountPoint)
            if let id = Self.fileID(of: root) { visited.insert(id) }
            if mount.mountPoint == "/" {
                // Partie utilisateur d'abord, budget garanti.
                for user in Self.subdirectories(of: URL(fileURLWithPath: "/Users"), fm: fm)
                    where user.lastPathComponent != "Shared" {
                    for dir in Self.subdirectories(of: user, fm: fm) {
                        if Date() > userDeadline { break }
                        scan(dir, until: userDeadline, mount: mount)
                    }
                }
                // Puis le reste de la racine, s'il reste du temps.
                for dir in Self.subdirectories(of: root, fm: fm)
                    where dir.lastPathComponent != "System" && !mountPoints.contains(dir.path) {
                    if Date() > deadline { break }
                    scan(dir, until: deadline, mount: mount)
                }
            } else {
                for dir in Self.subdirectories(of: root, fm: fm)
                    where !mountPoints.contains(dir.path) {
                    if Date() > deadline { break }
                    scan(dir, until: deadline, mount: mount)
                }
            }
        }

        return entries
            .sorted { $0.size > $1.size }
            .prefix(Self.maxTopDirectories)
            .map { $0 }
    }

    /// Sous-dossiers immédiats (liens symboliques et entrées cachées exclus).
    private static func subdirectories(of url: URL, fm: FileManager) -> [URL] {
        guard let children = try? fm.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return [] }
        return children.filter { child in
            guard !child.lastPathComponent.hasPrefix(".") else { return false }
            guard let vals = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            else { return false }
            return vals.isDirectory == true && vals.isSymbolicLink != true
        }
    }

    /// Taille récursive d'un dossier (parcours itératif, liens symboliques
    /// non suivis, entrées cachées ignorées, firmlinks déjà vus ignorés,
    /// dossiers illisibles ignorés).
    private static func directorySize(of url: URL, deadline: Date,
                                      visited: inout Set<FileID>) -> UInt64 {
        let fm = FileManager.default
        guard let rootID = Self.fileID(of: url) else { return 0 }
        visited.insert(rootID)
        let rootDevice = rootID.device
        var total: UInt64 = 0
        var stack: [URL] = [url]
        var count = 0
        while let current = stack.popLast() {
            count += 1
            if count % 256 == 0, Date() > deadline { break }
            guard let children = try? fm.contentsOfDirectory(
                at: current,
                includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey, .isSymbolicLinkKey])
            else { continue }
            for child in children {
                guard !child.lastPathComponent.hasPrefix(".") else { continue }
                guard let vals = try? child.resourceValues(
                    forKeys: [.fileSizeKey, .isDirectoryKey, .isSymbolicLinkKey])
                else { continue }
                if vals.isSymbolicLink == true { continue }
                if vals.isDirectory == true {
                    guard let id = Self.fileID(of: child) else { continue }
                    // Autre système de fichiers : point de montage d'un
                    // volume déjà scanné par ailleurs, on ne le rescanne pas.
                    if id.device != rootDevice { continue }
                    // Firmlink vers un dossier déjà compté : on saute.
                    if !visited.insert(id).inserted { continue }
                    stack.append(child)
                } else {
                    total &+= UInt64(vals.fileSize ?? 0)
                }
            }
        }
        return total
    }

    // MARK: - Activité disque (IOKit)

    private static let ioLock = NSLock()
    nonisolated(unsafe) private static var previousIO: (date: Date, read: UInt64, write: UInt64)?

    /// Octets lus/écrits cumulés depuis le boot, tous disques confondus.
    /// `nil` si IOKit échoue.
    private static func cumulativeIOBytes() -> (read: UInt64, write: UInt64)? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
                                            IOServiceMatching("IOBlockStorageDriver"),
                                            &iterator) == kIOReturnSuccess else { return nil }
        defer { IOObjectRelease(iterator) }

        var read: UInt64 = 0
        var write: UInt64 = 0
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let stats = IORegistryEntryCreateCFProperty(
                      service, "Statistics" as CFString, kCFAllocatorDefault, 0)?
                  .takeRetainedValue() as? [String: Any] else { continue }
            if let value = stats["Bytes (Read)"] as? UInt64 { read &+= value }
            if let value = stats["Bytes (Write)"] as? UInt64 { write &+= value }
        }
        return (read, write)
    }
}
