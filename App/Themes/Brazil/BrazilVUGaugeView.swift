//
//  BrazilVUGaugeView.swift
//  HAL
//
//  Le cadran du VU-mètre en vue dédiée : c'est le seul morceau vivant
//  du panneau, et ses ~20 Hz ne doivent coûter que ses quelques
//  dizaines de points — l'aiguille danse, le reste du cockpit dort.
//  C'est aussi ce qui évite le péché originel des vues à calque : une
//  animation à cadence élevée qui traîne tout son panneau derrière elle.
//

import AppKit

final class BrazilVUGaugeView: NSView {

    /// Les couleurs et la police, reçues du thème — des structures de
    /// valeur, le cadran n'a pas besoin de l'identité complète.
    private let palette: ThemePalette
    private let typography: ThemeTypography

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    init(frame: NSRect, palette: ThemePalette, typography: ThemeTypography) {
        self.palette = palette
        self.typography = typography
        super.init(frame: frame)
        // Son propre calque, ou AppKit redéclenche le draw du panneau
        // parent à chaque frame — tout son code, pour 78 points de
        // cadran. À calque autonome, l'animation ne connaît que lui.
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) n'est pas supporté") }

    override func draw(_ dirtyRect: NSRect) {
        let frame = bounds
        let clock = BrazilVUClock.shared

        // Boîtier laiton, face crème.
        palette.panelDeep.withAlphaComponent(0.9).setFill()
        NSBezierPath(roundedRect: frame, xRadius: 4, yRadius: 4).fill()
        palette.accent.withAlphaComponent(0.7).setStroke()
        let caseBorder = NSBezierPath(roundedRect: frame.insetBy(dx: 0.5, dy: 0.5),
                                      xRadius: 4, yRadius: 4)
        caseBorder.lineWidth = 1
        caseBorder.stroke()

        let face = frame.insetBy(dx: 3, dy: 3)
        let cream = NSColor(srgbRed: 0.929, green: 0.878, blue: 0.729, alpha: 1)
        cream.setFill()
        NSBezierPath(roundedRect: face, xRadius: 3, yRadius: 3).fill()

        // Pivot en bas du cadran ; l'arc se déploie au-dessus. Le rayon
        // ne peut jamais être négatif : un cadre plus court que prévu
        // raccourcirait l'arc, pas le retournerait à travers le pivot.
        let pivot = NSPoint(x: face.midX, y: face.maxY - 7)
        let radius = max(12, face.height - 16)
        // En degrés, de part et d'autre du zénith : ±48°, soit 96° de
        // course pour l'aiguille.
        let halfSweep: CGFloat = 48

        drawScale(face: face, pivot: pivot, radius: radius,
                  halfSweep: halfSweep)

        // « VU », tamponné au centre, entre l'arc et le pivot — l'aiguille
        // passe par-dessus, comme sur le vrai cadran.
        "VU".draw(at: NSPoint(x: face.midX - 6, y: pivot.y - 13),
                  withAttributes: typography.attributes(8, color: palette.dim,
                                                        bold: true, kern: 0.6))

        // L'aiguille, lue depuis l'horloge : au repos quand rien ne
        // joue, vivante sinon.
        drawNeedle(position: clock.level, pivot: pivot, radius: radius - 1,
                   halfSweep: halfSweep, color: palette.text)

        // Moyeu de laiton, par-dessus l'aiguille.
        palette.accent.setFill()
        NSBezierPath(ovalIn: NSRect(x: pivot.x - 3, y: pivot.y - 3,
                                    width: 6, height: 6)).fill()
        palette.text.setStroke()
        let hub = NSBezierPath(ovalIn: NSRect(x: pivot.x - 3, y: pivot.y - 3,
                                              width: 6, height: 6))
        hub.lineWidth = 0.8
        hub.stroke()

        // Vis de boîtier, une par coin : le Ministère ne lésine pas sur
        // la quincaillerie.
        palette.dim.withAlphaComponent(0.6).setFill()
        for corner in [NSPoint(x: face.minX + 4, y: face.minY + 4),
                       NSPoint(x: face.maxX - 5, y: face.minY + 4)] {
            NSBezierPath(ovalIn: NSRect(x: corner.x, y: corner.y,
                                        width: 1.6, height: 1.6)).fill()
        }
    }

    // MARK: - L'arc gradué

    /// Traits de graduation, zone rouge sur le dernier cinquième, le
    /// trait de repos plus net que les autres : le zéro du Ministère,
    /// celui qu'on ne quitte jamais longtemps.
    private func drawScale(face: NSRect, pivot: NSPoint, radius: CGFloat,
                           halfSweep: CGFloat) {
        let redStart: CGFloat = 0.78

        // Fond de la zone rouge : un secteur épais.
        let sector = NSBezierPath()
        sector.move(to: pivot)
        sector.appendArc(withCenter: pivot, radius: radius,
                         startAngle: angle(for: redStart, halfSweep: halfSweep),
                         endAngle: angle(for: 1, halfSweep: halfSweep))
        sector.close()
        palette.danger.withAlphaComponent(0.55).setFill()
        sector.fill()

        palette.text.withAlphaComponent(0.85).setStroke()
        for index in 0...10 {
            let level = CGFloat(index) / 10
            let angle = angle(for: level, halfSweep: halfSweep)
            let major = index % 2 == 0
            let inner = radius - (major ? 6 : 3.5)
            let tick = NSBezierPath()
            tick.move(to: pointOnArc(pivot: pivot, radius: inner, angle: angle))
            tick.line(to: pointOnArc(pivot: pivot, radius: radius, angle: angle))
            tick.lineWidth = major ? 1.2 : 0.8
            tick.stroke()
        }

        let rest = NSBezierPath()
        rest.move(to: pointOnArc(pivot: pivot, radius: radius - 7,
                                 angle: angle(for: 0, halfSweep: halfSweep)))
        rest.line(to: pointOnArc(pivot: pivot, radius: radius + 1,
                                 angle: angle(for: 0, halfSweep: halfSweep)))
        rest.lineWidth = 1.4
        rest.stroke()
    }

    /// Une aiguille : fine, avec son contre-poids sous le pivot.
    private func drawNeedle(position: Double, pivot: NSPoint, radius: CGFloat,
                            halfSweep: CGFloat, color: NSColor) {
        let clamped = max(0, min(1, position))
        let angle = angle(for: CGFloat(clamped), halfSweep: halfSweep)
        let tip = pointOnArc(pivot: pivot, radius: radius - 1, angle: angle)
        let tail = pointOnArc(pivot: pivot, radius: 6, angle: angle + 180)

        color.setStroke()
        let needle = NSBezierPath()
        needle.move(to: tail)
        needle.line(to: tip)
        needle.lineWidth = 1.4
        needle.lineCapStyle = .round
        needle.stroke()
    }

    // MARK: - Géométrie du cadran

    /// Tout est en degrés. La vue est retournée (`isFlipped`) : dans son
    /// repère, `y` croît vers le bas, et `-90°` pointe donc vers le haut
    /// du cadran. Le repos (`level` 0) part à gauche du zénith, le
    /// maximum à droite — 96° de course en tout.
    private func angle(for level: CGFloat, halfSweep: CGFloat) -> CGFloat {
        (-90 - halfSweep) + level * halfSweep * 2
    }

    private func pointOnArc(pivot: NSPoint, radius: CGFloat, angle: CGFloat) -> NSPoint {
        let rad = angle * .pi / 180
        return NSPoint(x: pivot.x + radius * cos(rad),
                       y: pivot.y + radius * sin(rad))
    }
}
