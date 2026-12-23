import SwiftUI

@main
struct BeamMacApp: App {
  @State private var model = AppModel()
  @Environment(\.openWindow) private var openWindow

  var body: some Scene {
    WindowGroup("BeamMacX") {
      ContentView()
        .environment(model)
        .task { model.startPolling() }
    }
    .windowResizability(.contentMinSize)
    .defaultSize(width: 900, height: 720)
    .windowToolbarStyle(.unified)
    .commands {
      CommandGroup(replacing: .appInfo) {
        Button("About BeamMacX") {
          openWindow(id: "about")
        }
      }
      CommandGroup(replacing: .newItem) {}
      CommandMenu("Game") {
        Button("Drive") { Task { await model.drive() } }
          .keyboardShortcut("r")
          .disabled(!model.gameInstalled || model.runner.isBusy)
        Button("Drive with BeamMP") { Task { await model.driveOnline() } }
          .keyboardShortcut("r", modifiers: [.command, .shift])
          .disabled(!model.gameInstalled || model.runner.isBusy)
        Button("Open Steam") { Task { await model.openSteam() } }
          .keyboardShortcut("s", modifiers: [.command, .shift])
          .disabled(!model.isSetUp || model.runner.isBusy)
        Divider()
        Button("Quit Everything") { Task { await model.stopAll() } }
          .keyboardShortcut("q", modifiers: [.command, .option])
          .disabled(!model.steamRunning)
      }
    }

    Window("About BeamMacX", id: "about") {
      AboutView()
    }
    .windowResizability(.contentSize)
  }
}


import SwiftUI

struct AboutView: View {
  private var appVersion: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
  }

  var body: some View {
    VStack(spacing: 12) {
      Image(nsImage: NSApp.applicationIconImage)
        .resizable()
        .frame(width: 72, height: 72)

      Text("BeamMacX")
        .font(.title2.bold())

      Text("Version \(appVersion)")
        .font(.subheadline)
        .foregroundStyle(.secondary)

      Text("macOS wrapper for BeamNG.drive powered by Wine, DXMT, and D3DMetal.")
        .font(.caption)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 240)

      Divider()
        .padding(.vertical, 4)

      Link("GitHub Repository", destination: URL(string: "https://github.com/pyr0tronics/BeamMacX")!)
        .font(.callout)
    }
    .padding(24)
    .frame(width: 300)
  }
}

