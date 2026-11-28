//
//  PreferencesWindow.swift
//  HAL
//
//  Panneau de préférences, **habillé du thème sélectionné** : fond, texte,
//  accent et police viennent de la palette et de la typographie du thème
//  courant, et suivent un changement de thème à chaud (`.themeDidChange`).
//
//  La fenêtre se dimensionne au contenu (mesuré via une sonde sans
//  ScrollView, qui n'a pas de hauteur intrinsèque), clampée à 90 % de
//  l'écran : tout s'affiche d'un coup. Le ScrollView ne sert que si
//  l'écran est trop petit.
//
//  Les valeurs sont persistées via `AppPreferences` (UserDefaults) et
//  s'appliquent à chaud.
//

import SwiftUI
import AppKit
import ServiceManagement

/// Fenêtre de préférences, ouverte depuis le menu de l'icône ou du cran.
@MainActor
final class PreferencesWindowController {
    private var window: NSWindow?

    func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let model = PreferencesViewModel()
        let hosting = NSHostingController(rootView: PreferencesView(model: model))
        // Par défaut, le hosting controller impose à la fenêtre sa taille
        // intrinsèque — et un ScrollView n'en a pas : la fenêtre se réduirait
        // à sa barre de titre. On fixe la taille nous-mêmes.
        hosting.sizingOptions = []

        // Taille fixe généreuse, clampée à 90 % de l'écran : le contenu tient
        // sans scroll dans le cas général, le ScrollView gère le dépassement.
        let screenHeight = NSScreen.main?.visibleFrame.height ?? 800
        let height = min(720.0, screenHeight * 0.9)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: height),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = loc("Preferences…")
        window.contentViewController = hosting
        window.setContentSize(NSSize(width: 460, height: height))
        window.minSize = NSSize(width: 400, height: 260)
        window.center()
        window.isReleasedWhenClosed = false
        applyCurrentTheme(to: window)
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Recolore la fenêtre selon le thème actif (ouverture + changement de thème).
    func applyCurrentTheme() {
        guard let window else { return }
        applyCurrentTheme(to: window)
    }

    private func applyCurrentTheme(to window: NSWindow) {
        window.backgroundColor = ThemeManager.shared.current.palette.panel
    }
}

/// Miroir observable des préférences : chaque modification est écrite
/// immédiatement dans `AppPreferences` (ou appliquée à chaud).
@MainActor
final class PreferencesViewModel: ObservableObject {
    @Published var notificationsEnabled: Bool { didSet { AppPreferences.notificationsEnabled = notificationsEnabled } }
    @Published var cpuCritical: Double { didSet { AppPreferences.cpuCritical = cpuCritical } }
    @Published var memoryCriticalPct: Double { didSet { AppPreferences.memoryCritical = memoryCriticalPct / 100 } }
    @Published var diskCriticalPct: Double { didSet { AppPreferences.diskCritical = diskCriticalPct / 100 } }
    @Published var temperatureHot: Double { didSet { AppPreferences.temperatureHot = temperatureHot } }
    @Published var batteryLow: Int { didSet { AppPreferences.batteryLow = batteryLow } }
    @Published var hotLevel: Double { didSet { AppPreferences.hotLevel = hotLevel } }
    @Published var refreshInterval: Double { didSet { AppPreferences.refreshInterval = refreshInterval } }
    @Published var showPublicIP: Bool { didSet { AppPreferences.showPublicIP = showPublicIP } }
    @Published var launchAtLogin: Bool { didSet { applyLaunchAtLogin(launchAtLogin) } }
    @Published var adaptiveInterval: Bool { didSet { AppPreferences.adaptiveInterval = adaptiveInterval } }
    @Published var reduceMotion: Bool { didSet { AppPreferences.reduceMotion = reduceMotion } }
    @Published var contextualMetrics: Bool { didSet { AppPreferences.contextualMetrics = contextualMetrics } }
    @Published var metricOnBattery: Int { didSet { AppPreferences.metricOnBattery = metricOnBattery } }
    @Published var metricOnPower: Int { didSet { AppPreferences.metricOnPower = metricOnPower } }

    /// Langue de l'interface (appliquée à chaud) et épinglage du cockpit
    /// (« Garder visible »), jusqu'ici accessibles seulement depuis le menu.
    @Published var language: String { didSet { if language != oldValue { applyLanguage(language) } } }
    @Published var keepVisible: Bool { didSet { applyKeepVisible(keepVisible) } }

