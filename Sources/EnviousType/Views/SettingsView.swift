import SwiftUI

/// Main settings window.
struct SettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        TabView {
            ShortcutSettingsTab()
                .environment(appState)
                .tabItem { Label("Shortcut", systemImage: "keyboard") }

            APISettingsTab()
                .environment(appState)
                .tabItem { Label("API Key", systemImage: "key") }

            AboutTab()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .padding()
    }
}

// MARK: - Shortcut Tab

struct ShortcutSettingsTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        Form {
            Section("Polish Shortcut") {
                HotkeyRecorderView(
                    keyCode: $state.polishKeyCode,
                    modifiers: $state.polishModifiers,
                    hotkeyService: appState.hotkeyService
                )

                Text("Press this global shortcut to polish text in any focused text field.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Polish Style") {
                Picker("Preset", selection: $state.textPolishPreset) {
                    ForEach(TextPolishPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .pickerStyle(.segmented)

                Text(appState.textPolishPreset.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Status") {
                LabeledContent("Hotkey") {
                    Text(appState.hotkeyService.hotkeyDescription)
                        .foregroundStyle(appState.polishKeyCode == 0 ? .red : .primary)
                }
                LabeledContent("AX Permission") {
                    Text(AXIsProcessTrusted() ? "Granted" : "Not Granted")
                        .foregroundStyle(AXIsProcessTrusted() ? .green : .red)
                }
                if !AXIsProcessTrusted() {
                    Button("Open Accessibility Settings") {
                        // Prompt for AX access
                        let options = ["AXTrustedCheckOptionPrompt" as CFString: true] as CFDictionary
                        AXIsProcessTrustedWithOptions(options)
                    }
                }
                LabeledContent("Texts Polished") {
                    Text("\(appState.polishCount)")
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - API Key Tab

struct APISettingsTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        Form {
            Section("OpenAI API Key") {
                SecureField("sk-...", text: $state.apiKey)
                    .textFieldStyle(.roundedBorder)

                Text("Your key is stored locally in UserDefaults. For production, use Keychain.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Model") {
                Text("gpt-4o-mini")
                    .foregroundStyle(.secondary)
                Text("Hardcoded for prototype. Fast and cheap for text polishing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - About Tab

struct AboutTab: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "character.cursor.ibeam")
                .font(.system(size: 48))
                .foregroundStyle(.blue)

            Text("EnviousType")
                .font(.title)

            Text("Prototype v0.1.0")
                .foregroundStyle(.secondary)

            Text("Type in any app → Hit hotkey → Text polished in-place")
                .font(.callout)
                .multilineTextAlignment(.center)

            Spacer()

            Text("Works via macOS Accessibility APIs + OpenAI")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(32)
    }
}

// MARK: - Hotkey Recorder

/// A view that captures a key combo when clicked.
struct HotkeyRecorderView: View {
    @Binding var keyCode: UInt16
    @Binding var modifiers: NSEvent.ModifierFlags
    let hotkeyService: HotkeyService

    @State private var isRecording = false

    var body: some View {
        HStack {
            Text("Shortcut:")

            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(isRecording ? "Press a key combo..." : displayText)
                    .frame(minWidth: 140)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(isRecording ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.1))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isRecording ? Color.accentColor : Color.clear, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            if keyCode != 0 {
                Button("Clear") {
                    keyCode = 0
                    modifiers = []
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            }
        }
        .background(isRecording ? KeyCaptureView(
            onCapture: { code, mods in
                keyCode = code
                modifiers = mods
                stopRecording()
            },
            onCancel: {
                stopRecording()
            }
        ) : nil)
    }

    private var displayText: String {
        guard keyCode != 0 else { return "Click to set" }
        return KeySymbols.format(keyCode: keyCode, modifiers: modifiers)
    }

    private func startRecording() {
        hotkeyService.suspend()
        isRecording = true
    }

    private func stopRecording() {
        isRecording = false
        hotkeyService.resume()
    }
}

/// NSView wrapper that captures raw key events for hotkey recording.
struct KeyCaptureView: NSViewRepresentable {
    let onCapture: (UInt16, NSEvent.ModifierFlags) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> KeyCaptureNSView {
        let view = KeyCaptureNSView()
        view.onCapture = onCapture
        view.onCancel = onCancel
        // Become first responder to receive key events
        DispatchQueue.main.async {
            view.window?.makeFirstResponder(view)
        }
        return view
    }

    func updateNSView(_ nsView: KeyCaptureNSView, context: Context) {}
}

final class KeyCaptureNSView: NSView {
    var onCapture: ((UInt16, NSEvent.ModifierFlags) -> Void)?
    var onCancel: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        let code = event.keyCode
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        // Escape cancels recording
        if code == 53 && mods.isEmpty {
            onCancel?()
            return
        }

        onCapture?(code, mods)
    }
}
