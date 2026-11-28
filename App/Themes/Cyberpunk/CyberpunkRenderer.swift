//
//  CyberpunkRenderer.swift
//  HAL
//
//  Rendu Cyberpunk, d'après la key art de Cyberpunk 2077 : fond nuit,
//  jaune signature (accent) et vert néon (accentSoft), diagonale rouge
//  en coin supérieur droit avec stries de glitch, katakana en filigrane,
//  scanlines et bande de glitch occasionnelle. Les valeurs brillent en
//  vert ; le jaune signale l'actif.
//
import AppKit

@MainActor

final class CyberpunkRenderer: ThemeRenderer {

    /// Katakana du filigrane, choisie de façon déterministe : le fond ne
    /// doit pas scintiller d'un relevé à l'autre.
    private static let kana: [Character] = Array(
        "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン0123456789<>/\\+*=#"
    )

    // MARK: - Fond
    func drawBackground(in view: PanelView) {
        let palette = view.theme.palette
        let radius = view.theme.geometry.cornerRadius
        palette.background.setFill()
        NSBezierPath(roundedRect: view.bounds, xRadius: radius, yRadius: radius).fill()

        drawKanaWatermark(in: view)
        drawKeyArtSlash(in: view)

        // Liseré néon en haut du panneau : jaune vers vert.
        let line = NSRect(x: 0, y: 0, width: view.bounds.width, height: 2)
        let gradient = NSGradient(colors: [palette.accent, palette.accentSoft])!
        gradient.draw(in: NSBezierPath(rect: line), angle: 0)

        palette.bezel.withAlphaComponent(0.8).setStroke()
        let border = NSBezierPath(roundedRect: view.bounds.insetBy(dx: 0.5, dy: 0.5),
                                  xRadius: radius, yRadius: radius)
        border.lineWidth = 1
        border.stroke()
    }

