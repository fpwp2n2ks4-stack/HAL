//
//  Hotkeys.swift
//  HAL
//
//  Raccourcis clavier globaux : ouvrir/fermer le cockpit, passer à la
//  métrique suivante, ouvrir les préférences. L'app étant un agent de barre
//  de menus (presque jamais au premier plan), on utilise des moniteurs
//  NSEvent globaux plutôt qu'un keyEquivalent de menu.
//
//  Les raccourcis sont stockés dans UserDefaults (keyCode + flags) et
//  réenregistrables depuis le panneau de préférences : un clic sur
//  « Enregistrer » arme la capture du prochain keyDown.
//

import Foundation
import AppKit
import Carbon

/// Un raccourci global : keyCode + flags (valeurs `NSEvent.ModifierFlags`).
struct Hotkey: Equatable {
    var keyCode: UInt16
    var flags: UInt

    init(keyCode: UInt16, flags: UInt) {
        self.keyCode = keyCode
        self.flags = flags
    }

    /// Le raccourci exige au moins un modificateur (⌃ ⇧ ⌥ ⌘), sinon il
    /// volerait une touche ordinaire à toutes les autres applications.
    var hasModifier: Bool {
        flags & (NSEvent.ModifierFlags.control.rawValue
                 | NSEvent.ModifierFlags.shift.rawValue
                 | NSEvent.ModifierFlags.option.rawValue
                 | NSEvent.ModifierFlags.command.rawValue) != 0
    }

    /// Libellé lisible, ex. « ⌃⌥M ».
    var label: String {
        var parts: [String] = []
        let f = NSEvent.ModifierFlags(rawValue: flags)
        if f.contains(.control) { parts.append("⌃") }
        if f.contains(.shift) { parts.append("⇧") }
        if f.contains(.option) { parts.append("⌥") }
        if f.contains(.command) { parts.append("⌘") }
        parts.append(Self.keyName(keyCode))
        return parts.joined()
    }

    /// Nom de la touche via la layout clavier courante (UCKeyTranslate).
    static func keyName(_ keyCode: UInt16) -> String {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let rawLayout = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return "key \(keyCode)"
        }
        let cfData = unsafeBitCast(rawLayout, to: CFData.self)
        guard let bytes = CFDataGetBytePtr(cfData) else { return "key \(keyCode)" }
        let keyboardLayout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 8)
        var length = 0
        let status = UCKeyTranslate(keyboardLayout, keyCode, UInt16(kUCKeyActionDisplay),
                                    0, UInt32(LMGetKbdType()), 0,
                                    &deadKeyState, 8, &length, &chars)
        if status == noErr, length > 0 {
            return String(utf16CodeUnits: chars, count: length).uppercased()
        }
        return "key \(keyCode)"
    }
}

/// Stockage des raccourcis globaux dans UserDefaults.
enum Hotkeys {
    static let hotkeyDidChange = Notification.Name("hal.hotkeyDidChange")

    static let ids = ["toggleCockpit", "cycleMetric", "preferences"]

    /// ⌃⌥ par défaut : combinaison rarement utilisée par les autres apps.
    static let defaults: [String: Hotkey] = [
        "toggleCockpit": Hotkey(keyCode: 49, flags: 0x40000 | 0x80000), // ⌃⌥Espace
        "cycleMetric": Hotkey(keyCode: 46, flags: 0x40000 | 0x80000),   // ⌃⌥M
        "preferences": Hotkey(keyCode: 35, flags: 0x40000 | 0x80000)    // ⌃⌥P
    ]

    private static func codeKey(_ id: String) -> String { "hal.hotkey.\(id).keyCode" }
    private static func flagsKey(_ id: String) -> String { "hal.hotkey.\(id).flags" }

    static func get(_ id: String) -> Hotkey {
        if let code = UserDefaults.standard.object(forKey: codeKey(id)) as? Int,
           let flags = UserDefaults.standard.object(forKey: flagsKey(id)) as? Int {
            return Hotkey(keyCode: UInt16(code), flags: UInt(flags))
        }
        return defaults[id] ?? Hotkey(keyCode: 49, flags: 0x40000 | 0x80000)
    }

    static func set(_ id: String, _ hotkey: Hotkey) {
        UserDefaults.standard.set(Int(hotkey.keyCode), forKey: codeKey(id))
        UserDefaults.standard.set(Int(hotkey.flags), forKey: flagsKey(id))
        NotificationCenter.default.post(name: hotkeyDidChange, object: id)
    }

    static func reset(_ id: String) {
        UserDefaults.standard.removeObject(forKey: codeKey(id))
        UserDefaults.standard.removeObject(forKey: flagsKey(id))
        NotificationCenter.default.post(name: hotkeyDidChange, object: id)
    }

    /// Libellés actuels de tous les raccourcis (lecture nonisolated sûre :
    /// `UserDefaults` est thread-safe).
    static func currentLabels() -> [String: String] {
        Dictionary(uniqueKeysWithValues: ids.map { ($0, get($0).label) })
    }
}

/// Surveille les keyDown globaux et déclenche les actions enregistrées.
final class HotkeyManager: @unchecked Sendable {
    static let shared = HotkeyManager()

    private var globalMonitor: Any?
    private var localMonitor: Any?

    /// Identifiant du raccourci en cours d'enregistrement (capture du
    /// prochain keyDown reçu par la fenêtre des préférences).
    private(set) var recording: String?

    private init() {}

    func start() {
        guard globalMonitor == nil else { return }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            _ = self?.handle(event)
        }
        // Moniteur local : la fenêtre des préférences (app active) reçoit
        // ses keyDown ici, et sert à la capture « Enregistrer ».
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if let id = self.recording {
                self.recording = nil
                let flags = event.modifierFlags.rawValue
                    & NSEvent.ModifierFlags.deviceIndependentFlagsMask.rawValue
                let hotkey = Hotkey(keyCode: event.keyCode, flags: flags)
                // Sans modificateur, on refuse : le raccourci resterait
                // l'ancien, la touche seule serait volée aux autres apps.
                if hotkey.hasModifier {
                    Hotkeys.set(id, hotkey)
                } else {
                    NotificationCenter.default.post(name: Hotkeys.hotkeyDidChange, object: id)
                }
                return nil
            }
            return self.handle(event) ? nil : event
        }
    }

    func startRecording(_ id: String) { recording = id }
    func stopRecording() { recording = nil }

    @discardableResult
    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.rawValue
            & NSEvent.ModifierFlags.deviceIndependentFlagsMask.rawValue
        for id in Hotkeys.ids {
            let hotkey = Hotkeys.get(id)
            if hotkey.keyCode == event.keyCode, hotkey.flags == flags {
                DispatchQueue.main.async { Self.perform(id) }
                return true
            }
        }
        return false
    }

    /// Action d'un raccourci, exécutée sur le thread principal.
    @MainActor
    static func perform(_ id: String) {
        guard let delegate = NSApp.delegate as? AppDelegate else { return }
        switch id {
        case "toggleCockpit":
            delegate.togglePopover()
        case "cycleMetric":
            let all = SystemMetric.allCases
            let next = all[(SystemMetric.stored.rawValue + 1) % all.count]
            SystemMetric.stored = next
            delegate.statusView?.needsDisplay = true
            delegate.updateStatusItemSize()
        case "preferences":
            delegate.showPreferences()
        default:
            break
        }
    }
}
