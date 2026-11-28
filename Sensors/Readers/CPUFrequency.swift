//
//  CPUFrequency.swift
//  HAL
//
//  Fréquence CPU courante, best-effort, dans l'ordre :
//  1. sysctl `hw.cpufrequency` — exposé **uniquement sur Intel** ; sur Apple
//     Silicon ce sysctl renvoie vide (vérifié sur M5 : seul `hw.tbfrequency`
//     existe), d'où un 0.
//  2. IOReport privé, chargé à la voluche par `dlopen` (pas de stub .tbd dans
//     le SDK, donc pas de `-framework IOReport`) : groupe « SOC Performance »,
//     channel « *freq* », lu via `IOReportSimpleGetIntegerValue` sur un delta
//     de deux échantillons. C'est la méthode de macmon/mactop, sans sudo.
//     **Supprimé par Apple en macOS 26** : sur macOS 26+ le dlopen échoue et
//     on retombe proprement sur 0.
//
//  Renvoie 0 (affiché « — ») si aucune source n'est disponible.
//

import Foundation

enum CPUFrequency {

    /// Fréquence courante en MHz via le sysctl (Intel uniquement).
    static func sysctlMHz() -> Double {
        var frequency: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        guard sysctlbyname("hw.cpufrequency", &frequency, &size, nil, 0) == 0,
              frequency > 0
        else { return 0 }
        return Double(frequency) / 1_000_000
    }

    /// Fréquence courante en MHz via IOReport (Apple Silicon, macOS <= 25).
    /// Bloquant (~1,1 s pour le delta de samples) : à appeler en tâche de fond.
    /// 0 si le framework n'existe plus (macOS 26+) ou si rien n'est lisible.
    static func ioReportMHzBlocking() -> Double {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/IOReport.framework/IOReport",
                                  RTLD_NOW | RTLD_LOCAL),
              let frequencyHz = ioReportFrequencyHz(handle: handle)
        else { return 0 }
        return frequencyHz / 1_000_000
    }

    // MARK: - IOReport (symboles résolus à la voluche)

    private static func ioReportFrequencyHz(handle: UnsafeMutableRawPointer) -> Double? {
        func sym<T>(_ name: String, _ type: T.Type) -> T? {
            guard let pointer = dlsym(handle, name) else { return nil }
            return unsafeBitCast(pointer, to: T.self)
        }

        guard let copyChannelsInGroup: @convention(c) (CFString, CFArray?, CFDictionary?, UInt64) -> CFArray? =
                sym("IOReportCopyChannelsInGroup", (@convention(c) (CFString, CFArray?, CFDictionary?, UInt64) -> CFArray?).self),
              let createSubscription: @convention(c) (UnsafeMutableRawPointer?, CFArray?, CFDictionary?, UInt64, UnsafeMutableRawPointer?) -> UnsafeRawPointer? =
                sym("IOReportCreateSubscription", (@convention(c) (UnsafeMutableRawPointer?, CFArray?, CFDictionary?, UInt64, UnsafeMutableRawPointer?) -> UnsafeRawPointer?).self),
              let disposeSubscription: @convention(c) (UnsafeRawPointer?) -> Void =
                sym("IOReportDisposeSubscription", (@convention(c) (UnsafeRawPointer?) -> Void).self),
              let createSamples: @convention(c) (CFArray, UnsafeRawPointer?, CFDictionary?) -> UnsafeRawPointer? =
                sym("IOReportCreateSamples", (@convention(c) (CFArray, UnsafeRawPointer?, CFDictionary?) -> UnsafeRawPointer?).self),
              let createSamplesDelta: @convention(c) (UnsafeRawPointer, UnsafeRawPointer, CFArray) -> UnsafeRawPointer? =
                sym("IOReportCreateSamplesDelta", (@convention(c) (UnsafeRawPointer, UnsafeRawPointer, CFArray) -> UnsafeRawPointer?).self),
              let channelGetName: @convention(c) (UnsafeRawPointer) -> CFString? =
                sym("IOReportChannelGetChannelName", (@convention(c) (UnsafeRawPointer) -> CFString?).self),
              let simpleGetInt: @convention(c) (UnsafeRawPointer, Int32, Int32, CFString?) -> Int64 =
                sym("IOReportSimpleGetIntegerValue", (@convention(c) (UnsafeRawPointer, Int32, Int32, CFString?) -> Int64).self)
        else { return nil }

        // Groupes connus pour porter une fréquence CPU (noms historiques,
        // variables selon les versions de macOS).
        for group in ["SOC Performance", "CPU Performance", "CPU Core Performance States"] {
            guard let channels = copyChannelsInGroup(group as CFString, nil, nil, 0),
                  CFArrayGetCount(channels) > 0
            else { continue }

            let groups: CFArray = [group as CFString] as CFArray
            guard let subscription = createSubscription(nil, groups, nil, 0, nil) else { continue }
            defer { disposeSubscription(subscription) }

            guard let first = createSamples(channels, subscription, nil) else { continue }
            Thread.sleep(forTimeInterval: 1.1)
            guard let second = createSamples(channels, subscription, nil),
                  let delta = createSamplesDelta(first, second, channels)
            else { continue }

            for index in 0..<CFArrayGetCount(channels) {
                guard let channel = CFArrayGetValueAtIndex(channels, index),
                      let name = channelGetName(channel),
                      (name as String).lowercased().contains("freq")
                else { continue }
                let value = simpleGetInt(delta, Int32(index), 0, nil)
                // Une fréquence CPU est au moins en MHz ; en dessous, c'est
                // un résidu ou une unité différente.
                if value > 1_000_000 {
                    return Double(value)
                }
            }
        }
        return nil
    }
}
