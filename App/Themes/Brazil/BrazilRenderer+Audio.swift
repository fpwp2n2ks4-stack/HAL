//
//  BrazilRenderer+Audio.swift
//  HAL
//
//  La bande son du Ministère : pochette, générique du morceau, et le
//  VU-mètre analogique — la seule aiguille de la flotte. Un appareil
//  mono vintage : cadran crème, zone rouge, une aiguille unique qui
//  balaie de gauche à droite. Le Ministère ne mesure rien de réel :
//  il fait semblant, avec un prestige certain.
//

import AppKit

extension BrazilRenderer {

    func drawAudioBand(in view: PanelView, rect: NSRect) {
        let theme = view.theme
        let palette = theme.palette
        let path = NSBezierPath(rect: rect)

        palette.panel.withAlphaComponent(0.9).setFill()
        path.fill()
        palette.bezel.withAlphaComponent(0.7).setStroke()
        path.lineWidth = 1
        path.stroke()

        let playing = view.snapshot.nowPlaying
        let hasTrack = !playing.track.isEmpty

        "AUDIO".draw(
            at: NSPoint(x: rect.minX + 8, y: rect.minY + 6),
            withAttributes: theme.type.attributes(8, color: palette.dim, kern: 0.4))

        guard hasTrack else {
            // Pas de piste : l'horloge doit le savoir, sinon elle
            // continuerait à faire vibrer une aiguille invisible.
            BrazilVUClock.shared.attach(view: view, gauge: nil,
                                        hasTrack: false, playing: false)
            "—".draw(
                at: NSPoint(x: rect.minX + 8, y: rect.midY - 4),
                withAttributes: theme.type.attributes(9, color: palette.dim))
            return
        }

        let artwork = view.artworkImage()
        let artSize = rect.height - 16
        var textX = rect.minX + 8
        var textWidth = rect.width - 20

        // Le VU-mètre ferme la marche à droite : la zone dédiée passe
        // avant la pochette pour que le texte se cale sur ce qui reste.
        let vuWidth: CGFloat = 78
        let vuFrame = NSRect(x: rect.maxX - 8 - vuWidth,
                             y: rect.minY + 9,
                             width: vuWidth,
                             height: rect.height - 18)

        if let artwork {
            let frame = NSRect(x: rect.minX + 8, y: rect.midY - artSize / 2,
                               width: artSize, height: artSize)
            view.drawArtwork(artwork, in: frame,
                             border: palette.bezel.withAlphaComponent(0.8),
                             shadow: false)
            textX = frame.maxX + 10
            textWidth = vuFrame.minX - 10 - textX
        }

        let metaAttrs = theme.type.attributes(8, color: palette.text)
        let titleAttrs = theme.type.attributes(9, color: palette.text, bold: true)
        let first = view.musicAlbumLine()
        if !first.isEmpty {
            view.drawMusicLine(first, x: textX, y: rect.midY - 10,
                               width: textWidth, attributes: metaAttrs)
        }
        let second = view.musicTitleLine()
        if !second.isEmpty {
            view.drawMusicLine(second, x: textX, y: rect.midY + 1,
                               width: textWidth, attributes: titleAttrs)
        }

        // Signalétique de censure : le capteur est sourd — l'autorisation
        // qui déverrouille le son réel manque. L'aiguille vit, en
        // simulation ; la ligne dit pourquoi et où le remède se trouve.
        if BrazilVUClock.shared.muted {
            let hint = loc("Real sound muted — grant Screen & Audio Recording in System Settings")
                .uppercased(with: Locale(identifier: Localization.current))
            view.drawMusicLine(hint, x: textX, y: rect.maxY - 12,
                               width: textWidth,
                               attributes: theme.type.attributes(7, color: palette.danger))
        }

        // Le cadran vit dans sa propre vue, posée sur la bande : ses
        // ~20 Hz ne redessineront qu'elle, le reste du cockpit dort.
        mountGauge(in: view, frame: vuFrame)
    }

    // MARK: - Le cadran en vue dédiée

    /// Pose le cadran sur la bande — ou l'ajuste s'il y est déjà — et
    /// prévient l'horloge. L'horloge anime la vue dédiée, rien d'autre.
    private func mountGauge(in view: PanelView, frame: NSRect) {
        if let gauge = gaugeView, gauge.superview === view {
            gauge.frame = frame
        } else {
            // Poser une sous-vue pendant `draw` est interdit : l'ajout
            // attend le tour de runloop suivant — invisible à l'œil.
            DispatchQueue.main.async { [weak self] in
                self?.installGauge(in: view, frame: frame)
            }
        }
        BrazilVUClock.shared.attach(view: view, gauge: gaugeView,
                                    hasTrack: true,
                                    playing: view.snapshot.nowPlaying.isPlaying)
    }

    /// L'installation effective, hors dessin : le cadran survit aux
    /// changements de panneau — on le détache du vieux, on le repose.
    private func installGauge(in view: PanelView, frame: NSRect) {
        let gauge: BrazilVUGaugeView
        if let existing = gaugeView {
            gauge = existing
            gauge.removeFromSuperview()
        } else {
            gauge = BrazilVUGaugeView(frame: frame,
                                      palette: view.theme.palette,
                                      typography: view.theme.type)
            gaugeView = gauge
        }
        gauge.frame = frame
        view.addSubview(gauge)
        BrazilVUClock.shared.attach(view: view, gauge: gauge,
                                    hasTrack: true,
                                    playing: view.snapshot.nowPlaying.isPlaying)
    }
}
