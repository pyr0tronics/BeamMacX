import SwiftUI

/// First run: checks the Mac, installs Wine and Steam, waits for the Steam login
/// and hands the game install to Steam. Each step reads its state from the model,
/// so the list stays right when the user does a step outside the app.
struct OnboardingView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var appeared = false

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.s5) {
      header
      VStack(spacing: Theme.s2) {
        ForEach(Array(OnboardingStep.allCases.enumerated()), id: \.element) { index, step in
          StepRow(step: step)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 8)
            .animation(
              reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8).delay(Double(index) * 0.08),
              value: appeared)
        }
      }
      footer
    }
    .padding(Theme.s6)
    .frame(width: 560)
    .fixedSize(horizontal: false, vertical: true)
    .background(WindowSizer(compact: true))
    .onAppear { appeared = true }
  }

  private var header: some View {
    HStack(spacing: Theme.s4) {
      CrashMarker(size: 56)
      VStack(alignment: .leading, spacing: Theme.s1) {
        Text("Set Up BeamMacX")
          .font(.title2.weight(.semibold))
        Text("After that, you just sign in to Steam.")
          .foregroundStyle(.secondary)
      }
    }
  }

  private var footer: some View {
    HStack {
      Spacer()
      Button("Later") { model.onboardingSkipped = true }
        .buttonStyle(.link)
        .help("Switch to the app. You can continue setup anytime under Maintenance.")
    }
  }
}

enum OnboardingStep: CaseIterable {
  case mac
  case install
  case login
  case game
}

private struct StepRow: View {
  @Environment(AppModel.self) private var model
  let step: OnboardingStep

  private enum State { case done, current, waiting, blocked }

  var body: some View {
    let state = self.state
    HStack(alignment: .top, spacing: Theme.s3) {
      Image(systemName: symbol(for: state))
        .font(.title3)
        .foregroundStyle(tint(for: state))
        .symbolRenderingMode(.hierarchical)
        .frame(width: 24)
      VStack(alignment: .leading, spacing: Theme.s1) {
        Text(title)
          .font(.headline)
          .foregroundStyle(state == .waiting ? .secondary : .primary)
        Text(caption)
          .font(.callout)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        if state == .current { progress }
      }
      Spacer(minLength: Theme.s3)
      if state == .current || state == .blocked { action }
    }
    .padding(Theme.s4)
    .background(
      state == .current ? AnyShapeStyle(.primary.opacity(0.05)) : AnyShapeStyle(.clear),
      in: .rect(cornerRadius: Theme.rowRadius, style: .continuous))
  }

  private var state: State {
    switch step {
    case .mac:
      if !model.rosettaInstalled { return .blocked }
      return .done
    case .install:
      if model.isSetUp { return .done }
      return model.rosettaInstalled ? .current : .waiting
    case .login:
      if model.steamLoggedIn { return .done }
      return model.isSetUp ? .current : .waiting
    case .game:
      if model.gameInstalled && model.transfer == nil { return .done }
      return model.isSetUp && model.steamLoggedIn ? .current : .waiting
    }
  }

  private var title: String {
    switch step {
    case .mac: "This Mac"
    case .install: "Install Wine, DXMT, and Steam"
    case .login: "Sign in to Steam"
    case .game: "Install BeamNG.drive"
    }
  }

  private var caption: String {
    switch step {
    case .mac:
      let space = model.freeSpace.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
      let rosetta = model.rosettaInstalled ? "Rosetta is installed." : "Rosetta is missing. Wine needs it for Steam and the game."
      guard let space else { return rosetta }
      let enough = (model.freeSpace ?? 0) >= AppModel.requiredSpace
      return rosetta + " \(space) free" + (enough ? "." : ", BeamNG needs about 70 GB.")
    case .install:
      return "Downloads about 265 MB: Wine 10 from Sikarugir, DXMT, Apple's D3DMetal from the Game Porting Toolkit, and Steam for Windows. Nothing is placed in /Applications."
    case .login:
      return "Steam will open. Once you sign in, setup continues automatically."
    case .game:
      return "About 55 GB. Steam will ask for an install location once—the default is fine."
    }
  }

  @ViewBuilder
  private var progress: some View {
    switch step {
    case .install:
      if let progress = model.runner.progress {
        VStack(alignment: .leading, spacing: 2) {
          ProgressView(value: progress.fraction)
          Text("\(progress.step) of \(progress.total): \(progress.title)")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.top, Theme.s1)
      }
    case .game:
      if let transfer = model.transfer {
        VStack(alignment: .leading, spacing: 2) {
          ProgressView(value: transfer.fraction)
          Text(transfer.isDownloading
            ? "\(ByteCountFormatter.string(fromByteCount: transfer.downloaded, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: transfer.toDownload, countStyle: .file))"
            : "Installing")
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .padding(.top, Theme.s1)
      }
    default:
      EmptyView()
    }
  }

  @ViewBuilder
  private var action: some View {
    let busy = model.runner.isBusy
    switch step {
    case .mac:
      Button("Install Rosetta") { Task { await model.installRosetta() } }
    case .install:
      Button("Install") { Task { await model.runSetup() } }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
        .disabled(busy)
    case .login:
      Button(model.steamRunning ? "Show Steam" : "Open Steam") { Task { await model.openSteam() } }
        .disabled(busy)
    case .game:
      if model.transfer == nil {
        Button("Install") { Task { await model.installGame() } }
          .buttonStyle(.borderedProminent)
          .disabled(busy)
      }
    }
  }

  private func symbol(for state: State) -> String {
    switch state {
    case .done: "checkmark.circle.fill"
    case .current: "arrow.right.circle.fill"
    case .waiting: "circle"
    case .blocked: "exclamationmark.triangle.fill"
    }
  }

  private func tint(for state: State) -> Color {
    switch state {
    case .done: .green
    case .current: .accentColor
    case .waiting: .secondary
    case .blocked: .orange
    }
  }
}
