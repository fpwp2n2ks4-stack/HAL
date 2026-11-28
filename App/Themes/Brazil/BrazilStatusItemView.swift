//
//  BrazilStatusItemView.swift
//  HAL
//
//  La marque du Ministère dans la barre de menus : le petit disque de
//  laiton ailé, rouge quand la machine s'attire l'attention du
//  Ministère. Le relevé reste à droite, monospace, comme partout.
//

import AppKit

final class BrazilStatusItemView: StatusItemView {

    private let badgeSize: CGFloat = 14

    override var intrinsicContentSize: NSSize {
        let text = readout
        return NSSize(width: badgeSize + 6 + readoutWidth(text), height: 16)
    }

    override func draw(_ dirtyRect: NSRect) {
        let critical = isCritical
        let palette = theme.palette

        let rect = NSRect(x: 1, y: (bounds.height - badgeSize) / 2,
                          width: badgeSize, height: badgeSize)
        let center = NSPoint(x: rect.midX, y: rect.midY)
        let tint = critical ? palette.danger : palette.accent

        // Ailes : trois barres effilées, version minuscule de l'insigne.
        tint.withAlphaComponent(0.85).setFill()
        for (row, reach) in [4.5, 6.5, 4.5].enumerated() {
            let dy = CGFloat(row - 1) * 2.4
            for side in [1.0, -1.0] {
                let wing = NSBezierPath()
                wing.move(to: NSPoint(x: center.x + side * 2.5,
                                      y: center.y + dy + 0.8))
                wing.line(to: NSPoint(x: center.x + side * (reach + 2.5),
                                      y: center.y + dy))
                wing.line(to: NSPoint(x: center.x + side * 2.5,
                                      y: center.y + dy - 0.8))
                wing.close()
                wing.fill()
            }
        }

        // Disque central.
        tint.setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x - 3, y: center.y - 3,
                                    width: 6, height: 6)).fill()

        readout.draw(at: NSPoint(x: badgeSize + 6,
                                y: (bounds.height - readoutFont.pointSize) / 2),
                    withAttributes: readoutAttributes)
    }
}
