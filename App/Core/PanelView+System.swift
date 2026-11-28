//
//  PanelView+System.swift
//  HAL
//
//  L'onglet système : les métriques globales qui n'ont pas leur écran dans
//  le tableau de bord — load average, uptime, fréquence CPU, swap, Wi-Fi,
//  IP publique, puissance batterie, adaptateur — puis le tableau des
//  systèmes de fichiers montés et le top des plus gros dossiers.
//

import AppKit

extension PanelView {

    func drawSystemTab(at cursorY: inout CGFloat) {
        let isFlat = theme.id.isFlat
        let labelFont = theme.type.font(9.5, bold: isFlat)
        let valueFont = theme.type.font(9.5)
        let labelColor = isFlat ? theme.palette.text : theme.palette.dim
        let valueColor = isFlat ? theme.palette.text : theme.palette.accentSoft

        let vitals = snapshot.vitals
        let memory = snapshot.memory
        let network = snapshot.network
        let battery = snapshot.battery

        var rows: [(String, String)] = []
        rows.append((loc("CPU frequency"),
                     vitals.cpuFrequencyMHz > 0
                         ? String(format: "%.0f MHz", vitals.cpuFrequencyMHz)
                         : "—"))
        rows.append((loc("Load average"),
                     vitals.loadAverage.count == 3
                         ? vitals.loadAverage.map { String(format: "%.2f", $0) }.joined(separator: " / ")
                         : "—"))
        rows.append((loc("Uptime"),
                     vitals.uptime > 0 ? Formatters.duration(Int(vitals.uptime / 60)) : "—"))
        rows.append((loc("Memory free"),
                     "\(Formatters.bytes(memory.free)) · \(loc("inactive")) \(Formatters.bytes(memory.inactive))"))
        rows.append((loc("Swap"),
                     memory.swapTotal > 0
                         ? "\(Formatters.bytes(memory.swapUsed)) / \(Formatters.bytes(memory.swapTotal))"
                         : loc("disabled")))
        rows.append((loc("Wi-Fi"), network.ssid ?? "—"))
        if AppPreferences.showPublicIP {
            rows.append((loc("Public IP"), network.publicIP ?? "—"))
        }
        if battery.isPresent {
            rows.append((loc("Battery power"), String(format: "%.1f W", battery.power)))
        }
        if battery.isPlugged, battery.adapterWatts > 0 {
            rows.append((loc("Adapter"),
                         "\(battery.adapterWatts) W · \(String(format: "%.1f V", battery.adapterVoltage))"))
        }

        for row in rows {
            row.0.draw(at: NSPoint(x: contentX, y: cursorY),
                      withAttributes: [.font: labelFont, .foregroundColor: labelColor])
            drawRight(row.1, at: cursorY, rightEdge: bounds.width - padding,
                      font: valueFont, color: valueColor)
            cursorY += 18
        }

        drawFileSystemsTable(at: &cursorY)
        drawTopDirectoriesTable(at: &cursorY)
    }

    /// Métriques des tableaux : écart, titre, en-tête, hauteur de ligne.
    private static let tableGap: CGFloat = 4
    private static let tableTitleH: CGFloat = 15
    private static let tableHeaderH: CGFloat = 13
    private static let tableRowH: CGFloat = 13

    /// Nombre de lignes d'un tableau qui tiennent jusqu'au bas du panneau.
    private func tableRowCapacity(at cursorY: CGFloat, limit: Int) -> Int {
        let reserved = Self.tableGap + Self.tableTitleH + Self.tableHeaderH
        let available = panelHeight - cursorY - reserved
        return Swift.max(0, Swift.min(limit, Int(available / Self.tableRowH)))
    }

    private var systemFonts: (label: NSFont, value: NSFont, labelColor: NSColor, valueColor: NSColor) {
        let isFlat = theme.id.isFlat
        return (theme.type.font(9.5, bold: isFlat), theme.type.font(9.5),
                isFlat ? theme.palette.text : theme.palette.dim,
                isFlat ? theme.palette.text : theme.palette.accentSoft)
    }

