//
//  CyberpunkExitScreen.swift
//  HAL
//
//  Déconnexion de Night City. Au quit, le cockpit figé sur son dernier
//  relevé se déchire en glitch : tranches horizontales décalées,
//  fantômes magenta/cyan (aberration chromatique), de plus en plus fort.
//  Puis le noir, « SIGNAL LOST » qui clignote, et le noir absolu — le
//  processus sort.
//

import AppKit

final class CyberpunkGlitchView: NSView {

    /// Cockpit figé, rendu une fois pour toutes.
    private let cockpit: NSImage
    private let cockpitRect: NSRect
    private let imageSize: NSSize

    private let theme: ThemeDefinition

    private var start: Date?
    private var animationTask: Task<Void, Never>?

    // Durées des deux actes, en secondes.
    private static let glitchDuration: TimeInterval = 2.4
    private static let signalLostDuration: TimeInterval = 1.6
    private static let totalDuration: TimeInterval =
        glitchDuration + signalLostDuration

    /// Hauteur d'une tranche de glitch, en points de l'image.
    private static let stripHeight: CGFloat = 7

    override var isOpaque: Bool { true }
    override var isFlipped: Bool { true }

    init(frame frameRect: NSRect, panel: PanelView) {
        let margin: CGFloat = 90
        let panelHeight = panel.panelHeight
        let panelWidth = panel.panelWidth
        let scale = min((frameRect.height - margin * 2) / panelHeight,
                        (frameRect.width - margin * 2) / panelWidth)
        let size = NSSize(width: panelWidth * scale,
                          height: panelHeight * scale)
        let origin = NSPoint(x: (frameRect.width - size.width) / 2,
                             y: (frameRect.height - size.height) / 2)

        cockpit = Self.render(panel: panel)
        imageSize = panel.bounds.size
        cockpitRect = NSRect(origin: origin, size: size)
        theme = panel.theme
        super.init(frame: frameRect)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) n'est pas supporté") }

    // MARK: - Rendu du cockpit

