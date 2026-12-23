import AppKit
import SwiftUI

struct DriveView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    @Bindable var settings = model.settings

    Form {
      Section { HeroRow() }

      if model.lowPowerMode {
        Section {
          Label {
            VStack(alignment: .leading, spacing: 2) {
              Text("Low Power Mode is On")
              Text("macOS is throttling CPU and GPU. Set Energy Mode to \"Automatic\" or \"High Power\" in System Settings > Battery.")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
          } icon: {
            Image(systemName: "bolt.trianglebadge.exclamationmark.fill")
              .foregroundStyle(.orange)
          }
        }
      }

      Section {
        Toggle(isOn: $settings.gamePack) {
          Text("BeamMacX Game Pack")
          Text(settings.gamePack
            ? "Low latency, MetalFX, Metal frame pacing, MSync, and no Steam Overlay."
            : "Off: BeamNG launches as plain Wine without tweaks. Good for comparing.")
        }
        .toggleStyle(.switch)
      }

      Section {
        VStack(alignment: .leading, spacing: Theme.s2) {
          Picker("Profile", selection: profile) {
            ForEach(Profile.allCases) { Text($0.title).tag($0) }
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          Text(model.game.profile.caption)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      } header: {
        Text("Profile")
      }

      Section {
        Toggle(isOn: $settings.metalHUD) {
          Text("Metal HUD")
          Text("Shows FPS, frame time, and GPU memory in the top right while playing.")
        }
        .toggleStyle(.switch)
      } header: {
        Text("Display")
      } footer: {
        Text("Changes apply on the next launch. Toggling the Metal HUD restarts Steam.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
    .formStyle(.grouped)
    .navigationTitle("Drive")
  }

  private var profile: Binding<Profile> {
    Binding(
      get: { model.game.profile },
      set: { model.game.apply($0, launch: model.settings) }
    )
  }

}

private struct HeroRow: View {
  @Environment(AppModel.self) private var model
  @State private var confirmStop = false

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.s3) {
      HStack(spacing: Theme.s4) {
        CrashMarker(size: 52)
        VStack(alignment: .leading, spacing: Theme.s1) {
          Text("BeamNG.drive")
            .font(.title2.weight(.semibold))
          StatusLabel()
        }
        Spacer(minLength: Theme.s4)
        actions
      }
      if let transfer = model.transfer {
        ProgressView(value: transfer.fraction)
          .progressViewStyle(.linear)
      } else if model.steamBootstrapping {
        ProgressView()
          .progressViewStyle(.linear)
      }
    }
    .padding(.vertical, Theme.s2)
    .confirmationDialog("Steam is currently installing a BeamNG update", isPresented: $confirmStop) {
      Button("Quit Anyway", role: .destructive) { Task { await model.stopAll() } }
    } message: {
      Text("Steam will pick up where it left off next time you launch.")
    }
  }

  @ViewBuilder
  private var actions: some View {
    let busy = model.runner.isBusy
    HStack(spacing: Theme.s2) {
      if model.steamRunning {
        Button("Quit") {
          if model.transfer != nil { confirmStop = true } else { Task { await model.stopAll() } }
        }
        .disabled(busy)
        Button("Steam") { Task { await model.openSteam() } }
          .disabled(busy)
          .help("Show Steam window")
      } else if model.isSetUp {
        Button("Steam") { Task { await model.openSteam() } }
          .disabled(busy)
      }

      if !model.isSetUp {
        Button("Set Up") { Task { await model.runSetup() } }
          .buttonStyle(DriveButtonStyle())
          .disabled(busy)
      } else if !model.gameInstalled {
        if !model.steamRunning {
          Button("Install in Steam") { Task { await model.openSteam() } }
            .buttonStyle(DriveButtonStyle())
            .disabled(busy)
        }
      } else if !model.gameRunning && !model.launcherRunning && model.launchStarted == nil
        && model.transfer == nil && !model.steamBootstrapping
      {
        Button("BeamMP") { Task { await model.driveOnline() } }
          .disabled(busy)
          .help("Launch with BeamMP Launcher for multiplayer servers")
        Button("Drive") { Task { await model.drive() } }
          .buttonStyle(DriveButtonStyle())
          .disabled(busy)
      }
    }
    .controlSize(.large)
  }
}

private struct StatusLabel: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    let (text, symbol, tint) = state
    Label(text, systemImage: symbol)
      .font(.callout)
      .foregroundStyle(tint)
      .symbolRenderingMode(.hierarchical)
  }

  private var state: (String, String, Color) {
    if model.gameRunning {
      return (model.beammpRunning ? "BeamNG running with BeamMP" : "BeamNG running", "play.circle.fill", .green)
    }
    if !model.isSetUp { return ("Not set up yet", "exclamationmark.triangle.fill", .orange) }
    if let transfer = model.transfer { return (Self.describe(transfer), "arrow.down.circle.fill", .secondary) }
    if !model.gameInstalled {
      return model.steamRunning
        ? ("Steam is running. Install BeamNG there.", "arrow.down.circle.fill", .secondary)
        : ("BeamNG is not installed yet", "arrow.down.circle", .secondary)
    }
    if model.launcherRunning { return ("Click Launch in the launcher", "hand.tap.fill", .orange) }
    if model.steamBootstrapping { return ("Steam is checking for updates", "arrow.triangle.2.circlepath", .secondary) }
    if let title = model.runner.runningTitle { return (model.runner.status ?? title, "hourglass", .secondary) }
    if model.launchStarted != nil { return ("Steam is preparing BeamNG", "hourglass", .secondary) }
    if model.steamRunning { return ("Steam is running", "circle.fill", .secondary) }
    return ("Ready", "checkmark.circle.fill", .green)
  }

  private static func describe(_ transfer: GameTransfer) -> String {
    let verb = transfer.paused ? "Update paused" : "BeamNG update"
    if transfer.isDownloading {
      let done = ByteCountFormatter.string(fromByteCount: transfer.downloaded, countStyle: .file)
      let total = ByteCountFormatter.string(fromByteCount: transfer.toDownload, countStyle: .file)
      return "\(verb): \(done) of \(total) downloaded"
    }
    return "\(verb): installing, \(Int((transfer.fraction * 100).rounded()))%"
  }
}

private struct DriveButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.body.weight(.semibold))
      .foregroundStyle(Theme.crashBlack)
      .padding(.horizontal, Theme.s4)
      .padding(.vertical, 5)
      .background(Theme.crashYellow, in: .rect(cornerRadius: Theme.buttonRadius, style: .continuous))
      .opacity(isEnabled ? 1 : 0.45)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
      .animation(Theme.hover, value: configuration.isPressed)
  }
}
