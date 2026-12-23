import AppKit
import Foundation
import Observation

enum Backend: String, CaseIterable, Identifiable {
  case dxmt
  case d3dmetal
  case wined3d

  var id: String { rawValue }

  var title: String {
    switch self {
    case .dxmt: "DXMT"
    case .d3dmetal: "D3DMetal"
    case .wined3d: "WineD3D"
    }
  }

  var caption: String {
    switch self {
    case .dxmt: "Direct3D 11 directly on Metal, with MetalFX upscaling and Metal frame pacing."
    case .d3dmetal: "Apple's translation layer from the Game Porting Toolkit. Good for comparing."
    case .wined3d: "Wine's OpenGL path. Much slower, for troubleshooting only."
    }
  }

  var flag: String { "--\(rawValue)" }

  /// WineD3D stays available from the terminal for debugging; in the app it
  /// would only be a slower way to the same picture.
  static var choices: [Backend] { [.dxmt, .d3dmetal] }
}

enum GraphicsAPI: String, CaseIterable, Identifiable {
  case dx11
  case vulkan

  var id: String { rawValue }

  var title: String {
    switch self {
    case .dx11: "DirectX 11"
    case .vulkan: "Vulkan (Experimental)"
    }
  }

  var caption: String {
    switch self {
    case .dx11: "Default renderer. Best stability with DXMT and MetalFX."
    case .vulkan: "Lower CPU overhead in BeamNG, routed through MoltenVK. Experimental on macOS."
    }
  }

  var flag: String { "--\(rawValue)" }
}

/// Who scales the image up to the panel's pixels. The values match the
/// `--upscaler` modes of bin/beamng.
enum Upscaler: String, CaseIterable, Identifiable {
  case game
  case metalFX = "metalfx"
  case off

  var id: String { rawValue }

  var title: String {
    switch self {
    case .game: "BeamNG"
    case .metalFX: "MetalFX"
    case .off: "Off"
    }
  }

  var caption: String {
    switch self {
    case .game: "Menus and text at full resolution, only the 3D world is upscaled. Sharpest image."
    case .metalFX: "The entire image is upscaled, including text. Slightly softer, but easiest on performance."
    case .off: "No upscaling. BeamNG renders in points, and macOS scales the image to fit the display."
    }
  }

  /// The game sees the screen in pixels unless DXMT's MetalFX does the scaling.
  var rendersInPixels: Bool { self != .metalFX }

  /// The BeamNG mode waits for Retina per game and a temporal upscaler under
  /// DXMT; until then it rendered the world at a quarter of the pixels.
  static var choices: [Upscaler] { [.metalFX, .off] }
}

extension NSScreen {
  /// Wine's primary monitor is the display with the menu bar. NSScreen.main
  /// follows BeamMacX's own window instead, which may sit on another display.
  static var gameScreen: NSScreen? { screens.first }
}

@MainActor
@Observable
final class LaunchSettings {
  var backend: Backend { didSet { save() } }
  var graphicsAPI: GraphicsAPI { didSet { save() } }
  var metalHUD: Bool { didSet { save() } }
  var upscaler: Upscaler { didSet { save() } }
  var frameLimit: Int { didSet { save() } }
  var lowLatency: Bool { didSet { save() } }
  /// Off starts the game the way Wine alone would, so the pack can be measured.
  var gamePack: Bool { didSet { save() } }

  // 40 fps is a third of a 120 Hz panel: every frame stays up for exactly three
  // refreshes, where an uncapped 45-50 fps alternates two and three.
  static let frameLimits = [0, 30, 40, 60, 120]

  /// The highest limit that divides the panel's refresh rate and that a
  /// CPU-bound BeamNG under Rosetta holds with traffic.
  static var steadyFrameLimit: Int { GameSettings.refreshRate % 40 == 0 ? 40 : 30 }

  /// DXMT multiplies the game's resolution by this factor. The game renders at
  /// the screen size in points, so the backing scale lands on the panel's pixels.
  static var upscale: Double { Double(NSScreen.gameScreen?.backingScaleFactor ?? 2) }

  private let defaults = UserDefaults.standard

  init() {
    let savedBackend = Backend(rawValue: defaults.string(forKey: "backend") ?? "") ?? .dxmt
    backend = Backend.choices.contains(savedBackend) ? savedBackend : .dxmt
    graphicsAPI = GraphicsAPI(rawValue: defaults.string(forKey: "graphicsAPI") ?? "") ?? .dx11
    metalHUD = defaults.bool(forKey: "metalHUD")
    if let saved = Upscaler(rawValue: defaults.string(forKey: "upscaler") ?? "") {
      upscaler = saved
    } else {
      // Before the choice existed, MetalFX was a switch; off meant native.
      upscaler = defaults.object(forKey: "metalFX") as? Bool == false ? .off : .metalFX
    }
    frameLimit = defaults.object(forKey: "frameLimit") as? Int ?? 60
    lowLatency = defaults.object(forKey: "lowLatency") as? Bool ?? true
    gamePack = defaults.object(forKey: "gamePack") as? Bool ?? true
    if !Upscaler.choices.contains(upscaler) { upscaler = .metalFX }
  }

  var arguments: [String] {
    var args = [backend.flag, graphicsAPI.flag]
    if metalHUD { args.append("--hud") }
    if gamePack {
      args += ["--upscaler", upscaler.rawValue]
    } else {
      args.append("--stock")
    }
    return args
  }

  func writeDXMTConfig(to url: URL) throws {
    var lines = ["# Written by BeamMacX. Make changes in the app."]
    lines.append("dxgi.handleAltTab = True")
    if gamePack {
      if frameLimit > 0 { lines.append("d3d11.preferredMaxFrameRate = \(frameLimit)") }
      lines.append("d3d11.metalSpatialUpscaleFactor = \(String(format: "%.2f", Self.upscale))")
      // DXMT lets the CPU run up to three frames ahead. One would make the game
      // thread wait for DXMT's encoder thread and the GPU every frame, which
      // costs frames while BeamNG is CPU-bound; two keeps them overlapping.
      if lowLatency { lines.append("dxgi.maxFrameLatency = 2") }
    }
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
  }

  private func save() {
    defaults.set(backend.rawValue, forKey: "backend")
    defaults.set(graphicsAPI.rawValue, forKey: "graphicsAPI")
    defaults.set(metalHUD, forKey: "metalHUD")
    defaults.set(upscaler.rawValue, forKey: "upscaler")
    defaults.set(frameLimit, forKey: "frameLimit")
    defaults.set(lowLatency, forKey: "lowLatency")
    defaults.set(gamePack, forKey: "gamePack")
  }
}
