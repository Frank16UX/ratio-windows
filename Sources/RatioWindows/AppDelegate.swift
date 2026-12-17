import AppKit
import Carbon.HIToolbox
import RatioCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let locker = RatioLocker()
    private lazy var controller = WindowController(locker: locker)
    private var hotKeys: HotKeys!

    /// Every shortcut uses Control + Option + Shift, so it stays clear of Rectangle's
    /// defaults (Control + Option, and Control + Option + Command for displays).
    private static let mods = controlKey | optionKey | shiftKey
    private static let menuMods: NSEvent.ModifierFlags = [.control, .option, .shift]

    /// One per preset, in order: ⌃⌥⇧ 1 to 7.
    private static let ratioKeys = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7]
    private static let ratioMenuKeys = ["1", "2", "3", "4", "5", "6", "7"]

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "aspectratio", accessibilityDescription: "Ratio Windows")
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu

        registerShortcuts()

        // Ask for Accessibility access on first launch. macOS shows its own dialog.
        _ = AX.isTrusted(prompt: true)
    }

    private func registerShortcuts() {
        hotKeys = HotKeys()
        for (ratio, key) in zip(AspectRatio.presets, Self.ratioKeys) {
            hotKeys.register("Fit \(ratio.label)", .init(keyCode: key, modifiers: Self.mods)) { [weak self] in
                self?.controller.fit(ratio)
            }
        }
        hotKeys.register("Unlock", .init(keyCode: kVK_ANSI_0, modifiers: Self.mods)) { [weak self] in
            self?.controller.unlockFrontmost()
        }
        hotKeys.register("Left", .init(keyCode: kVK_LeftArrow, modifiers: Self.mods)) { [weak self] in
            self?.controller.place(.left)
        }
        hotKeys.register("Right", .init(keyCode: kVK_RightArrow, modifiers: Self.mods)) { [weak self] in
            self?.controller.place(.right)
        }
        hotKeys.register("Center", .init(keyCode: kVK_ANSI_C, modifiers: Self.mods)) { [weak self] in
            self?.controller.place(.center)
        }
        hotKeys.register("Next Display", .init(keyCode: kVK_ANSI_N, modifiers: Self.mods)) { [weak self] in
            self?.controller.moveToNextDisplay()
        }
    }

    // MARK: Menu

    /// Rebuilt each time it opens, so it always describes the window you are about to change.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        guard AX.isTrusted(prompt: false) else {
            menu.addItem(.disabled("Ratio Windows needs Accessibility access"))
            menu.addItem(ActionItem("Open Accessibility Settings…") { AX.openAccessibilitySettings() })
            menu.addItem(.separator())
            menu.addItem(ActionItem("Quit Ratio Windows", key: "q", mods: .command) { NSApp.terminate(nil) })
            return
        }

        let front = controller.frontmostLock()
        if let front {
            var line = front.window.appName
            if let title = front.window.title, !title.isEmpty { line += " · \(title.prefix(40))" }
            menu.addItem(.disabled(line))
            menu.addItem(.disabled(front.ratio.map { "Locked to \($0.label)" } ?? "Not locked"))
        } else {
            menu.addItem(.disabled("No window in front"))
        }
        menu.addItem(.separator())

        for (ratio, key) in zip(AspectRatio.presets, Self.ratioMenuKeys) {
            let item = ActionItem("Fit to \(ratio.label)", key: key, mods: Self.menuMods) { [weak self] in
                self?.controller.fit(ratio)
            }
            item.state = front?.ratio == ratio ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(ActionItem("Unlock Window", key: "0", mods: Self.menuMods) { [weak self] in
            self?.controller.unlockFrontmost()
        })
        menu.addItem(.separator())

        menu.addItem(ActionItem("Left", key: Self.arrow(NSLeftArrowFunctionKey), mods: Self.menuMods) { [weak self] in
            self?.controller.place(.left)
        })
        menu.addItem(ActionItem("Center", key: "c", mods: Self.menuMods) { [weak self] in
            self?.controller.place(.center)
        })
        menu.addItem(ActionItem("Right", key: Self.arrow(NSRightArrowFunctionKey), mods: Self.menuMods) { [weak self] in
            self?.controller.place(.right)
        })
        menu.addItem(ActionItem("Next Display", key: "n", mods: Self.menuMods) { [weak self] in
            self?.controller.moveToNextDisplay()
        })
        menu.addItem(.separator())

        let keep = ActionItem("Keep Ratio When I Resize") { [weak self] in
            guard let self else { return }
            self.locker.isEnabled.toggle()
        }
        keep.state = locker.isEnabled ? .on : .off
        menu.addItem(keep)

        let count = locker.entries.count
        let unlockAll = ActionItem(count == 0 ? "No Locked Windows" : "Unlock All (\(count) locked)") { [weak self] in
            self?.locker.unlockAll()
        }
        unlockAll.isEnabled = count > 0
        menu.addItem(unlockAll)

        let login = ActionItem("Open at Login") { Self.toggleLaunchAtLogin() }
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        if !hotKeys.failed.isEmpty {
            menu.addItem(.separator())
            menu.addItem(.disabled("Shortcuts taken by another app: \(hotKeys.failed.joined(separator: ", "))"))
        }

        menu.addItem(.separator())
        menu.addItem(ActionItem("Quit Ratio Windows", key: "q", mods: .command) { NSApp.terminate(nil) })
    }

    private static func arrow(_ key: Int) -> String {
        guard let scalar = UnicodeScalar(key) else { return "" }
        return String(Character(scalar))
    }

    private static func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("RatioWindows: could not change Open at Login: %@", error.localizedDescription)
        }
    }
}

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, key: String = "", mods: NSEvent.ModifierFlags = [], handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
        keyEquivalentModifierMask = mods
    }

    required init(coder: NSCoder) {
        fatalError("Not used")
    }

    @objc private func fire() {
        handler()
    }
}

extension NSMenuItem {
    static func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}