    /// Grille de katakana quasi invisible, positionnée par une formule
    /// fixe (pas de random au dessin) : l'enseigne de Night City.
    private func drawKanaWatermark(in view: PanelView) {
        let palette = view.theme.palette
        let font = NSFont(name: "Menlo-Regular", size: 10)
            ?? NSFont.monospacedSystemFont(ofSize: 10, weight: .regular)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: palette.bezel.withAlphaComponent(0.35)
        ]
        let colW: CGFloat = 26
        let rowH: CGFloat = 18
        var row = 0
        var y = view.bounds.height - 14
        while y > 8 {
            var col = 0
            var x = 8 + CGFloat(row % 2) * 13
            while x < view.bounds.width - 10 {
                let index = (row * 31 + col * 17) % Self.kana.count
                String(Self.kana[index]).draw(at: NSPoint(x: x, y: y), withAttributes: attrs)
                x += colW
                col += 1
            }
            y -= rowH
            row += 1
        }
    }

    /// Diagonale rouge de la key art Cyberpunk 2077, en coin supérieur
    /// droit (la vue est flippée : y = 0 est le haut), avec ses stries de
    /// glitch noires à positions déterministes.
    private func drawKeyArtSlash(in view: PanelView) {
        let palette = view.theme.palette
        let w = view.bounds.width
        let h = view.bounds.height

        let slash = NSBezierPath()
        slash.move(to: NSPoint(x: w * 0.62, y: 0))
        slash.line(to: NSPoint(x: w, y: 0))
        slash.line(to: NSPoint(x: w, y: h * 0.55))
        slash.close()
        palette.danger.withAlphaComponent(0.14).setFill()
        slash.fill()

        // Stries noires verticales depuis le bord haut, comme les traînées
        // de la key art — leur longueur est bornée par la diagonale pour
        // rester dans le triangle (la vue est flippée : y = 0 en haut).
        NSColor.black.withAlphaComponent(0.5).setFill()
        var x = w * 0.63
        var i = 0
        while x < w - 2 {
            let yEdge = (x - w * 0.62) / (w * 0.38) * h * 0.55
            let len = min(h * (0.06 + 0.045 * CGFloat(i % 4)), yEdge)
            if len > 2 {
                NSBezierPath(rect: NSRect(x: x, y: 0, width: 2, height: len)).fill()
            }
            x += w * 0.055
            i += 1
        }

        // Trait de coupe le long de la diagonale.
        palette.danger.withAlphaComponent(0.4).setStroke()
        let edge = NSBezierPath()
        edge.move(to: NSPoint(x: w * 0.62, y: 0))
        edge.line(to: NSPoint(x: w, y: h * 0.55))
        edge.lineWidth = 1
        edge.stroke()
    }

    // MARK: - En-tête
    func drawHeader(in view: PanelView) {
        let theme = view.theme
        let palette = theme.palette
        let padding = theme.geometry.padding

        let title = "> NIGHT CITY"
        var titleAttrs = theme.type.attributes(13, color: palette.accent, bold: true)
        if let glow = theme.type.glow(palette.accent, radius: 5) {
            titleAttrs[.shadow] = glow
        }
        title.draw(at: NSPoint(x: padding, y: 12), withAttributes: titleAttrs)

        // Version de l'enseigne, en vert néon.
        let tag = "v2.077"
        let tagAttrs = theme.type.attributes(9, color: palette.accentSoft)
        let tagSize = tag.size(withAttributes: tagAttrs)
        tag.draw(at: NSPoint(x: padding + title.size(withAttributes: titleAttrs).width + 8,
                             y: 14),
                 withAttributes: tagAttrs)
        _ = tagSize

        let clockFmt = DateFormatter()
        clockFmt.dateFormat = "EEEE d MMMM yyyy · HH:mm:ss"
        clockFmt.locale = Locale(identifier: Localization.current)
        let clock = clockFmt.string(from: view.snapshot.date)
        let clockAttrs = theme.type.attributes(10, color: palette.dim)
        let clockSize = clock.size(withAttributes: clockAttrs)
        clock.draw(at: NSPoint(x: view.bounds.width - padding - clockSize.width, y: 32),
                   withAttributes: clockAttrs)
    }

    // MARK: - Onglets
    func drawTabs(in view: PanelView, tabRects: [PanelView.Tab: NSRect],
                  pinRect: NSRect) {
        let theme = view.theme
        let palette = theme.palette

        for (entry, rect) in tabRects {
            let active = entry == view.tab
            if active {
                palette.accent.withAlphaComponent(0.14).setFill()
                NSBezierPath(rect: rect).fill()
                palette.accent.withAlphaComponent(0.9).setStroke()
                let border = NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
                border.lineWidth = 1
                border.stroke()
            } else {
                palette.panelDeep.withAlphaComponent(0.6).setFill()
                NSBezierPath(rect: rect).fill()
                palette.bezel.withAlphaComponent(0.4).setStroke()
                let border = NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
                border.lineWidth = 1
                border.stroke()
            }

            var attrs = theme.type.attributes(
                9, color: active ? palette.accent : palette.dim, bold: active)
            if active, let glow = theme.type.glow(palette.accent, radius: 3) {
                attrs[.shadow] = glow
            }
            (theme.copy.tabTitles[entry] ?? "").draw(
                at: NSPoint(x: rect.minX + 6, y: rect.minY + 3), withAttributes: attrs)
        }

        drawPin(in: view, rect: pinRect)
    }

    private func drawPin(in view: PanelView, rect: NSRect) {
        let palette = view.theme.palette
        let tint = view.isPinned ? palette.accent : palette.dim

        palette.panelDeep.withAlphaComponent(0.6).setFill()
        NSBezierPath(rect: rect).fill()
        tint.withAlphaComponent(view.isPinned ? 0.9 : 0.4).setStroke()
        let border = NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()

        tint.setFill()
        NSBezierPath(rect: NSRect(x: rect.midX - 0.5, y: rect.minY + 4,
                                  width: 1, height: rect.height - 8)).fill()
        NSBezierPath(ovalIn: NSRect(x: rect.midX - 2, y: rect.minY + 3,
                                    width: 4, height: 4)).fill()
    }

    // MARK: - Écran
    func drawScreen(in view: PanelView, spec: ScreenSpec) {
        let rect = spec.rect
        let label = spec.label
        let value = spec.value
        let sub = spec.sub
        let hot = spec.hot
        let small = spec.small
        let fraction = spec.fraction
        let tint = spec.tint
        let theme = view.theme
        let palette = theme.palette
        let cap = tint ?? palette.load(fraction)
        let accent = hot ? palette.danger : cap

        palette.screen.setFill()
        NSBezierPath(rect: rect).fill()

        palette.bezel.withAlphaComponent(0.6).setStroke()
        let border = NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()

        // Coins jaunes, comme les crochets d'une interface de netrun.
        palette.accent.withAlphaComponent(0.8).setStroke()
        let corner = NSBezierPath()
        corner.lineWidth = 1
        for (cx, cy, sx, sy) in [
            (rect.minX + 3, rect.maxY - 3, 1.0, -1.0),
            (rect.maxX - 3, rect.maxY - 3, -1.0, -1.0),
            (rect.minX + 3, rect.minY + 3, 1.0, 1.0),
            (rect.maxX - 3, rect.minY + 3, -1.0, 1.0)
        ] {
            corner.move(to: NSPoint(x: cx + 6 * sx, y: cy))
            corner.line(to: NSPoint(x: cx, y: cy))
            corner.line(to: NSPoint(x: cx, y: cy + 6 * sy))
        }
        corner.stroke()

        let labelAttrs = theme.type.attributes(9, color: palette.dim)
        label.draw(at: NSPoint(x: rect.minX + 6, y: rect.maxY - 14), withAttributes: labelAttrs)

        // La valeur brille en vert néon ; le danger reste rouge.
        let valueColor = hot ? palette.danger : palette.accentSoft
        var valueAttrs = theme.type.attributes(small ? 10 : 12, color: valueColor, bold: true)
        if let glow = theme.type.glow(valueColor, radius: 5) {
            valueAttrs[.shadow] = glow
        }
        value.draw(at: NSPoint(x: rect.minX + 6, y: rect.maxY - 33), withAttributes: valueAttrs)

        // Détail au-dessus du % (cœurs/puce, mémoire vidéo, totaux…),
        // en rouge comme les textes secondaires de l'interface 2077.
        let subAttrs = theme.type.attributes(9, color: palette.danger)
        sub.draw(at: NSPoint(x: rect.minX + 6, y: rect.maxY - 46), withAttributes: subAttrs)

        let bar = NSRect(x: rect.minX + 6, y: rect.minY + 6,
                         width: rect.width - 12, height: 2)
        palette.bezel.withAlphaComponent(0.4).setFill()
        NSBezierPath(rect: bar).fill()
        let clamped = max(0, min(1, fraction))
        if clamped > 0 {
            let filled = NSRect(x: bar.minX, y: bar.minY,
                                width: max(2, bar.width * CGFloat(clamped)),
                                height: bar.height)
            accent.setFill()
            NSBezierPath(rect: filled).fill()
        }
    }

    // MARK: - Alertes
    func drawAlert(in view: PanelView, spec: AlertSpec) {
        let rect = spec.rect
        let kind = spec.kind
        let label = spec.label
        let message = spec.message
        let visible = spec.visible
        let palette = view.theme.palette
        let tint = kind == .cpu ? palette.danger : palette.warning

        palette.screen.withAlphaComponent(0.95).setFill()
        NSBezierPath(rect: rect).fill()

        tint.withAlphaComponent(visible ? 0.9 : 0.4).setStroke()
        let border = NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()

        guard visible else { return }
        let text = label.isEmpty ? message : "\(label) \(message)"
        var attrs = view.theme.type.attributes(10, color: tint, bold: true)
        if let glow = view.theme.type.glow(tint, radius: 4) {
            attrs[.shadow] = glow
        }
        let size = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: (view.bounds.width - size.width) / 2,
                              y: rect.minY + 5),
                  withAttributes: attrs)
    }

    // MARK: - Scanlines
    func drawScanlines(in view: PanelView) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        var lineY: CGFloat = 0
        while lineY < view.bounds.height {
            NSBezierPath(rect: NSRect(x: 0, y: lineY,
                                      width: view.bounds.width, height: 1)).fill()
            lineY += 3
        }

        // Bande de glitch fugace, toutes les quelques secondes : le néon
        // clignote. Position dérivée du temps, pas de random au dessin.
        let t = Date().timeIntervalSince1970
        let phase = t.truncatingRemainder(dividingBy: 5)
        if phase < 0.25, view.bounds.height > 0 {
            let palette = view.theme.palette
            let y = CGFloat(Int(t * 13) % Int(view.bounds.height))
            palette.accent.withAlphaComponent(0.07).setFill()
            NSBezierPath(rect: NSRect(x: 0, y: y, width: view.bounds.width, height: 3)).fill()
            palette.accentSoft.withAlphaComponent(0.07).setFill()
            NSBezierPath(rect: NSRect(x: 0, y: y + 4, width: view.bounds.width, height: 2)).fill()
        }
    }

    // MARK: - Bande son
    func drawAudioBand(in view: PanelView, rect: NSRect) {
        let theme = view.theme
        let palette = theme.palette
        palette.screen.setFill()
        NSBezierPath(rect: rect).fill()
        palette.bezel.withAlphaComponent(0.6).setStroke()
        let border = NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()

        let playing = view.snapshot.nowPlaying
        let hasTrack = !playing.track.isEmpty
        "> AUDIO".draw(
            at: NSPoint(x: rect.minX + 6, y: rect.minY + 4),
            withAttributes: theme.type.attributes(8, color: palette.accent))

        if !hasTrack {
            "—".draw(
                at: NSPoint(x: rect.minX + 6, y: rect.midY - 4),
                withAttributes: theme.type.attributes(9, color: palette.dim))
            return
        }

        let artwork = view.artworkImage()
        let artSize = rect.height - 12
        var textX = rect.minX + 6
        var textWidth = rect.width - 12
        if let artwork {
            let frame = NSRect(x: rect.minX + 6, y: rect.midY - artSize / 2,
                               width: artSize, height: artSize)
            view.drawArtwork(artwork, in: frame,
                             border: palette.bezel,
                             shadow: false)
            textX = frame.maxX + 8
            textWidth = rect.maxX - 6 - textX
        }

        let metaAttrs = theme.type.attributes(8, color: palette.dim)
        var titleAttrs = theme.type.attributes(9, color: palette.accentSoft, bold: true)
        if let glow = theme.type.glow(palette.accentSoft, radius: 3) {
            titleAttrs[.shadow] = glow
        }
        let first = view.musicAlbumLine()
        if !first.isEmpty {
            view.drawMusicLine(first, x: textX, y: rect.midY - 9,
                               width: textWidth, attributes: metaAttrs)
        }
        let second = view.musicTitleLine()
        if !second.isEmpty {
            view.drawMusicLine(second, x: textX, y: rect.midY + 2,
                               width: textWidth, attributes: titleAttrs)
        }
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
            if Int(elapsed * 4) % 2 == 0 {
                var attrs = theme.type.attributes(8, color: palette.danger, bold: true)
                if let glow = theme.type.glow(palette.danger, radius: 3) {
                    attrs[.shadow] = glow
                }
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

        palette.panelDeep.withAlphaComponent(0.7).setFill()
        NSBezierPath(rect: buttonRect).fill()
        let tint = enabled ? palette.danger : palette.dim
        tint.withAlphaComponent(enabled ? 0.9 : 0.4).setStroke()
        let border = NSBezierPath(rect: buttonRect.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()

        var attrs = theme.type.attributes(8, color: enabled ? palette.danger : palette.dim, bold: true)
        if enabled, let glow = theme.type.glow(palette.danger, radius: 2) {
            attrs[.shadow] = glow
        }
        let width = title.size(withAttributes: attrs).width
        title.draw(at: NSPoint(x: buttonRect.midX - width / 2,
                               y: buttonRect.minY + 3),
                   withAttributes: attrs)
    }
}
