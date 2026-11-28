//
//  StatusItemView.swift
//  HAL
//
//  La base des vues de barre de menus : le thème fournit le dessin, le
//  noyau fournit le relevé et la métrique choisie. Un fichier propre
//  pour une classe que chaque vaisseau dérange.
//

import AppKit

// MARK: - Vue d'état commune

/// Base des vues de barre de menus. Une seule mécanique : le thème fournit
/// le dessin, le noyau fournit le relevé et la métrique choisie.
class StatusItemView: NSView {

    let theme: ThemeDefinition

    var snapshot: Snapshot {
        didSet {
            snapshotDidChange()
            needsDisplay = true
        }
    }

    init(theme: ThemeDefinition, snapshot: Snapshot) {
        self.theme = theme
        self.snapshot = snapshot
        super.init(frame: NSRect(x: 0, y: 0, width: 96, height: 18))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) n'est pas supporté") }

    override var isFlipped: Bool { false }
    override var isOpaque: Bool { false }

    /// La métrique affichée, commune à tous les thèmes : le choix manuel, ou
    /// le profil contextuel (batterie/secteur) si activé.
    var metric: SystemMetric { SystemMetric.effective(for: snapshot) }
    var fraction: Double { metric.fraction(snapshot) }

    /// Faux quand seul l'insigne doit apparaître — l'îlot au repos, par
    /// exemple. Les renderers dessinent `readout` : une valeur vide s'efface
    /// d'elle-même, sans qu'aucun thème ait à connaître ce mode.
    var showsReadout = true {
        didSet { needsDisplay = true }
    }

    var readout: String { showsReadout ? metric.readout(snapshot) : "" }
    var isCritical: Bool { metric.isCritical(snapshot) }

    /// Couleur du relevé, commune à tous les thèmes (le standard de Brazil)
    /// : `labelColor` s'adapte au mode clair/sombre de la barre de menus et
    /// reste lisible quel que soit le fond d'écran ; seul un état critique
    /// passe à la couleur d'alerte du thème.
    var readoutColor: NSColor {
        isCritical ? theme.palette.danger : .labelColor
    }

    /// Attributs du relevé, communs à tous les thèmes : la police monospacée
    /// système et la couleur adaptative du système, jamais la couleur du
    /// thème (un néon vert sur fond clair serait illisible).
    var readoutAttributes: [NSAttributedString.Key: Any] {
        [.font: readoutFont, .foregroundColor: readoutColor]
    }

    /// Crochet de vie : un clignement, un battement, une phase. Ne redessine
    /// pas lui-même, le `didSet` s'en charge.
    func snapshotDidChange() {}

    /// Taille de la valeur à côté de la marque, commune aux thèmes : petite,
    /// monospacée, pour que les chiffres ne dansent pas d'un relevé à
    /// l'autre. Le thème ne change que la marque, pas la donnée.
    var readoutFont: NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .semibold)
    }

    func readoutWidth(_ text: String) -> CGFloat {
        text.size(withAttributes: [.font: readoutFont]).width
    }
}
