import SwiftUI

enum Page: String, CaseIterable, Identifiable {
  case drive
  case game
  case mods
  case controllers
  case maintenance

  var id: String { rawValue }

    var title: String {
      switch self {
      case .drive: "Drive"
      case .game: "Game"
      case .mods: "Mods"
      case .controllers: "Controllers"
      case .maintenance: "Maintenance"
      }
    }


  var symbol: String {
    switch self {
    case .drive: "car.fill"
    case .game: "slider.horizontal.3"
    case .mods: "shippingbox.fill"
    case .controllers: "gamecontroller.fill"
    case .maintenance: "wrench.and.screwdriver.fill"
    }
  }
}

struct ContentView: View {
  @Environment(AppModel.self) private var model
  @AppStorage("page") private var page: Page = .drive

  var body: some View {
    VStack(spacing: 0) {
      if GitHubUpdater.shared.updateAvailable, let latest = GitHubUpdater.shared.latestVersion {
        HStack {
          Text("BeamMacX \(latest) is available")
            .font(.subheadline.weight(.medium))
          Spacer()
          Button("Download Update") {
            GitHubUpdater.shared.openDownload()
          }
          .buttonStyle(.borderedProminent)
          .controlSize(.small)
        }
        .padding(10)
        .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .padding([.horizontal, .top], 10)
      }

      if model.home == nil {
        MissingHomeView()
          .frame(width: 520, height: 360)
      } else if model.showOnboarding {
        OnboardingView()
      } else {
        NavigationSplitView {
          List(Page.allCases, selection: selection) { page in
            Label(page.title, systemImage: page.symbol).tag(page)
          }
          .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 200)
          .toolbar(removing: .sidebarToggle)
        } detail: {
          switch page {
          case .drive: DriveView()
          case .game: GameView()
          case .mods: ModsView()
          case .controllers: ControllersView()
          case .maintenance: MaintenanceView()
          }
        }
        .toolbar {
          ToolbarItem(placement: .status) { BusyIndicator() }
        }
        .frame(minWidth: 760, minHeight: 520)
        .background(WindowSizer(compact: false))
      }
    }
    .task {
      await GitHubUpdater.shared.checkForUpdates()
    }
  }
}

extension ContentView {
  /// List selection is optional; an empty click keeps the current page.
  private var selection: Binding<Page?> {
    Binding(get: { page }, set: { if let new = $0 { page = new } })
  }
}

private struct BusyIndicator: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    if let title = model.runner.runningTitle {
      HStack(spacing: Theme.s2) {
        ProgressView().controlSize(.small)
        Text(title).font(.caption).foregroundStyle(.secondary)
      }
    } else if let failure = model.runner.lastFailure {
      Label(failure, systemImage: "exclamationmark.triangle.fill")
        .font(.caption)
        .foregroundStyle(.orange)
        .lineLimit(1)
    }
  }
}

private struct MissingHomeView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    ContentUnavailableView {
        Label("BeamMacX is incomplete", systemImage: "exclamationmark.triangle");
    } description: {
      Text("Content Unavailable.")
    }
  }
}
