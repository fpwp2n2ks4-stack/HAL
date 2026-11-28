//
//  CyberpunkStatusItemView.swift
//  HAL
//
//  Barre de menus Cyberpunk : valeur en cyan, insigne magenta « N/C »
//  quand la valeur est masquée (îlot au repos).
//
import AppKit

final class CyberpunkStatusItemView: StatusItemView {

    /// Quand la valeur est masquée (îlot au repos, à côté de la caméra),
    /// le thème garde une petite signature : Night City.
    private let glyph = "N/C"

    override func draw(_ dirtyRect: NSRect) {
        let critical = isCritical
        let palette = theme.palette
        let shown = readout
        if shown.isEmpty {
            // Insigne seul (îlot au repos) : la marque garde sa couleur.
            let color = critical ? palette.danger : palette.accent
            var attrs: [NSAttributedString.Key: Any] = [.font: readoutFont, .foregroundColor: color]
            if let glow = theme.type.glow(color, radius: 3) {
                attrs[.shadow] = glow
            }
            glyph.draw(at: NSPoint(x: 2, y: (bounds.height - readoutFont.pointSize) / 2),
                       withAttributes: attrs)
        } else {
            // Le relevé suit la lisibilité commune (comme Brazil).
            readout.draw(at: NSPoint(x: 4, y: (bounds.height - readoutFont.pointSize) / 2),
                         withAttributes: readoutAttributes)
        }
    }

    override var intrinsicContentSize: NSSize {
        let text = readout
        let font = readoutFont
        if text.isEmpty {
            return NSSize(width: glyph.size(withAttributes: [.font: font]).width + 4,
                          height: 16)
        }
        let width = text.size(withAttributes: [.font: font]).width
        return NSSize(width: width + 8, height: 16)
    }
}
