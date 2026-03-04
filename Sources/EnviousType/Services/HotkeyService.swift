import Cocoa
import Carbon.HIToolbox

/// Manages a single global hotkey for the text polish action.
@MainActor
@Observable
final class HotkeyService {
    private var eventHandlerRef: EventHandlerRef?
    private var polishHotkeyRef: EventHotKeyRef?

    private(set) var isEnabled = false

    /// Callback fired when the polish hotkey is pressed.
    var onPolishText: (@MainActor () async -> Void)?

    /// Key code for the polish hotkey. 0 = not set.
    var polishKeyCode: UInt16 = 0

    /// Required modifiers for the polish hotkey.
    var polishModifiers: NSEvent.ModifierFlags = []

    // MARK: - Lifecycle

    func start() {
        guard !isEnabled else { return }
        installCarbonEventHandler()
        registerPolishHotkey()
        isEnabled = true
    }

    func stop() {
        unregisterPolishHotkey()
        removeCarbonEventHandler()
        isEnabled = false
    }

    /// Temporarily unregister so a hotkey recorder can capture key combos.
    func suspend() {
        unregisterPolishHotkey()
    }

    /// Re-register after recorder is done.
    func resume() {
        registerPolishHotkey()
    }

    // MARK: - Registration

    private func registerPolishHotkey() {
        unregisterPolishHotkey()
        guard polishKeyCode != 0 else { return }
        polishHotkeyRef = registerHotkey(
            id: 1,
            keyCode: polishKeyCode,
            modifiers: carbonModifiers(from: polishModifiers)
        )
    }

    private func unregisterPolishHotkey() {
        if let ref = polishHotkeyRef {
            UnregisterEventHotKey(ref)
            polishHotkeyRef = nil
        }
    }

    // MARK: - Carbon Event Handler

    private func installCarbonEventHandler() {
        var eventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                         eventKind: UInt32(kEventHotKeyPressed)),
        ]

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        InstallEventHandler(
            GetApplicationEventTarget(),
            carbonHotkeyCallback,
            eventTypes.count,
            &eventTypes,
            selfPtr,
            &eventHandlerRef
        )
    }

    private func removeCarbonEventHandler() {
        if let ref = eventHandlerRef {
            RemoveEventHandler(ref)
            eventHandlerRef = nil
        }
    }

    private func registerHotkey(id: UInt32, keyCode: UInt16, modifiers: UInt32) -> EventHotKeyRef? {
        let hotkeyID = EventHotKeyID(signature: hotkeySignature, id: id)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(keyCode),
            modifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        return status == noErr ? ref : nil
    }

    /// Called from the Carbon callback when the polish hotkey fires.
    func handleHotkeyPressed() {
        Task { await onPolishText?() }
    }

    // MARK: - Modifier Conversion

    private func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option)  { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift)   { carbon |= UInt32(shiftKey) }
        return carbon
    }

    // MARK: - Display

    var hotkeyDescription: String {
        guard polishKeyCode != 0 else { return "Not Set" }
        return KeySymbols.format(keyCode: polishKeyCode, modifiers: polishModifiers)
    }
}

// MARK: - Carbon Helpers

/// Four-char-code signature for EnviousType hotkeys.
private let hotkeySignature: OSType = {
    var result: OSType = 0
    for char in "ETYP".utf8.prefix(4) {
        result = (result << 8) | OSType(char)
    }
    return result
}()

/// C-function callback for Carbon event handler.
private func carbonHotkeyCallback(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event = event, let userData = userData else {
        return OSStatus(eventNotHandledErr)
    }

    let service = Unmanaged<HotkeyService>.fromOpaque(userData).takeUnretainedValue()

    var hotkeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        UInt32(kEventParamDirectObject),
        UInt32(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotkeyID
    )
    guard status == noErr else {
        return OSStatus(eventNotHandledErr)
    }

    MainActor.assumeIsolated {
        service.handleHotkeyPressed()
    }

    return noErr
}
