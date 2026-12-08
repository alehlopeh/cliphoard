import SwiftUI
import AppKit

class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

class ClipboardWindowController {
    private var window: NSPanel?
    private var store: ClipboardStore
    private var hostingView: NSHostingView<ClipboardWindowView>?
    private var clickOutsideMonitor: Any?
    private var keyMonitor: Any?
    private var flagsMonitor: Any?
    private var currentViewModel: ClipboardViewModel?
    private var previousApp: NSRunningApplication?

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    init(store: ClipboardStore) {
        self.store = store
        setupWindow()
    }

    private func setupWindow() {
        let panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 850, height: 500),
            styleMask: [.borderless, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.becomesKeyOnlyIfNeeded = false

        let viewModel = ClipboardViewModel(store: store)
        let contentView = ClipboardWindowView(viewModel: viewModel)
        let hostingView = NSHostingView(rootView: contentView)
        hostingView.frame = panel.contentView!.bounds
        hostingView.autoresizingMask = [.width, .height]

        panel.contentView = hostingView
        self.hostingView = hostingView
        self.window = panel
    }

    func show() {
        guard let window = window else { return }

        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        if let monitor = flagsMonitor {
            NSEvent.removeMonitor(monitor)
            flagsMonitor = nil
        }

        previousApp = NSWorkspace.shared.frontmostApplication

        if let screen = NSScreen.main {
            let screenFrame = screen.visibleFrame
            let windowFrame = window.frame
            let x = screenFrame.midX - windowFrame.width / 2
            let y = screenFrame.midY - windowFrame.height / 2 + screenFrame.height * 0.1
            window.setFrameOrigin(NSPoint(x: x, y: y))
        }

        window.makeKeyAndOrderFront(nil)
        NSApp.activate()

        let viewModel = ClipboardViewModel(store: store)
        viewModel.onDismiss = { [weak self] in
            self?.hide()
        }
        viewModel.onPaste = { [weak self] item in
            self?.pasteItem(item)
        }
        viewModel.onPasteMultiple = { [weak self] items in
            self?.pasteItems(items)
        }
        currentViewModel = viewModel

        if let hostingView = hostingView {
            hostingView.rootView = ClipboardWindowView(viewModel: viewModel)
        }

        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self = self, let window = self.window else { return }
            let mouseLocation = NSEvent.mouseLocation
            let clickedOnAppWindow = NSApp.windows.contains { $0.isVisible && $0.frame.contains(mouseLocation) }
            if !window.frame.contains(mouseLocation) && !clickedOnAppWindow {
                self.hide()
            }
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, let vm = self.currentViewModel else {
                return event
            }
            let handled = self.handleKeyEvent(event, viewModel: vm)
            return handled ? nil : event
        }

        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            guard let vm = self?.currentViewModel else { return event }
            let cmdHeld = event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command)
            if vm.isCommandHeld != cmdHeld {
                vm.isCommandHeld = cmdHeld
            }
            return event
        }
    }

    private func handleKeyEvent(_ event: NSEvent, viewModel: ClipboardViewModel) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if modifiers.contains(.command) {
            if let chars = event.characters, let num = Int(chars), num >= 1 && num <= 9 {
                viewModel.pasteItem(at: num - 1)
                return true
            }
            if event.keyCode == 51 { // Cmd+Delete
                viewModel.deleteSelected()
                return true
            }
        }

        let shiftPressed = modifiers.contains(.shift)

        switch event.keyCode {
        case 126: // Up arrow
            viewModel.moveSelection(by: -1, extendSelection: shiftPressed)
            return true
        case 125: // Down arrow
            viewModel.moveSelection(by: 1, extendSelection: shiftPressed)
            return true
        case 36: // Return/Enter
            viewModel.pasteSelected()
            return true
        case 53: // Escape
            viewModel.dismiss()
            return true
        default:
            return false
        }
    }

    func hide() {
        dismissWithoutRestoringFocus()
        if let app = previousApp {
            app.activate()
        }
        previousApp = nil
    }

    func dismissWithoutRestoringFocus() {
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        if let monitor = flagsMonitor {
            NSEvent.removeMonitor(monitor)
            flagsMonitor = nil
        }
        currentViewModel = nil
        window?.orderOut(nil)
        previousApp = nil
    }

    private func pasteItem(_ item: ClipboardItem) {
        let appToActivate = previousApp
        hide()

        if let app = appToActivate {
            app.activate()
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch item.type {
        case .text:
            if let text = item.textContent {
                pasteboard.setString(text, forType: .string)
            }
        case .rtf:
            if let text = item.textContent {
                pasteboard.setString(text, forType: .string)
            }
        case .image:
            if let filePath = item.filePath,
               let image = NSImage(contentsOfFile: filePath) {
                pasteboard.writeObjects([image])
            }
        case .file:
            if let filePath = item.filePath {
                let url = URL(fileURLWithPath: filePath)
                pasteboard.writeObjects([url as NSURL])
            }
        }

        try? store.moveToTop(item)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            self.simulatePaste()
        }
    }

    private func pasteItems(_ items: [ClipboardItem]) {
        let appToActivate = previousApp
        hide()

        if let app = appToActivate {
            app.activate()
        }

        let textItems = items.filter { $0.type == .text || $0.type == .rtf }
        let combinedText = textItems.compactMap { $0.textContent }.joined(separator: "\n")

        guard !combinedText.isEmpty else { return }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(combinedText, forType: .string)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            self.simulatePaste()
        }
    }

    private func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true)
        keyDown?.flags = .maskCommand

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        keyUp?.flags = .maskCommand

        keyDown?.post(tap: .cgSessionEventTap)
        keyUp?.post(tap: .cgSessionEventTap)
    }
}
