//
//  NotificationManager.swift
//  HAL
//
//  Notifications système déclenchées au franchissement des seuils réglables
//  (voir `AppPreferences`). Un seul envoi par franchissement (front montant)
//  et un cooldown par métrique, pour ne pas spammer une machine qui reste
//  au-delà du seuil.
//

import Foundation
import UserNotifications

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {

    static let shared = NotificationManager()

    /// Délai entre deux notifications de la même métrique (anti-spam).
    private let cooldown: TimeInterval = 300

    private var lastSent: [String: Date] = [:]
    private let lock = NSLock()

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    /// Demande l'autorisation d'envoyer des notifications (invite système
    /// la première fois ; un refus est définitif, macOS ne redemande pas).
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, error in
            if let error {
                Logger.warning("Notifications: erreur d'autorisation (\(error))", category: .display)
            } else if !granted {
                Logger.info("Notifications: autorisation refusée par l'utilisateur", category: .display)
            }
        }
    }

    /// À appeler à chaque nouveau snapshot. `old` sert à ne détecter que les
    /// franchissements (front montant), comme les alertes du cockpit.
    func evaluate(old: Snapshot?, new: Snapshot) {
        guard AppPreferences.notificationsEnabled else { return }

        var alerts: [(identifier: String, title: String, body: String)] = []

        if new.cpu.total >= AppPreferences.cpuCritical,
           (old?.cpu.total ?? 0) < AppPreferences.cpuCritical {
            alerts.append(("hal.alert.cpu",
                           loc("CPU alert"),
                           String(format: loc("CPU usage at %.0f%%"), new.cpu.total)))
        }

        if new.memory.fraction >= AppPreferences.memoryCritical,
           (old?.memory.fraction ?? 0) < AppPreferences.memoryCritical {
            alerts.append(("hal.alert.memory",
                           loc("Memory alert"),
                           String(format: loc("Memory usage at %.0f%%"), new.memory.fraction * 100)))
        }

        if new.disk.isPresent,
           new.disk.fraction >= AppPreferences.diskCritical,
           (old?.disk.fraction ?? 0) < AppPreferences.diskCritical {
            alerts.append(("hal.alert.disk",
                           loc("Disk almost full"),
                           String(format: loc("Disk usage at %.0f%%"), new.disk.fraction * 100)))
        }

        if let peak = new.temperature.socPeak,
           peak >= AppPreferences.temperatureHot,
           (old?.temperature.socPeak ?? 0) < AppPreferences.temperatureHot {
            alerts.append(("hal.alert.temperature",
                           loc("Temperature high"),
                           String(format: loc("SoC temperature at %.0f °C"), peak)))
        }

        if new.battery.isPresent,
           ThemePalette.isBatteryLow(new.battery.level),
           !ThemePalette.isBatteryLow(old?.battery.level ?? 101) {
            alerts.append(("hal.alert.battery",
                           loc("Battery low"),
                           String(format: loc("Battery at %d%%"), new.battery.level)))
        }

        for alert in alerts {
            send(identifier: alert.identifier, title: alert.title, body: alert.body)
        }
    }

    /// Poste la notification, sauf si la même métrique a déjà notifié il y a
    /// moins de `cooldown` secondes. L'identifiant fixe remplace la
    /// notification précédente au lieu d'en empiler une nouvelle.
    private func send(identifier: String, title: String, body: String) {
        lock.withLock {
            if let last = lastSent[identifier], Date().timeIntervalSince(last) < cooldown {
                return
            }
            lastSent[identifier] = Date()
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                Logger.warning("Notification \(identifier) non envoyée (\(error))", category: .display)
            }
        }
    }

    /// Affiche la notification même si l'app est au premier plan (elle ne
    /// l'est presque jamais : c'est un agent de barre de menus).
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
