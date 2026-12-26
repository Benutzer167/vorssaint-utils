// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Island Capture contributors
#if ISLAND_LAB
import AppKit
import SwiftUI

/// Run only the fork's capture and island services, with their own defaults.
/// No onboarding, login item, global settings migration or updater.
final class IslandLabDelegate: NSObject, NSApplicationDelegate {
    static let belowCamera = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.vorssaint.utils").isEmpty
    private var item: NSStatusItem?
    private let hotkey = QuickToolHotkey(id: 92)

    func applicationDidFinishLaunching(_ notification: Notification) {
        let defaults = UserDefaults.standard
        Defaults.register()
        var values: [String: Any] = [
            DefaultsKey.notchEnabled: true, DefaultsKey.notchHoverDelay: 0.15,
            DefaultsKey.notchOpenOnHover: true, DefaultsKey.notchHoverExpands: true,
            DefaultsKey.notchHomeModule: "captures", DefaultsKey.notchReturnHome: true,
            DefaultsKey.notchShowInCaptures: false, DefaultsKey.notchHideInCaptures: true,
            DefaultsKey.notchCaptureControls: true, DefaultsKey.notchShortcutEnabled: false,
            DefaultsKey.notchSize: "compact", DefaultsKey.notchLiquidGlassEnabled: false,
            DefaultsKey.screenshotHideVorssaintWindows: true, DefaultsKey.screenshotFreeze: true,
            DefaultsKey.notchHiddenModules: NotchModule.allCases.filter { $0 != .captures }.map(\.rawValue).joined(separator: ",")
        ]
        for feature in AppFeature.allCases { values[feature.availabilityKey] = feature == .screenshot || feature == .notch }
        defaults.setVolatileDomain(values, forName: UserDefaults.argumentDomain)
        if CommandLine.arguments.contains("--stack-check") { IslandStack.check(); exit(0) }
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item = status
        status.button?.image = NSImage(systemSymbolName: "square.stack.3d.up", accessibilityDescription: "Island Capture")
        status.button?.toolTip = "Island Capture"
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector) {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        hotkey.onPress = { IslandStack.shared.capture() }
        let registered = hotkey.sync(enabled: true, shortcut: .screenshotDefault, storageKey: DefaultsKey.screenshotShortcut)
        add(registered ? "Aufnehmen    ⌃⌥⌘4" : "Aufnehmen", #selector(capture))
        add("Stapel öffnen", #selector(reveal))
        add("Bilder öffnen …", #selector(importFiles))
        add("Beispielbilder hinzufügen", #selector(samples))
        menu.addItem(.separator())
        add("Island Capture beenden", #selector(quit))
        status.menu = menu
        NotchService.shared.syncWithPreferences()
        reveal()
    }

    @objc private func reveal() { NotchService.shared.open(.captures, pinned: true, takeFocus: false) }
    @objc private func capture() { IslandStack.shared.capture() }
    @objc private func importFiles() { IslandStack.shared.importFiles() }
    @objc private func samples() { IslandStack.shared.samples() }
    @objc private func quit() { NSApp.terminate(nil) }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if IslandStack.shared.items.contains(where: { !$0.saved }) {
            let alert = NSAlert()
            alert.messageText = "Ungesicherte Aufnahmen verwerfen?"
            alert.informativeText = "Beim Beenden wird der temporäre Stapel geleert."
            alert.addButton(withTitle: "Abbrechen")
            alert.addButton(withTitle: "Beenden")
            if alert.runModal() != .alertSecondButtonReturn { return .terminateCancel }
        }
        return .terminateNow
    }
    func applicationWillTerminate(_ notification: Notification) {
        hotkey.unregister()
        NotchService.shared.stop()
    }
}
#endif
