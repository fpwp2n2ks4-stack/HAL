//
//  BrazilTheme.swift
//  HAL
//
//  L'identité Brazil : le Ministère de l'Information de Terry Gilliam.
//  Sépia, olive, laiton, machines à écrire et formulaires en triplet.
//  La bureaucratie rétro-futuriste, aiguilles analogiques comprises —
//  c'est le seul vaisseau de la flotte à avoir un vrai VU-mètre.
//

import AppKit

@MainActor

final class BrazilTheme: ThemeDefinition {

    let id = ThemeID.brazil
    let displayName = "Brazil"

    let palette = ThemePalette(
        background: NSColor(srgbRed: 0.690, green: 0.600, blue: 0.416, alpha: 1),
        panel: NSColor(srgbRed: 0.851, green: 0.784, blue: 0.627, alpha: 1),
        panelDeep: NSColor(srgbRed: 0.796, green: 0.722, blue: 0.561, alpha: 1),
        text: NSColor(srgbRed: 0.173, green: 0.137, blue: 0.078, alpha: 1),
        dim: NSColor(srgbRed: 0.459, green: 0.384, blue: 0.231, alpha: 1),
        accent: NSColor(srgbRed: 0.722, green: 0.522, blue: 0.180, alpha: 1),
        accentSoft: NSColor(srgbRed: 0.824, green: 0.655, blue: 0.302, alpha: 1),
        warning: NSColor(srgbRed: 0.800, green: 0.549, blue: 0.118, alpha: 1),
        danger: NSColor(srgbRed: 0.667, green: 0.196, blue: 0.110, alpha: 1),
        screen: NSColor(srgbRed: 0.176, green: 0.165, blue: 0.125, alpha: 1),
        bezel: NSColor(srgbRed: 0.545, green: 0.463, blue: 0.302, alpha: 1),
        glass: NSColor(srgbRed: 0.150, green: 0.120, blue: 0.080, alpha: 1),
        linkActive: NSColor(srgbRed: 0.722, green: 0.522, blue: 0.180, alpha: 1),
        linkIdle: NSColor(srgbRed: 0.545, green: 0.463, blue: 0.302, alpha: 1),
        linkPending: NSColor(srgbRed: 0.800, green: 0.549, blue: 0.118, alpha: 1),
        quote: NSColor(srgbRed: 0.173, green: 0.137, blue: 0.078, alpha: 1),
        hover: NSColor(srgbRed: 0.000, green: 0.000, blue: 0.000, alpha: 0.08),
        // Ambre plutôt que brun : ces teintes vivent sur les faces sombres
        // des écrans cathodiques, où le brun ne se lirait pas.
        batterySafe: NSColor(srgbRed: 0.824, green: 0.655, blue: 0.302, alpha: 1),
        accessorySafe: NSColor(srgbRed: 0.824, green: 0.655, blue: 0.302, alpha: 1),
        loadWarning: 0.72,
        loadDanger: 0.90
    )

    let type = ThemeTypography(
        regularName: "Courier",
        boldName: "Courier-Bold",
        kern: 0.2,
        glowAlpha: 0,
        glowRadius: 0
    )

    let geometry = ThemeGeometry(
        panelWidth: 470,
        // Assez haut pour que la bande son garde ses 60 px : le dashboard
        // finit à y=370, et la bande est bornée par ce qui reste sous lui.
        basePanelHeight: 442,
        padding: 16,
        contentX: 16,
        screenHeight: 58,
        screenWidthOverride: 213,
        gridGap: 10,
        dashboardStartY: 98,
        headerBottom: 94,
        tabY: 74,
        tabHeight: 16,
        tabPadX: 8,
        tabGap: 6,
        pinWidth: 16,
        pinHeight: 16,
        alertHeight: 22,
        speakerBandHeight: 60,
        cornerRadius: 6,
        headerTipSize: NSSize(width: 58, height: 58),
        headerTipTrailing: 56,
        headerTipY: 18
    )

    let copy = ThemeCopy(
        tabTitles: [
            .dashboard: "SYSTEMS",
            .processes: "PAPERWORK",
            .connections: "LINES",
            .system: "BUREAU"
        ],
        metricLabelKeys: [
            .cpu: "Processing", .gpu: "Optics", .memory: "Records",
            .network: "Lines", .disk: "Archives", .temperature: "Thermal",
            .battery: "Power"
        ],
        screenLabelKeys: [
            .cpu: "PROCESSING", .gpu: "OPTICS", .memory: "RECORDS",
            .disk: "ARCHIVES", .network: "LINES", .temperature: "THERMAL",
            .battery: "POWER", .bluetooth: "PERIPHERALS"
        ],
        whispers: [
            "We're all in it together, kid.",
            "Don't fight it son. Confess quickly!",
            "Confession is good for the soul.",
            "This is your receipt for your husband.",
            "And this is my receipt for your receipt.",
            "Suspicion breeds confidence.",
            "The paperwork is in order, Sam.",
            "Do try to fill in form 27B/6 properly, Sam.",
            "Everything is filed in triplicate, Sam.",
            "Mind the ducts, Sam. They listen."
        ],
        processQuote: "“May I see your form 27B/6, Sam?”",
        processFooterKey: "Ministry of Information",
        processPlaque: "MINISTRY OF INFORMATION · RECORDS",
        processButton: "SHRED",
        processPending: "FILING…",
        alertCPULabel: "",
        alertCPUMessage: "PROCESSING OVERLOAD",
        alertMemoryLabel: "",
        alertMemoryMessage: "RECORDS OVERFLOW",
        connectionQuote: "“All lines are monitored, Sam.”",
        connectionFooterQuote: "MINISTRY OF INFORMATION",
        connectionPlaque: "RECORDS · LINES",
        connectionNoteKey: nil,
        connectionGlosses: [
            "ESTABLISHED": "CONNECTED",
            "CLOSE_WAIT": "CLOSING",
            "SYN_SENT": "CONNECTING",
            "SYN_RECEIVED": "INCOMING",
            "LISTEN": "LISTENING",
            "TIME_WAIT": "CLOSING",
            "FIN_WAIT_1": "CLOSING",
            "FIN_WAIT_2": "CLOSING"
        ],
        pinOnKey: "Keep the Ministry open",
        pinOffKey: "Allow to close",
        keepVisibleKey: "Keep the Ministry visible",
        metricMenuKey: "Metric shown",
        quitKey: "Quit the Ministry",
        killFailureTitleKey: "Unable to end %@",
        killFailureBodyKey: "The form is incomplete, Sam.",
        farewell: "WE'RE ALL IN IT TOGETHER."
    )

    let renderer: ThemeRenderer = BrazilRenderer()
    let voice: ThemeVoice = BrazilVoice.shared

    func makeStatusItemView(snapshot: Snapshot) -> StatusItemView {
        BrazilStatusItemView(theme: self, snapshot: snapshot)
    }

    func showExitScreen(snapshot: Snapshot, then completion: @escaping () -> Void) {
        let panel = PanelView(theme: self, snapshot: snapshot)
        BrazilExitScreen.show(panel: panel, then: completion)
    }
}