    /// Raccourcis affichés (id → libellé) et id en cours d'enregistrement.
    @Published var hotkeyLabels: [String: String] = Hotkeys.currentLabels()
    @Published var recordingId: String?

    /// Incrémenté à chaque changement de thème ou de langue pour forcer le
    /// re-rendu (`@State` indisponible ici : pas de plugin de macros SwiftUI
    /// avec les seuls Command Line Tools).
    @Published var themeVersion = 0

    init() {
        notificationsEnabled = AppPreferences.notificationsEnabled
        cpuCritical = AppPreferences.cpuCritical
        memoryCriticalPct = AppPreferences.memoryCritical * 100
        diskCriticalPct = AppPreferences.diskCritical * 100
        temperatureHot = AppPreferences.temperatureHot
        batteryLow = AppPreferences.batteryLow
        hotLevel = AppPreferences.hotLevel
        refreshInterval = AppPreferences.refreshInterval
        showPublicIP = AppPreferences.showPublicIP
        launchAtLogin = AppPreferences.launchAtLogin
        adaptiveInterval = AppPreferences.adaptiveInterval
        reduceMotion = AppPreferences.reduceMotion
        contextualMetrics = AppPreferences.contextualMetrics
        metricOnBattery = AppPreferences.metricOnBattery
        metricOnPower = AppPreferences.metricOnPower
        language = Localization.current
        keepVisible = (NSApp.delegate as? AppDelegate)?.cockpitView.isPinned ?? false
        NotificationCenter.default.addObserver(
            forName: Hotkeys.hotkeyDidChange, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refreshHotkeys() }
            }
    }

    func refreshHotkeys() {
        hotkeyLabels = Hotkeys.currentLabels()
    }

    private func applyLaunchAtLogin(_ enabled: Bool) {
        AppPreferences.launchAtLogin = enabled
        if enabled {
            try? SMAppService.mainApp.register()
        } else {
            try? SMAppService.mainApp.unregister()
        }
    }

    private func applyLanguage(_ code: String) {
        Localization.set(code)
        // Re-rendre cette fenêtre et rafraîchir barre de menus / cockpit / îlot.
        themeVersion += 1
        (NSApp.delegate as? AppDelegate)?.applyLanguage(code)
    }

    private func applyKeepVisible(_ pinned: Bool) {
        guard let delegate = NSApp.delegate as? AppDelegate else { return }
        guard delegate.cockpitView.isPinned != pinned else { return }
        delegate.cockpitView.isPinned = pinned
        delegate.applyPin(pinned)
    }
}

/// Vue racine : ScrollView de secours (écran petit) + fond du thème.
@MainActor
struct PreferencesView: View {
    @ObservedObject var model: PreferencesViewModel

    private var theme: ThemeDefinition { ThemeManager.shared.current }

    var body: some View {
        let palette = theme.palette
        ScrollView {
            PreferencesContent(model: model)
                .padding(12)
                // Le re-rendu (thème/langue) porte sur le contenu, pas sur le
                // ScrollView, pour ne pas casser l'état de scroll.
                .id(model.themeVersion)
        }
        .scrollContentBackground(.hidden)
        .background(Color(nsColor: palette.panel))
        .foregroundStyle(Color(nsColor: palette.text))
        .tint(Color(nsColor: palette.accent))
        .font(.custom(theme.type.regularName, size: 13))
        .frame(width: 436)
        .onReceive(NotificationCenter.default.publisher(for: .themeDidChange)) { _ in
            model.themeVersion += 1
            (NSApp.delegate as? AppDelegate)?.preferencesWindow.applyCurrentTheme()
        }
    }
}

/// Contenu du panneau : les cartes de réglages, dans le thème courant.
/// Sert aussi de sonde de mesure (sans ScrollView) pour dimensionner la fenêtre.
@MainActor
struct PreferencesContent: View {
    @ObservedObject var model: PreferencesViewModel

    private var theme: ThemeDefinition { ThemeManager.shared.current }

