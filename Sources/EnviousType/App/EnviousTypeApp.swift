import SwiftUI

@main
struct EnviousTypeApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environment(appState)
        } label: {
            Image(systemName: appState.isPolishing ? "sparkle" : "character.cursor.ibeam")
        }

        Window("EnviousType Settings", id: "settings") {
            SettingsView()
                .environment(appState)
                .frame(minWidth: 480, minHeight: 400)
        }
        .defaultSize(width: 520, height: 500)
    }
}

/// Menu bar dropdown content.
struct MenuBarView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if appState.isPolishing {
                Label("Polishing...", systemImage: "sparkle")
            } else if let error = appState.lastError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            } else if let result = appState.lastPolishResult {
                Label(result, systemImage: "checkmark.circle")
            } else {
                Label("Ready", systemImage: "checkmark.circle")
            }

            Divider()

            Text("Hotkey: \(appState.hotkeyService.hotkeyDescription)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Preset: \(appState.textPolishPreset.rawValue)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Polished: \(appState.polishCount) texts")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            Button("Settings...") {
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut(",", modifiers: .command)

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
        .padding(8)
        .onAppear {
            appState.startHotkey()
        }
    }
}
