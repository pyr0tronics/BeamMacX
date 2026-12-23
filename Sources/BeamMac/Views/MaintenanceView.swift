import SwiftUI

struct MaintenanceView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    let busy = model.runner.isBusy

    Form {
      Section {
        InstallRow(title: "Wine Engine with DXMT and D3DMetal", installed: model.engineInstalled)
        InstallRow(title: "Steam (Windows)", installed: model.steamInstalled)
        InstallRow(title: "BeamNG.drive", installed: model.gameInstalled)
        if model.onboardingSkipped && !(model.isSetUp && model.gameInstalled) {
          LabeledContent {
            Button("Set Up…") { model.onboardingSkipped = false }
          } label: {
            Text("Continue Setup")
            Text("Walks through the remaining steps until first launch.")
          }
        }
        LabeledContent {
          Button("Run Setup") { Task { await model.runSetup() } }
            .disabled(busy)
        } label: {
          Text("Re-run Setup")
          Text("Downloads missing components and resets Wine settings. Steam will be closed first.")
        }
      } header: {
        Text("Installation")
      }

      Section("Storage") {
        LabeledContent {
          HStack(spacing: Theme.s3) {
            Text(ByteCountFormatter.string(fromByteCount: model.shaderCacheSize, countStyle: .file))
              .monospacedDigit()
              .foregroundStyle(.secondary)
            Button("Clear") { Task { await model.clearShaderCache() } }
              .disabled(model.gameRunning || model.shaderCacheSize == 0)
              .help(model.gameRunning ? "Quit BeamNG first" : "")
          }
        } label: {
          Text("Shader Cache")
          Text("Compiled Metal shaders. After clearing, the game will briefly stutter on first load.")
        }
        if let home = model.home {
          LabeledContent("Data") {
            Button("Show in Finder") { model.reveal(home.data) }
          }
          LabeledContent("Game Folder") {
            Button("Show in Finder") { model.reveal(home.gameDirectory) }
              .disabled(!model.gameInstalled)
          }
        }
      }

      Section("Tools") {
        @Bindable var model = model
        Toggle(isOn: $model.prestartSteam) {
          Text("Pre-launch Steam on Open")
          Text("Steam takes about a minute to sign in under Wine. This way it's ready before you click Drive.")
        }
        .toggleStyle(.switch)
        LabeledContent {
          Button("Update") { Task { await model.updateSteam() } }
            .disabled(busy || model.transfer != nil)
        } label: {
          Text("Update Steam")
          Text("Steam only checks for updates once a week, since the update check delays every launch under Wine by a minute.")
        }
        LabeledContent {
          Button("Open") { Task { await model.openWineConfiguration() } }
            .disabled(busy)
        } label: {
          Text("Wine Configuration")
          Text("winecfg for the BeamMacX prefix, e.g. for audio or Windows version.")
        }
        LabeledContent {
          Button("Quit") { Task { await model.stopAll() } }
            .disabled(!model.steamRunning || busy)
        } label: {
          Text("Quit Everything")
          Text("Stops BeamNG, Steam, and wineserver.")
        }
      }

      Section {
        LogView(lines: model.runner.lines)
          .frame(height: 220)
      } header: {
        HStack {
          Text("Log")
          Spacer()
          if let home = model.home {
            Button("Steam Log") { model.reveal(home.logs.appending(path: "steam.log")) }
              .buttonStyle(.link)
          }
          Button("Clear") { model.runner.clear() }
            .buttonStyle(.link)
            .disabled(model.runner.lines.isEmpty)
        }
      }

      if let home = model.home {
        Section("Location") {
          LabeledContent {
            Button("Change…") { model.chooseDataRoot() }
              .disabled(model.steamRunning)
          } label: {
            Text("Wine, Steam, and BeamNG")
            Text(home.root.path)
              .font(.caption.monospaced())
              .textSelection(.enabled)
          }
        }
      }
    }
    .formStyle(.grouped)
    .navigationTitle("Maintenance")
  }
}

private struct InstallRow: View {
  let title: String
  let installed: Bool

  var body: some View {
    LabeledContent(title) {
      Label(installed ? "Installed" : "Missing",
            systemImage: installed ? "checkmark.circle.fill" : "xmark.circle.fill")
        .foregroundStyle(installed ? .green : .secondary)
        .symbolRenderingMode(.hierarchical)
    }
  }
}

private struct LogView: View {
  let lines: [String]

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 1) {
          if lines.isEmpty {
            Text("No output yet.")
              .foregroundStyle(.secondary)
          }
          ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
            Text(line)
              .frame(maxWidth: .infinity, alignment: .leading)
              .id(index)
          }
        }
        .font(.caption.monospaced())
        .textSelection(.enabled)
        .padding(Theme.s2)
      }
      .onChange(of: lines.count) { _, count in
        proxy.scrollTo(count - 1, anchor: .bottom)
      }
    }
  }
}