    var body: some View {
        let palette = theme.palette
        let type = theme.type
        return VStack(alignment: .leading, spacing: 12) {
            group(loc("General"), palette, type) {
                Picker(loc("Language"), selection: $model.language) {
                    ForEach(Localization.supported, id: \.code) { language in
                        Text(language.name).tag(language.code)
                    }
                }
                Toggle(loc("Keep visible"), isOn: $model.keepVisible)
                Toggle(loc("Launch HAL at login"), isOn: $model.launchAtLogin)
                Toggle(loc("Slow down when battery low or idle"), isOn: $model.adaptiveInterval)
                Toggle(loc("Reduce motion"), isOn: $model.reduceMotion)
                thresholdRow(loc("Refresh every"), value: $model.refreshInterval,
                             range: 1...10, step: 1, suffix: " s")
                Toggle(loc("Show public IP"), isOn: $model.showPublicIP)
            }
            group(loc("Menu bar metric"), palette, type) {
                Toggle(loc("Contextual metric (battery / power)"), isOn: $model.contextualMetrics)
                if model.contextualMetrics {
                    Picker(loc("On battery"), selection: $model.metricOnBattery) {
                        ForEach(SystemMetric.allCases, id: \.rawValue) { metric in
                            Text(theme.copy.metricLabel(metric)).tag(metric.rawValue)
                        }
                    }
                    Picker(loc("On power"), selection: $model.metricOnPower) {
                        ForEach(SystemMetric.allCases, id: \.rawValue) { metric in
                            Text(theme.copy.metricLabel(metric)).tag(metric.rawValue)
                        }
                    }
                }
            }
            group(loc("Alerts and notifications"), palette, type) {
                Toggle(loc("Enable system notifications"), isOn: $model.notificationsEnabled)
                thresholdRow(loc("CPU alert at"), value: $model.cpuCritical,
                             range: 50...100, step: 5, suffix: "%")
                thresholdRow(loc("Memory alert at"), value: $model.memoryCriticalPct,
                             range: 50...100, step: 5, suffix: "%")
                thresholdRow(loc("Disk alert at"), value: $model.diskCriticalPct,
                             range: 70...100, step: 5, suffix: "%")
                thresholdRow(loc("Temperature alert at"), value: $model.temperatureHot,
                             range: 60...100, step: 5, suffix: " °C")
                thresholdRow(loc("Highlight from"), value: $model.hotLevel,
                             range: 50...95, step: 5, suffix: "%")
                Stepper(value: $model.batteryLow, in: 5...50, step: 5) {
                    Text("\(loc("Battery low at")) \(model.batteryLow) %")
                }
            }
            group(loc("Global shortcuts"), palette, type) {
                hotkeyRow("toggleCockpit", loc("Toggle cockpit"))
                hotkeyRow("cycleMetric", loc("Next metric"))
                hotkeyRow("preferences", loc("Preferences"))
                Text(loc("Shortcuts need at least one modifier (⌃ ⇧ ⌥ ⌘)"))
                    .font(.custom(type.regularName, size: 10))
                    .foregroundStyle(Color(nsColor: palette.dim))
            }
        }
    }

    /// Une « carte » de préférences : titre en accent, contenu sur fond
    /// `panelDeep`, coins arrondis — dans les couleurs du thème.
    private func group(_ title: String, _ palette: ThemePalette, _ type: ThemeTypography,
                       @ViewBuilder content: () -> some View) -> some View {
        return VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.custom(type.boldName, size: 11))
                .foregroundStyle(Color(nsColor: palette.accentSoft))
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: palette.panelDeep))
        .cornerRadius(8)
    }

    private func thresholdRow(_ label: String, value: Binding<Double>,
                              range: ClosedRange<Double>, step: Double, suffix: String) -> some View {
        let palette = theme.palette
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label)
                Spacer()
                Text("\(value.wrappedValue, specifier: "%.0f")\(suffix)")
                    .monospacedDigit()
                    .foregroundStyle(Color(nsColor: palette.accent))
            }
            Slider(value: value, in: range, step: step)
        }
    }

    private func hotkeyRow(_ id: String, _ label: String) -> some View {
        let palette = theme.palette
        return HStack {
            Text(label)
            Spacer()
            Text(model.hotkeyLabels[id] ?? "")
                .monospaced()
                .foregroundStyle(Color(nsColor: palette.dim))
            Button(model.recordingId == id ? loc("Type shortcut…") : loc("Record")) {
                if model.recordingId == id {
                    model.recordingId = nil
                    HotkeyManager.shared.stopRecording()
                } else {
                    model.recordingId = id
                    HotkeyManager.shared.startRecording(id)
                }
            }
            Button(loc("Reset")) {
                Hotkeys.reset(id)
                model.recordingId = nil
                HotkeyManager.shared.stopRecording()
            }
            .buttonStyle(.borderless)
        }
    }
}
