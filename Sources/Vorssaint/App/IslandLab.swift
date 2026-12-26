// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Island Capture contributors
#if ISLAND_LAB
import AppKit
import SwiftUI

/// Run only the fork's capture and island services, with their own defaults.
/// No onboarding, login item, global settings migration or updater.
final class IslandLabDelegate: NSObject, NSApplicationDelegate {
    private static let officialID = "com.vorssaint.utils"
    static private(set) var belowCamera = !NSRunningApplication.runningApplications(withBundleIdentifier: officialID).isEmpty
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
            DefaultsKey.notchQuickAccessLayout: NotchQuickAccessConfiguration(buttons: []).encoded,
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
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            center.addObserver(self, selector: #selector(officialAppChanged(_:)), name: name, object: nil)
        }
        NotchService.shared.syncWithPreferences()
        if CommandLine.arguments.contains("--stack-window-check") { checkWindow() }
    }

    @objc private func officialAppChanged(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier == Self.officialID else { return }
        let running = note.name == NSWorkspace.didLaunchApplicationNotification ||
            NSRunningApplication.runningApplications(withBundleIdentifier: Self.officialID)
            .contains { $0.processIdentifier != app.processIdentifier && !$0.isTerminated }
        guard running != Self.belowCamera else { return }
        Self.belowCamera = running
        NotchService.shared.syncWithPreferences()
    }

    private func checkWindow() {
        let service = NotchService.shared
        func checkIdle() {
            precondition(!service.expanded && !service.pinned)
            if Self.belowCamera { precondition(service.presentationWindow?.isVisible != true) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now()+0.6) {
            checkIdle()
            self.reveal()
            DispatchQueue.main.asyncAfter(deadline: .now()+0.6) {
                guard let panel = service.presentationWindow, panel.isVisible,
                      service.expanded, service.selected == .captures, !service.pinned else { exit(2) }
                print("Opened stack:", panel.frame, "parallel:", Self.belowCamera)
                service.collapse()
                DispatchQueue.main.asyncAfter(deadline: .now()+0.8) {
                    checkIdle()
                    print("OK: launch, explicit reveal, collapse")
                    exit(0)
                }
            }
        }
    }

    @objc private func reveal() { NotchService.shared.open(.captures) }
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
