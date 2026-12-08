import Foundation
import Carbon
import AppKit

private func hotkeyCallback(
    nextHandler: EventHandlerCallRef?,
    event: EventRef?,
    userData: UnsafeMutableRawPointer?
) -> OSStatus {
    HotkeyManager.sharedInstance?.invokeCallback()
    return noErr
}

class HotkeyManager {
    private var hotkeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private let callback: () -> Void
    private var onRegistrationFailed: (() -> Void)?
    private var hasPromptedForPermission = false
    private var retryCount = 0
    private let maxRetries = 15

    fileprivate static var sharedInstance: HotkeyManager?

    init(callback: @escaping () -> Void, onRegistrationFailed: (() -> Void)? = nil) {
        self.callback = callback
        self.onRegistrationFailed = onRegistrationFailed
        HotkeyManager.sharedInstance = self
    }

    deinit {
        unregister()
    }

    fileprivate func invokeCallback() {
        callback()
    }

    func register() {
        if !hasPromptedForPermission {
            hasPromptedForPermission = true
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
            if !AXIsProcessTrustedWithOptions(options) {
                retryCount += 1
                if retryCount < maxRetries {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                        self?.register()
                    }
                } else {
                    print("Accessibility permission denied after \(maxRetries) attempts. Hotkey disabled.")
                    onRegistrationFailed?()
                }
                return
            }
        } else {
            if !AXIsProcessTrusted() {
                retryCount += 1
                if retryCount < maxRetries {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                        self?.register()
                    }
                } else {
                    print("Accessibility permission denied after \(maxRetries) attempts. Hotkey disabled.")
                    onRegistrationFailed?()
                }
                return
            }
        }

        let modifiers: UInt32 = UInt32(cmdKey | shiftKey)
        let keyCode: UInt32 = 9

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        var handlerRef: EventHandlerRef?
        InstallEventHandler(
            GetApplicationEventTarget(),
            hotkeyCallback,
            1,
            &eventType,
            nil,
            &handlerRef
        )
        self.eventHandler = handlerRef

        let hotkeyID = EventHotKeyID(
            signature: OSType(0x434C4950),
            id: 1
        )

        var hotKeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if status == noErr {
            self.hotkeyRef = hotKeyRef
        }
    }

    func unregister() {
        if let hotkeyRef = hotkeyRef {
            UnregisterEventHotKey(hotkeyRef)
            self.hotkeyRef = nil
        }

        if let eventHandler = eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    static func checkAccessibilityPermission() -> Bool {
        AXIsProcessTrusted()
    }
}
