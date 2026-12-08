import SwiftUI
import AppKit

@main
struct CliphoardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var clipboardWindow: ClipboardWindowController?
    private var clipboardMonitor: ClipboardMonitor?
    private var hotkeyManager: HotkeyManager?
    var clipboardStore: ClipboardStore?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupServices()
        setupHotkey()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(named: "MenuBarIcon")
        }

        let menu = NSMenu()

        let showItem = NSMenuItem(title: "Show Clipboard History", action: #selector(showClipboardWindow), keyEquivalent: "v")
        showItem.keyEquivalentModifierMask = [.command, .shift]
        showItem.target = self
        menu.addItem(showItem)

        menu.addItem(NSMenuItem.separator())

        let prefsItem = NSMenuItem(title: "Preferences...", action: #selector(showPreferences), keyEquivalent: ",")
        prefsItem.keyEquivalentModifierMask = [.command]
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit Cliphoard", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    private func setupServices() {
        do {
            let store = try ClipboardStore()
            clipboardStore = store
            clipboardMonitor = ClipboardMonitor(store: store)
            clipboardMonitor?.startMonitoring()
            clipboardWindow = ClipboardWindowController(store: store)
        } catch {
            print("Failed to initialize services: \(error)")
            showDatabaseFailureAlert(error: error)
        }
    }

    private func showDatabaseFailureAlert(error: Error) {
        let alert = NSAlert()
        alert.messageText = "Failed to Initialize Database"
        alert.informativeText = "Cliphoard couldn't create or open its database. Clipboard history will not be saved.\n\nError: \(error.localizedDescription)"
        alert.alertStyle = .critical
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Continue Anyway")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            NSApplication.shared.terminate(nil)
        }
    }

    private func setupHotkey() {
        hotkeyManager = HotkeyManager(
            callback: { [weak self] in
                DispatchQueue.main.async {
                    self?.toggleClipboardWindow()
                }
            },
            onRegistrationFailed: { [weak self] in
                self?.showHotkeyFailureAlert()
            }
        )
        hotkeyManager?.register()
    }

    private func showHotkeyFailureAlert() {
        let alert = NSAlert()
        alert.messageText = "Hotkey Registration Failed"
        alert.informativeText = "Cliphoard couldn't register the global hotkey (⌘⇧V). Please grant Accessibility permission in System Settings > Privacy & Security > Accessibility, then restart Cliphoard."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Dismiss")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
    }

    @objc private func showClipboardWindow() {
        clipboardWindow?.show()
    }

    @objc private func toggleClipboardWindow() {
        if clipboardWindow?.isVisible == true {
            clipboardWindow?.hide()
        } else {
            clipboardWindow?.show()
        }
    }

    @objc func showPreferences() {
        if settingsWindow == nil {
            settingsWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 380, height: 480),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            settingsWindow?.title = "Cliphoard Preferences"
            settingsWindow?.contentView = NSHostingView(rootView: SettingsView(store: clipboardStore))
            settingsWindow?.center()
            settingsWindow?.isReleasedWhenClosed = false
            settingsWindow?.level = .modalPanel
            settingsWindow?.hidesOnDeactivate = false
        }
        clipboardWindow?.dismissWithoutRestoringFocus()
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
