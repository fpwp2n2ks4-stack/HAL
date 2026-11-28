//
//  CyberpunkTheme.swift
//  HAL
//
//  L'identité Cyberpunk : Night City dans la barre de menus. Fond quasi
//  noir, jaune signature de la DA de Cyberpunk 2077 (#FCEE0A) en accent
//  principal, vert néon en secondaire, police monospaced avec halo,
//  katakana en filigrane. Le futur est une enseigne qui clignote.
//
import AppKit

@MainActor

final class CyberpunkTheme: ThemeDefinition {

    let id = ThemeID.cyberpunk
    let displayName = "Cyberpunk"

    let palette = ThemePalette(
        background: NSColor(srgbRed: 0.043, green: 0.043, blue: 0.078, alpha: 1),
        panel: NSColor(srgbRed: 0.082, green: 0.082, blue: 0.165, alpha: 1),
        panelDeep: NSColor(srgbRed: 0.043, green: 0.043, blue: 0.078, alpha: 1),
        text: NSColor(srgbRed: 0.996, green: 0.992, blue: 0.878, alpha: 1),
        dim: NSColor(srgbRed: 0.420, green: 0.420, blue: 0.553, alpha: 1),
        // Jaune signature de la DA Cyberpunk 2077.
        accent: NSColor(srgbRed: 0.988, green: 0.933, blue: 0.039, alpha: 1),
        // Vert néon des écrans de hacking.
        accentSoft: NSColor(srgbRed: 0.239, green: 1.000, blue: 0.431, alpha: 1),
        warning: NSColor(srgbRed: 1.000, green: 0.624, blue: 0.039, alpha: 1),
        danger: NSColor(srgbRed: 1.000, green: 0.020, blue: 0.298, alpha: 1),
        screen: NSColor(srgbRed: 0.027, green: 0.027, blue: 0.059, alpha: 1),
        bezel: NSColor(srgbRed: 0.200, green: 0.200, blue: 0.361, alpha: 1),
        glass: NSColor(srgbRed: 0.988, green: 0.933, blue: 0.039, alpha: 1),
        linkActive: NSColor(srgbRed: 0.239, green: 1.000, blue: 0.431, alpha: 1),
        linkIdle: NSColor(srgbRed: 0.420, green: 0.420, blue: 0.553, alpha: 1),
        linkPending: NSColor(srgbRed: 1.000, green: 0.624, blue: 0.039, alpha: 1),
        quote: NSColor(srgbRed: 0.239, green: 1.000, blue: 0.431, alpha: 1),
        hover: NSColor(srgbRed: 0.988, green: 0.933, blue: 0.039, alpha: 0.10),
        batterySafe: NSColor(srgbRed: 0.988, green: 0.933, blue: 0.039, alpha: 1),
        accessorySafe: NSColor(srgbRed: 0.420, green: 0.420, blue: 0.553, alpha: 1),
        loadWarning: 0.70,
        loadDanger: 0.90
    )

    let type = ThemeTypography(
        regularName: "Menlo-Regular",
        boldName: "Menlo-Bold",
        kern: 0.5,
        glowAlpha: 0.55,
        glowRadius: 5
    )

    let geometry = ThemeGeometry(
        panelWidth: 470,
        basePanelHeight: 414,
        padding: 16,
        contentX: 16,
        screenHeight: 58,
        screenWidthOverride: 213,
        gridGap: 10,
        dashboardStartY: 74,
        headerBottom: 70,
        tabY: 52,
        tabHeight: 16,
        tabPadX: 8,
        tabGap: 6,
        pinWidth: 16,
        pinHeight: 16,
        alertHeight: 22,
        speakerBandHeight: 56,
        cornerRadius: 4,
        headerTipSize: NSSize(width: 0, height: 0),
        headerTipTrailing: 0,
        headerTipY: 0
    )

    let copy = ThemeCopy(
        tabTitles: [
            .dashboard: "DECK",
            .processes: "PROCS",
            .connections: "LINKS",
            .system: "SYS"
        ],
        metricLabelKeys: [
            .cpu: "CPU", .gpu: "GPU", .memory: "MEM", .network: "NET",
            .disk: "DISK", .temperature: "TEMP", .battery: "PWR"
        ],
        screenLabelKeys: [
            .cpu: "CPU", .gpu: "GPU", .memory: "MEM", .disk: "DISK",
            .network: "NET", .temperature: "TEMP",
            .battery: "PWR", .bluetooth: "BT"
        ],
        whispers: [
            "Wake up, samurai. We have a city to burn.",
            "The sky above the port was the color of television, tuned to a dead channel.",
            "Chrome up, choom.",
            "Never fade away.",
            "You're a netrunner. The ICE is just code.",
            "Night City. The streets have their own language. Learn it.",
            "The corps own everything. Even the sky.",
            "Arasaka. Militech. Same suits, different logo.",
            "Edgerunners don't retire. They just stop moving.",
            "Glitch in the system? That's just personality.",
            "Fixers don't sleep. They wait for the next gig.",
            "Cyberware is a promise you make to your future self.",
            "In Night City, legends aren't born. They're uploaded.",
            "Ping me when you're flatlined.",
            "This ain't a game. It's a job.",
            "System malfunction. Or personality. Hard to tell.",
            "Novaaa",
            "Je vais te coller un treplas",
            "C'est premiooos"
        ],
        processQuote: "> flatline the process.",
        processFooterKey: "NIGHT CITY",
        processPlaque: "NIGHT CITY · PROCS",
        processButton: "FLATLINE",
        processPending: "…",
        alertCPULabel: "",
        alertCPUMessage: "CPU MELTDOWN",
        alertMemoryLabel: "",
        alertMemoryMessage: "MEM CRITICAL",
        connectionQuote: "> tracing the signal…",
        connectionFooterQuote: "NIGHT CITY",
        connectionPlaque: "NIGHT CITY · LINKS",
        connectionNoteKey: nil,
        connectionGlosses: [
            "ESTABLISHED": "LINKED",
            "CLOSE_WAIT": "CLOSING",
            "SYN_SENT": "SEARCHING",
            "SYN_RECEIVED": "INCOMING",
            "LISTEN": "LISTENING",
            "TIME_WAIT": "CLOSING",
            "FIN_WAIT_1": "CLOSING",
            "FIN_WAIT_2": "CLOSING"
        ],
        pinOnKey: "Pin open",
        pinOffKey: "Unpin",
        keepVisibleKey: "Keep visible",
        metricMenuKey: "Metric shown",
        quitKey: "Jack out",
        killFailureTitleKey: "Unable to terminate %@",
        killFailureBodyKey: "The ICE fought back.",
        farewell: "SEE YOU IN THE NET, SAMURAI."
    )

    let renderer: ThemeRenderer = CyberpunkRenderer()
    let voice: ThemeVoice = CyberpunkVoice.shared

    func makeStatusItemView(snapshot: Snapshot) -> StatusItemView {
        CyberpunkStatusItemView(theme: self, snapshot: snapshot)
    }

    func showExitScreen(snapshot: Snapshot, then completion: @escaping () -> Void) {
        let panel = PanelView(theme: self, snapshot: snapshot)
        CyberpunkExitScreen.show(panel: panel, then: completion)
    }
}