    /// Tableau des systèmes de fichiers : un volume physique par ligne
    /// (périphérique, répertoire, type, total, disponible, utilisé Mo/%).
    private func drawFileSystemsTable(at cursorY: inout CGFloat) {
        let fileSystems = snapshot.fileSystems
        guard !fileSystems.isEmpty else { return }

        let fonts = systemFonts
        let capacity = tableRowCapacity(at: cursorY, limit: DiskReader.maxFileSystems)
        guard capacity > 0 else { return }

        cursorY += Self.tableGap
        loc("File systems").draw(at: NSPoint(x: contentX, y: cursorY),
                                withAttributes: [.font: fonts.label, .foregroundColor: fonts.labelColor])
        cursorY += Self.tableTitleH

        // Colonnes : trois textes à gauche, trois nombres alignés à droite.
        let rightEdge = bounds.width - padding
        let colMount = contentX + 64
        let colType = contentX + 196
        let rightTotal = rightEdge - 154
        let rightAvail = rightEdge - 100
        let headerAttrs: [NSAttributedString.Key: Any] = [.font: fonts.label, .foregroundColor: fonts.labelColor]
        loc("Device").draw(at: NSPoint(x: contentX, y: cursorY), withAttributes: headerAttrs)
        loc("Mount point").draw(at: NSPoint(x: colMount, y: cursorY), withAttributes: headerAttrs)
        loc("Type").draw(at: NSPoint(x: colType, y: cursorY), withAttributes: headerAttrs)
        drawRight(loc("Total"), at: cursorY, rightEdge: rightTotal, font: fonts.label, color: fonts.labelColor)
        drawRight(loc("Available"), at: cursorY, rightEdge: rightAvail, font: fonts.label, color: fonts.labelColor)
        drawRight(loc("Used"), at: cursorY, rightEdge: rightEdge, font: fonts.label, color: fonts.labelColor)
        cursorY += Self.tableHeaderH

        let textAttrs: [NSAttributedString.Key: Any] = [.font: fonts.value, .foregroundColor: fonts.labelColor]
        for fs in fileSystems.prefix(capacity) {
            fs.device.draw(at: NSPoint(x: contentX, y: cursorY), withAttributes: textAttrs)
            truncated(fs.mountPoint, toWidth: 128, font: fonts.value)
                .draw(at: NSPoint(x: colMount, y: cursorY), withAttributes: textAttrs)
            fs.fileSystemType.draw(at: NSPoint(x: colType, y: cursorY), withAttributes: textAttrs)
            drawRight(Formatters.bytes(fs.total), at: cursorY, rightEdge: rightTotal,
                      font: fonts.value, color: fonts.valueColor)
            drawRight(Formatters.bytes(fs.available), at: cursorY, rightEdge: rightAvail,
                      font: fonts.value, color: fonts.valueColor)
            drawRight("\(Formatters.bytes(fs.used)) (\(Int((fs.fraction * 100).rounded())) %)",
                      at: cursorY, rightEdge: rightEdge, font: fonts.value, color: fonts.valueColor)
            cursorY += Self.tableRowH
        }
    }

    /// Top des plus gros dossiers consommateurs d'espace (tous volumes :
    /// interne et périphériques branchés), avec taille et % du volume.
    private func drawTopDirectoriesTable(at cursorY: inout CGFloat) {
        let fonts = systemFonts
        let capacity = tableRowCapacity(at: cursorY, limit: DiskReader.maxTopDirectories)
        guard capacity > 0 else { return }

        cursorY += Self.tableGap
        loc("Top directories").draw(at: NSPoint(x: contentX, y: cursorY),
                                   withAttributes: [.font: fonts.label, .foregroundColor: fonts.labelColor])
        cursorY += Self.tableTitleH

        // Colonnes : Volume, Dossier, puis Taille et % alignés à droite.
        let rightEdge = bounds.width - padding
        let colDir = contentX + 104
        let rightSize = rightEdge - 52
        let headerAttrs: [NSAttributedString.Key: Any] = [.font: fonts.label, .foregroundColor: fonts.labelColor]
        loc("Volume").draw(at: NSPoint(x: contentX, y: cursorY), withAttributes: headerAttrs)
        loc("Directory").draw(at: NSPoint(x: colDir, y: cursorY), withAttributes: headerAttrs)
        drawRight(loc("Size"), at: cursorY, rightEdge: rightSize, font: fonts.label, color: fonts.labelColor)
        drawRight("%", at: cursorY, rightEdge: rightEdge, font: fonts.label, color: fonts.labelColor)
        cursorY += Self.tableHeaderH

        let entries = snapshot.topDirectories
        let textAttrs: [NSAttributedString.Key: Any] = [.font: fonts.value, .foregroundColor: fonts.labelColor]
        if entries.isEmpty {
            // Premier scan en cours (mis en cache par le reader).
            loc("Scanning…").draw(at: NSPoint(x: contentX, y: cursorY), withAttributes: textAttrs)
            cursorY += Self.tableRowH
            return
        }
        for dir in entries.prefix(capacity) {
            truncated(dir.mountPoint, toWidth: 96, font: fonts.value)
                .draw(at: NSPoint(x: contentX, y: cursorY), withAttributes: textAttrs)
            truncated(dir.path, toWidth: rightSize - 8 - colDir, font: fonts.value)
                .draw(at: NSPoint(x: colDir, y: cursorY), withAttributes: textAttrs)
            drawRight(Formatters.bytes(Double(dir.size)), at: cursorY, rightEdge: rightSize,
                      font: fonts.value, color: fonts.valueColor)
            drawRight("\(Int((dir.fraction * 100).rounded())) %", at: cursorY, rightEdge: rightEdge,
                      font: fonts.value, color: fonts.valueColor)
            cursorY += Self.tableRowH
        }
    }
}
