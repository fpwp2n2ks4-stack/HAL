//
//  BrazilRenderer.swift
//  HAL
//
//  Le dessin Brazil : sépia et olive, écrans cathodiques ambre, laiton.
//  Tout sent le formulaire rempli en triplet et le conduit de climatisation
//  qui fuit au-dessus de la tête.
//

import AppKit

@MainActor

final class BrazilRenderer: ThemeRenderer {

    /// Le cadran du VU-mètre : une vue dédiée posée sur la bande son,
    /// pour que ses ~20 Hz ne redessinent qu'elle.
    var gaugeView: BrazilVUGaugeView?

    // MARK: - Fond

    func drawBackground(in view: PanelView) {
        let palette = view.theme.palette
        let radius = view.theme.geometry.cornerRadius

        palette.background.setFill()
        NSBezierPath(roundedRect: view.bounds, xRadius: radius, yRadius: radius).fill()

        palette.bezel.withAlphaComponent(0.5).setStroke()
        let border = NSBezierPath(roundedRect: view.bounds.insetBy(dx: 0.5, dy: 0.5),
                                  xRadius: radius, yRadius: radius)
        border.lineWidth = 1
        border.stroke()
    }

    // MARK: - En-tête

    func drawHeader(in view: PanelView) {
        let theme = view.theme
        let palette = theme.palette
        let padding = theme.geometry.padding

        let textX = padding + 4
        let title = "MINISTRY OF INFORMATION"
        title.draw(at: NSPoint(x: textX, y: 22),
                   withAttributes: theme.type.attributes(
                    14, color: palette.text, bold: true, kern: 0.2))

        let subtitle = "RECORDS DEPARTMENT · FORM 27B/6"
        subtitle.draw(at: NSPoint(x: textX, y: 44),
                      withAttributes: theme.type.attributes(
                        8, color: palette.dim, kern: 0.6))

        // La ligne du jour : date longue dans la langue de l'application,
        // quelques espaces, puis l'heure — l'en-tête du formulaire, tamponné
        // à la machine à écrire.
        let dayLine = [Self.localizedLongDate(from: view.snapshot.date),
                       Self.clock.string(from: view.snapshot.date)]
            .joined(separator: "      ")
        dayLine.draw(at: NSPoint(x: textX, y: 60),
                     withAttributes: theme.type.attributes(10, color: palette.text))

        drawEmblem(in: view)
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    /// La date longue localisée, première lettre capitalisée. Le formateur
    /// coûte cher à fabriquer : il est conservé d'un dessin à l'autre et
    /// refait seulement quand la langue change.
    private static var longDateLocale = Localization.current
    private static var longDate = BrazilRenderer.makeLongDate()

    private static func makeLongDate() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Localization.current)
        formatter.dateStyle = .full
        return formatter
    }

    private static func localizedLongDate(from date: Date) -> String {
        if longDateLocale != Localization.current {
            longDate = makeLongDate()
            longDateLocale = Localization.current
        }
        let raw = longDate.string(from: date)
        return String(raw.prefix(1)).uppercased() + String(raw.dropFirst())
    }

    /// L'insigne du Ministère : un disque de laiton ailé, art déco — le
    /// genre de chose qui orne un bâtiment officiel de 1940 et qui n'a
    /// jamais servi à rien.
    private func drawEmblem(in view: PanelView) {
        let palette = view.theme.palette
        var frame = view.theme.geometry.headerTipRect(in: view.bounds.width)
        frame = NSRect(x: frame.maxX - frame.width, y: frame.origin.y,
                       width: frame.width, height: frame.height)
        let center = NSPoint(x: frame.midX, y: frame.midY)

        // Ailes : trois barres effilées de chaque côté.
        palette.accent.withAlphaComponent(0.85).setFill()
        for (row, reach) in [19.0, 25.0, 19.0].enumerated() {
            let dy = CGFloat(row - 1) * 7
            let right = NSBezierPath()
            right.move(to: NSPoint(x: center.x + 8, y: center.y + dy + 1.5))
            right.line(to: NSPoint(x: center.x + reach + 8, y: center.y + dy))
            right.line(to: NSPoint(x: center.x + 8, y: center.y + dy - 1.5))
            right.close()
            right.fill()

            let left = NSBezierPath()
            left.move(to: NSPoint(x: center.x - 8, y: center.y + dy + 1.5))
            left.line(to: NSPoint(x: center.x - reach - 8, y: center.y + dy))
            left.line(to: NSPoint(x: center.x - 8, y: center.y + dy - 1.5))
            left.close()
            left.fill()
        }

        // Disque central, cerclé de brun.
        palette.accent.setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x - 9, y: center.y - 9,
                                    width: 18, height: 18)).fill()
        palette.text.setStroke()
        let ring = NSBezierPath(ovalIn: NSRect(x: center.x - 9, y: center.y - 9,
                                               width: 18, height: 18))
        ring.lineWidth = 1
        ring.stroke()

        // Le petit carré du tampon : 27B/6 tient dans un billet, pas dans
        // un insigne — un carré en trompe-l'œil suffira.
        palette.text.withAlphaComponent(0.85).setFill()
        NSBezierPath(rect: NSRect(x: center.x - 2.5, y: center.y - 2.5,
                                  width: 5, height: 5)).fill()
    }

    // MARK: - Onglets

    func drawTabs(in view: PanelView, tabRects: [PanelView.Tab: NSRect],
                  pinRect: NSRect) {
        let theme = view.theme
        let palette = theme.palette

        for (entry, rect) in tabRects {
            let active = entry == view.tab
            let path = NSBezierPath(rect: rect)

            if active {
                palette.panel.setFill()
                path.fill()
                palette.accent.withAlphaComponent(0.9).setStroke()
                path.lineWidth = 1
                path.stroke()
            } else {
                palette.panelDeep.withAlphaComponent(0.8).setFill()
                path.fill()
                palette.bezel.withAlphaComponent(0.6).setStroke()
                path.lineWidth = 1
                path.stroke()
            }

            let attrs = theme.type.attributes(
                9, color: active ? palette.text : palette.dim,
                bold: active)
            (theme.copy.tabTitles[entry] ?? "").draw(
                at: NSPoint(x: rect.minX + 8, y: rect.minY + 3),
                withAttributes: attrs)
        }

        drawPin(in: view, rect: pinRect)
    }

    private func drawPin(in view: PanelView, rect: NSRect) {
        let palette = view.theme.palette
        let path = NSBezierPath(rect: rect)

        palette.panelDeep.withAlphaComponent(0.8).setFill()
        path.fill()
        palette.bezel.withAlphaComponent(0.6).setStroke()
        path.lineWidth = 1
        path.stroke()

        let tint = view.isPinned ? palette.accent : palette.dim
        tint.setStroke()
        NSBezierPath(rect: NSRect(x: rect.midX - 0.5, y: rect.minY + 4,
                                  width: 1, height: rect.height - 8)).stroke()
        NSBezierPath(ovalIn: NSRect(x: rect.midX - 2, y: rect.minY + 3,
                                    width: 4, height: 4)).stroke()
    }

    // MARK: - Écran

    /// Écran cathodique du Ministère : face olive sombre, texte ambre,
    /// cadre beige. La barre de charge reste analogique, à l'horizontale.
    func drawScreen(in view: PanelView, spec: ScreenSpec) {
        let rect = spec.rect
        let theme = view.theme
        let palette = theme.palette
        let hot = spec.hot
        let fraction = spec.fraction
        let tint = spec.tint
        let face = palette.load(fraction)

        // Cadre beige, puis face sombre.
        let path = NSBezierPath(rect: rect)
        palette.panelDeep.withAlphaComponent(0.9).setFill()
        path.fill()
        palette.bezel.withAlphaComponent(0.7).setStroke()
        path.lineWidth = 1
        path.stroke()

        let crt = rect.insetBy(dx: 3, dy: 3)
        palette.screen.setFill()
        NSBezierPath(roundedRect: crt, xRadius: 3, yRadius: 3).fill()

        // Libellé, tamponné en ambre terne.
        let labelAttrs = theme.type.attributes(
            8, color: palette.accentSoft.withAlphaComponent(0.8), kern: 0.4)
        spec.label.draw(at: NSPoint(x: crt.minX + 6, y: crt.maxY - 13),
                        withAttributes: labelAttrs)

        // Valeur : ambre franc, rouge quand ça chauffe — le seul texte
        // qui hurle sur un écran du Ministère. La teinte de batterie
        // s'exprime dans la barre, pas ici : sur une face sombre, seul
        // l'ambre reste lisible.
        let hotColor = hot ? palette.danger : palette.accentSoft
        let valueAttrs = theme.type.attributes(
            spec.small ? 10 : 12, color: hotColor, bold: true)
        spec.value.draw(at: NSPoint(x: crt.minX + 6, y: crt.maxY - 30),
                        withAttributes: valueAttrs)

        let subAttrs = theme.type.attributes(8, color: palette.accentSoft.withAlphaComponent(0.6))
        spec.sub.draw(at: NSPoint(x: crt.minX + 6, y: crt.maxY - 42),
                      withAttributes: subAttrs)

        // Barre de charge, segmentée comme un vieux voltmètre.
        let segments = 14
        let barX = crt.minX + 6
        let barY = crt.minY + 7
        let barW = crt.width - 12
        let segGap: CGFloat = 2
        let segW = (barW - CGFloat(segments - 1) * segGap) / CGFloat(segments)
        let lit = Int((max(0, min(1, fraction)) * Double(segments)).rounded(.up))
        for index in 0..<segments {
            let seg = NSRect(x: barX + CGFloat(index) * (segW + segGap), y: barY,
                             width: segW, height: 3)
            let color: NSColor
            if index < lit {
                color = hot ? palette.danger : (tint ?? face)
            } else {
                color = palette.accentSoft.withAlphaComponent(0.15)
            }
            color.setFill()
            NSBezierPath(rect: seg).fill()
        }
    }

    // MARK: - Alertes

    func drawAlert(in view: PanelView, spec: AlertSpec) {
        let rect = spec.rect
        let kind = spec.kind
        let visible = spec.visible
        let theme = view.theme
        let palette = theme.palette
        let tint: NSColor = kind == .cpu ? palette.danger : palette.warning

        palette.panel.withAlphaComponent(0.95).setFill()
        NSBezierPath(rect: rect).fill()

        tint.withAlphaComponent(visible ? 0.9 : 0.4).setStroke()
        let border = NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()

        let message = kind == .cpu
            ? theme.copy.alertCPUMessage
            : theme.copy.alertMemoryMessage
        let text = loc(message)
        let attrs = theme.type.attributes(
            9, color: visible ? tint : palette.dim, bold: true)
        let size = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: (view.bounds.width - size.width) / 2,
                              y: rect.minY + 6), withAttributes: attrs)
    }

    // MARK: - Scanlines

    func drawScanlines(in view: PanelView) {
        // Le papier du Ministère est assez épais : pas de trame.
    }

    // MARK: - Ligne de processus

    func drawProcessAction(in view: PanelView, spec: ProcessActionSpec) {
        let rowRect = spec.rowRect
        let buttonRect = spec.buttonRect
        let title = spec.title
        let enabled = spec.enabled
        let hovered = spec.hovered
        let pending = spec.pending
        let theme = view.theme
        let palette = theme.palette

        if let pending {
            let elapsed = Date().timeIntervalSince(pending.since)
            if Int(elapsed * 2) % 2 == 0 {
                let attrs = theme.type.attributes(8, color: palette.dim)
                pending.text.draw(at: NSPoint(x: buttonRect.minX, y: buttonRect.minY + 3),
                                  withAttributes: attrs)
            }
            view.needsDisplay = true
            return
        }

        if hovered, enabled {
            palette.hover.setFill()
            NSBezierPath(rect: rowRect).fill()
        }

        let path = NSBezierPath(rect: buttonRect)
        palette.panelDeep.withAlphaComponent(0.8).setFill()
        path.fill()
        let tint = enabled ? palette.accent : palette.dim
        tint.withAlphaComponent(enabled ? 0.7 : 0.4).setStroke()
        path.lineWidth = 1
        path.stroke()

        let attrs = theme.type.attributes(
            8, color: enabled ? palette.text : palette.dim, bold: true)
        let width = title.size(withAttributes: attrs).width
        title.draw(at: NSPoint(x: buttonRect.midX - width / 2,
                               y: buttonRect.minY + 3), withAttributes: attrs)
    }
}