    /// Rend le panneau dans une image, à la définition de l'écran.
    private static func render(panel: PanelView) -> NSImage {
        let backing = NSScreen.main?.backingScaleFactor ?? 2
        let pointSize = panel.bounds.size
        let pixelSize = NSSize(width: pointSize.width * backing,
                               height: pointSize.height * backing)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(pixelSize.width),
            pixelsHigh: Int(pixelSize.height),
            bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        ) else {
            return NSImage(size: pointSize)
        }
        rep.size = pointSize
        panel.cacheDisplay(in: panel.bounds, to: rep)
        let image = NSImage(size: pointSize)
        image.addRepresentation(rep)
        return image
    }

    // MARK: - Déroulé

    /// Lance la séquence, puis appelle `completion` pour quitter.
    func start(onCompletion completion: @escaping () -> Void) {
        start = Date()

        animationTask = Task { @MainActor in
            let tickNanoseconds = UInt64((1.0 / 30.0) * 1_000_000_000)

            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(start ?? Date())
                if elapsed >= Self.totalDuration {
                    break
                }
                needsDisplay = true
                try? await Task.sleep(nanoseconds: tickNanoseconds)
            }

            // Final frame
            needsDisplay = true

            try? await Task.sleep(nanoseconds: UInt64((Self.totalDuration + 0.4) * 1_000_000_000))
            completion()
        }
    }

    func stop() {
        animationTask?.cancel()
        animationTask = nil
    }

    // MARK: - Dessin

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()

        let elapsed = Date().timeIntervalSince(start ?? Date())

        if elapsed < Self.glitchDuration {
            drawGlitch(progress: elapsed / Self.glitchDuration)
        } else {
            // Le signal est perdu : noir total, puis le message.
            let messageProgress = (elapsed - Self.glitchDuration) / Self.signalLostDuration
            if messageProgress > 0 {
                drawSignalLost(progress: min(1, messageProgress))
            }
        }

        drawScanlines()
    }

    /// Le cockpit en tranches horizontales de plus en plus décalées,
    /// avec des fantômes magenta et cyan (aberration chromatique).
    private func drawGlitch(progress: Double) {
        let palette = theme.palette
        let scale = cockpitRect.width / imageSize.width
        let stripCount = Int(ceil(imageSize.height / Self.stripHeight))
        let maxShift = 3 + 26 * progress * progress

        for strip in 0..<stripCount {
            let srcY = CGFloat(strip) * Self.stripHeight
            let src = NSRect(x: 0, y: srcY,
                             width: imageSize.width,
                             height: min(Self.stripHeight, imageSize.height - srcY))
            // L'image n'est pas flippée : son bas est le bas du cockpit.
            let dstY = cockpitRect.maxY - (srcY + src.height) * scale
            let shift = CGFloat.random(in: -maxShift...maxShift)
            let dst = NSRect(x: cockpitRect.minX + shift, y: dstY,
                             width: cockpitRect.width, height: src.height * scale)

            cockpit.draw(in: dst, from: src, operation: .sourceOver, fraction: 1)

            // Fantôme chromatique sur certaines tranches, quand le glitch
            // s'intensifie : magenta d'un côté, cyan de l'autre.
            if progress > 0.25 && Double.random(in: 0...1) < progress * 0.5 {
                let ghostShift = CGFloat.random(in: 4...14) * (Bool.random() ? 1 : -1)
                let ghost = NSRect(x: dst.minX + ghostShift, y: dstY,
                                   width: dst.width, height: dst.height)
                cockpit.draw(in: ghost, from: src, operation: .sourceOver, fraction: 0.55)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current?.compositingOperation = .multiply
                let tint = Bool.random() ? palette.accent : palette.accentSoft
                tint.withAlphaComponent(0.75).setFill()
                NSBezierPath(rect: ghost).fill()
                NSGraphicsContext.restoreGraphicsState()
            }
        }

        // Liseré de glitch qui traverse l'écran, de plus en plus épais.
        if progress > 0.3 {
            let y = CGFloat.random(in: cockpitRect.minY...cockpitRect.maxY)
            palette.accentSoft.withAlphaComponent(0.25 * progress).setFill()
            NSBezierPath(rect: NSRect(x: 0, y: y, width: bounds.width,
                                      height: 1 + 5 * progress)).fill()
        }
    }

    /// « SIGNAL LOST », dessiné trois fois décalé (magenta, cyan, blanc)
    /// comme un signal qui se dégrade, puis qui s'éteint.
    private func drawSignalLost(progress: Double) {
        let palette = theme.palette
        let font = NSFont(name: "Menlo-Bold", size: 64)
            ?? NSFont.monospacedSystemFont(ofSize: 64, weight: .bold)
        let text = "SIGNAL LOST"
        let jitter = max(0, 6 - 6 * progress)

        let baseAttrs: [NSAttributedString.Key: Any] = [.font: font, .kern: 8]
        let size = text.size(withAttributes: baseAttrs)
        let origin = NSPoint(x: (bounds.width - size.width) / 2,
                             y: (bounds.height - font.pointSize) / 2)

        // Apparition progressive, puis extinction dans les dernières frames.
        let alpha = progress < 0.15
            ? progress / 0.15
            : (progress > 0.85 ? max(0, (1 - progress) / 0.15) : 1)

        for (tint, dx) in [(palette.accent, jitter), (palette.accentSoft, -jitter)] {
            var attrs = baseAttrs
            attrs[.foregroundColor] = tint.withAlphaComponent(alpha * 0.7)
            text.draw(at: NSPoint(x: origin.x + dx + CGFloat.random(in: -1...1),
                                  y: origin.y), withAttributes: attrs)
        }

        var attrs = baseAttrs
        attrs[.foregroundColor] = NSColor.white.withAlphaComponent(alpha)
        if let glow = theme.type.glow(.white, radius: 14) {
            attrs[.shadow] = glow
        }
        text.draw(at: origin, withAttributes: attrs)
    }

    /// Scanlines : le glitch passe aussi par le tube.
    private func drawScanlines() {
        NSColor.black.withAlphaComponent(0.25).setFill()
        var scanlineY: CGFloat = 0
        while scanlineY < bounds.height {
            NSBezierPath(rect: NSRect(x: 0, y: scanlineY,
                                      width: bounds.width, height: 1)).fill()
            scanlineY += 3
        }
    }
}

enum CyberpunkExitScreen {

    /// Affiche le panneau fourni, le fait glitcher, puis termine l'app.
    @MainActor static func show(panel: PanelView, then completion: @escaping () -> Void) {
        guard let screen = NSScreen.main else {
            completion()
            return
        }
        CyberpunkVoice.shared.say(panel.theme.copy.spokenFarewell)

        let window = NSWindow(contentRect: screen.frame,
                              styleMask: [.borderless],
                              backing: .buffered,
                              defer: false)
        window.isOpaque = true
        window.backgroundColor = .black
        window.level = .screenSaver
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = CyberpunkGlitchView(frame: NSRect(origin: .zero, size: screen.frame.size),
                                       panel: panel)
        window.contentView = view
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)

        view.start(onCompletion: {
            window.orderOut(nil)
            window.close()
            completion()
        })
    }
}
