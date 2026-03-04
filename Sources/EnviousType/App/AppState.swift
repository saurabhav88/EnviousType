import SwiftUI

/// Root observable state — orchestrates text polish via AX + LLM.
@MainActor
@Observable
final class AppState {
    let hotkeyService = HotkeyService()
    let llmService = LLMService()

    // MARK: - Settings (persisted via UserDefaults)

    var polishKeyCode: UInt16 {
        didSet {
            UserDefaults.standard.set(Int(polishKeyCode), forKey: "polishKeyCode")
            hotkeyService.polishKeyCode = polishKeyCode
            reregisterHotkey()
        }
    }

    var polishModifiers: NSEvent.ModifierFlags {
        didSet {
            UserDefaults.standard.set(polishModifiers.rawValue, forKey: "polishModifiersRaw")
            hotkeyService.polishModifiers = polishModifiers
            reregisterHotkey()
        }
    }

    var textPolishPreset: TextPolishPreset {
        didSet {
            UserDefaults.standard.set(textPolishPreset.rawValue, forKey: "textPolishPreset")
        }
    }

    var apiKey: String {
        didSet {
            UserDefaults.standard.set(apiKey, forKey: "openaiAPIKey")
        }
    }

    // MARK: - Runtime State

    var isPolishing = false
    var lastError: String?
    var lastPolishResult: String?
    var polishCount: Int = 0

    // MARK: - Init

    init() {
        let defaults = UserDefaults.standard
        let savedKeyCode = defaults.object(forKey: "polishKeyCode") as? Int
        polishKeyCode = UInt16(savedKeyCode ?? 0)

        let savedModRaw = defaults.object(forKey: "polishModifiersRaw") as? UInt
        polishModifiers = NSEvent.ModifierFlags(rawValue: savedModRaw ?? 0)

        textPolishPreset = TextPolishPreset(
            rawValue: defaults.string(forKey: "textPolishPreset") ?? ""
        ) ?? .standard

        apiKey = defaults.string(forKey: "openaiAPIKey") ?? ""

        polishCount = defaults.integer(forKey: "polishCount")

        // Wire hotkey
        hotkeyService.polishKeyCode = polishKeyCode
        hotkeyService.polishModifiers = polishModifiers
        hotkeyService.onPolishText = { [weak self] in
            await self?.polishTypedText()
        }
    }

    /// Start listening for the global hotkey. Call after NSApp event loop is running.
    func startHotkey() {
        hotkeyService.start()
    }

    // MARK: - Core Orchestration

    /// Read text from the focused field, polish it via LLM, write it back.
    func polishTypedText() async {
        // Guard: already polishing
        guard !isPolishing else { return }

        // Guard: API key configured
        guard !apiKey.isEmpty else {
            lastError = "No API key configured. Open settings to add your OpenAI key."
            return
        }

        // Guard: AX trusted
        guard AXIsProcessTrusted() else {
            lastError = "Accessibility permission required. Grant access in System Settings → Privacy & Security → Accessibility."
            return
        }

        // Capture focused element
        guard let element = AXTextService.captureFocusedElement() else {
            lastError = "No text field focused"
            return
        }

        // Guard: not a password field
        guard !AXTextService.isPasswordField(element) else {
            return // Silent abort for security
        }

        // Smart scope: try selected text first, fall back to all text
        let selectedText = AXTextService.readSelectedText(from: element)
        let isSelection = selectedText != nil
        let text = selectedText ?? AXTextService.readAllText(from: element)

        guard let text, !text.isEmpty else {
            lastError = "No text found in focused field"
            return
        }

        // Guard: reasonable size limit
        guard text.count <= 20_000 else {
            lastError = "Text too long (\(text.count) chars). Max 20,000."
            return
        }

        // Polish
        isPolishing = true
        lastError = nil

        do {
            let instructions = PolishInstructions.forTypedText(textPolishPreset)
            let polished = try await llmService.polish(
                text: text,
                instructions: instructions,
                apiKey: apiKey
            )

            // Write back
            let success = AXTextService.writeText(polished, to: element, selectionOnly: isSelection)
            if success {
                lastPolishResult = "Polished \(text.count) → \(polished.count) chars"
                polishCount += 1
                UserDefaults.standard.set(polishCount, forKey: "polishCount")
            } else {
                lastError = "Could not write polished text back to the field"
            }
        } catch {
            lastError = error.localizedDescription
        }

        isPolishing = false
    }

    // MARK: - Helpers

    private func reregisterHotkey() {
        guard hotkeyService.isEnabled else { return }
        hotkeyService.stop()
        hotkeyService.start()
    }
}
