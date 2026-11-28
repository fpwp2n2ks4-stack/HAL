//
//  Preferences.swift
//  HAL
//
//  Réglages persistés de l'application : seuils d'alerte, notifications,
//  intervalle de rafraîchissement, affichage de l'IP publique.
//
//  Les valeurs sont lues/écrites directement dans `UserDefaults`
//  (thread-safe) : pas de cache, la valeur lue est toujours la valeur
//  courante, même après un changement fait dans le panneau de préférences.
//  Les valeurs par défaut sont les constantes historiques de l'app.
//

import Foundation
import AppKit

enum AppPreferences {

    // MARK: - Clés

    private enum Keys {
        static let cpuCritical = "hal.pref.cpuCritical"
        static let memoryCritical = "hal.pref.memoryCritical"
        static let diskCritical = "hal.pref.diskCritical"
        static let temperatureHot = "hal.pref.temperatureHot"
        static let batteryLow = "hal.pref.batteryLow"
        static let hotLevel = "hal.pref.hotLevel"
        static let notificationsEnabled = "hal.pref.notificationsEnabled"
        static let refreshInterval = "hal.pref.refreshInterval"
        static let showPublicIP = "hal.pref.showPublicIP"
        static let launchAtLogin = "hal.pref.launchAtLogin"
        static let adaptiveInterval = "hal.pref.adaptiveInterval"
        static let reduceMotion = "hal.pref.reduceMotion"
        static let contextualMetrics = "hal.pref.contextualMetrics"
        static let metricOnBattery = "hal.pref.metricOnBattery"
        static let metricOnPower = "hal.pref.metricOnPower"
    }

    // MARK: - Valeurs par défaut (constantes historiques)

    /// Seuil d'alerte CPU, en pourcents (90 % historiquement).
    static let defaultCPUCritical: Double = 90
    /// Seuil d'alerte mémoire, en fraction 0...1 (0,90 historiquement).
    static let defaultMemoryCritical: Double = 0.90
    /// Seuil d'alerte disque, en fraction 0...1 (0,95 historiquement).
    static let defaultDiskCritical: Double = 0.95
    /// Température « chaude », en °C (80 °C historiquement).
    static let defaultTemperatureHot: Double = 80
    /// Batterie « basse », en pourcents (20 %, la norme Apple).
    static let defaultBatteryLow: Int = 20
    /// Niveau à partir duquel une métrique s'affiche « chaude » (80 %).
    static let defaultHotLevel: Double = 80
    /// Intervalle de rafraîchissement des sondes, en secondes.
    static let defaultRefreshInterval: Double = 2.0

    // MARK: - Helpers

    private static func double(_ key: String, default value: Double) -> Double {
        UserDefaults.standard.object(forKey: key) as? Double ?? value
    }

    private static func setDouble(_ key: String, _ value: Double) {
        UserDefaults.standard.set(value, forKey: key)
    }

    // MARK: - Seuils d'alerte

    /// Seuil d'alerte CPU, en pourcents.
    static var cpuCritical: Double {
        get { double(Keys.cpuCritical, default: defaultCPUCritical) }
        set { setDouble(Keys.cpuCritical, newValue) }
    }

    /// Seuil d'alerte mémoire, en fraction 0...1.
    static var memoryCritical: Double {
        get { double(Keys.memoryCritical, default: defaultMemoryCritical) }
        set { setDouble(Keys.memoryCritical, newValue) }
    }

    /// Seuil d'alerte disque, en fraction 0...1.
    static var diskCritical: Double {
        get { double(Keys.diskCritical, default: defaultDiskCritical) }
        set { setDouble(Keys.diskCritical, newValue) }
    }

    /// Température « chaude » / d'alerte, en °C.
    static var temperatureHot: Double {
        get { double(Keys.temperatureHot, default: defaultTemperatureHot) }
        set { setDouble(Keys.temperatureHot, newValue) }
    }

    /// Batterie « basse », en pourcents.
    static var batteryLow: Int {
        get { UserDefaults.standard.object(forKey: Keys.batteryLow) as? Int ?? defaultBatteryLow }
        set { UserDefaults.standard.set(newValue, forKey: Keys.batteryLow) }
    }

    /// Niveau (en pourcents) à partir duquel une métrique s'affiche « chaude ».
    static var hotLevel: Double {
        get { double(Keys.hotLevel, default: defaultHotLevel) }
        set { setDouble(Keys.hotLevel, newValue) }
    }

    // MARK: - Comportement

    /// Notifications système au franchissement des seuils (oui par défaut ;
    /// macOS demande l'autorisation à la première utilisation).
    static var notificationsEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Keys.notificationsEnabled) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Keys.notificationsEnabled) }
    }

    /// Intervalle de rafraîchissement des sondes, en secondes.
    static var refreshInterval: Double {
        get { double(Keys.refreshInterval, default: defaultRefreshInterval) }
        set { setDouble(Keys.refreshInterval, newValue) }
    }

    /// Afficher l'IP publique (appel externe à une API, mis en cache 5 min) :
    /// désactivé par défaut, par confidentialité.
    static var showPublicIP: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.showPublicIP) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.showPublicIP) }
    }

    // MARK: - Démarrage, rythme, accessibilité, profils

    /// Ouvrir HAL à l'ouverture de session (`SMAppService.mainApp`).
    static var launchAtLogin: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.launchAtLogin) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.launchAtLogin) }
    }

    /// Ralentir automatiquement le sondage si la batterie est faible (et sur
    /// batterie) ou si aucune métrique ne bouge depuis plusieurs ticks.
    static var adaptiveInterval: Bool {
        get { UserDefaults.standard.object(forKey: Keys.adaptiveInterval) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Keys.adaptiveInterval) }
    }

    /// Forcer la réduction des animations, en plus du réglage système
    /// « Réduire les animations ».
    static var reduceMotion: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.reduceMotion) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.reduceMotion) }
    }

    /// Métrique de la barre de menus contextuelle : différente sur batterie
    /// et sur secteur (voir `metricOnBattery` / `metricOnPower`).
    static var contextualMetrics: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.contextualMetrics) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.contextualMetrics) }
    }

    /// Métrique affichée quand le Mac est sur batterie (défaut : batterie).
    static var metricOnBattery: Int {
        get { UserDefaults.standard.object(forKey: Keys.metricOnBattery) as? Int ?? SystemMetric.battery.rawValue }
        set { UserDefaults.standard.set(newValue, forKey: Keys.metricOnBattery) }
    }

    /// Métrique affichée quand le Mac est sur secteur (défaut : CPU).
    static var metricOnPower: Int {
        get { UserDefaults.standard.object(forKey: Keys.metricOnPower) as? Int ?? SystemMetric.cpu.rawValue }
        set { UserDefaults.standard.set(newValue, forKey: Keys.metricOnPower) }
    }
}

/// Réduction des animations : le réglage système « Réduire les animations »
/// ou la préférence HAL forcée (les deux s'additionnent).
enum Motion {
    static var reduced: Bool {
        AppPreferences.reduceMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Durée effective d'une animation : 0 si les animations sont réduites.
    static func duration(_ value: TimeInterval) -> TimeInterval {
        reduced ? 0 : value
    }
}
