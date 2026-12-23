import SwiftUI

struct GameView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    @Bindable var launch = model.settings
    @Bindable var game = model.game
    let size = GameSettings.screenSize

    Form {
      Section {
        Picker(selection: $launch.upscaler) {
          ForEach(Upscaler.choices) { Text($0.title).tag($0) }
        } label: {
          Text("Upscaling")
          Text(launch.upscaler.caption)
        }
        .disabled(!launch.gamePack)

        if launch.upscaler == .game {
          LabeledContent {
            HStack(spacing: Theme.s3) {
              Slider(value: $game.renderScale, in: GameSettings.renderScaleRange)
                .frame(maxWidth: 220)
              Text("\(Int((game.renderScale * 100).rounded())) %")
                .font(.body.monospacedDigit())
                .frame(width: 52, alignment: .trailing)
            }
          } label: {
            Text("3D World Resolution")
            Text(worldCaption(size, scale: game.renderScale))
          }
        }

        Picker(selection: frameLimit) {
          ForEach(LaunchSettings.frameLimits, id: \.self) { limit in
            Text(limit == 0 ? "Off" : "\(limit) fps").tag(limit)
          }
        } label: {
          Text("Frame Rate Limit")
          Text("Pick a limit the game can hold consistently. 40 fps feels smoother on 120 Hz than fluctuating 50.")
        }

        Toggle(isOn: $launch.lowLatency) {
          Text("Low Latency")
          Text("The CPU queues at most two frames ahead instead of three. Steering and throttle feel more responsive.")
        }
        .toggleStyle(.switch)
        .disabled(launch.backend != .dxmt || !launch.gamePack)

        Picker(selection: $game.displayMode) {
          ForEach(DisplayMode.allCases) { Text($0.title).tag($0) }
        } label: {
          Text("Display Mode")
          Text("Borderless fills the entire screen. Fullscreen can trigger macOS Game Mode.")
        }
      } header: {
        Text("Display")
      } footer: {
        if !launch.gamePack {
          Text("Upscaling and low latency are part of the Game Pack, which is currently off.")
            .font(.caption)
            .foregroundStyle(.secondary)
        } else if launch.backend != .dxmt && launch.upscaler != .off {
          Text("Metal upscaling is only available with DXMT.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }

      Section("Details") {
        Picker(selection: $game.quality) {
          ForEach(QualityLevel.allCases) { Text($0.title).tag($0) }
        } label: {
          Text("Graphics Quality")
          Text("BeamNG's built-in preset for models, terrain, textures, lighting, and shadows.")
        }

        LabeledContent {
          HStack(spacing: Theme.s3) {
            Slider(value: $game.grassDensity, in: 0...1, step: 0.25)
              .frame(maxWidth: 220)
            Text("\(Int((game.grassDensity * 100).rounded())) %")
              .font(.body.monospacedDigit())
              .frame(width: 52, alignment: .trailing)
          }
        } label: {
          Text("Grass Density")
          Text("Grass has a high performance cost on open maps.")
        }
      }

      Section("Effects") {
        effectToggle("Ambient Occlusion (SSAO)", "Darkens corners and contact points.", isOn: $game.ambientOcclusion)
        effectToggle("Screen Space Shadows", "Fine contact shadows on cars and objects.", isOn: $game.screenSpaceShadows)
        effectToggle("Depth of Field", "Blurs distant areas in menus and cameras.", isOn: $game.depthOfField)
        effectToggle("Motion Blur", "Blurs fast movement. Hides stutter slightly, but softens the image.", isOn: $game.motionBlur)
        effectToggle("Rearview Mirrors", "Mirrors show what's behind you. Costs a second render pass.", isOn: $game.mirrors)
        effectToggle("Dynamic Reflections", "Paint and glass reflect the environment in real time.", isOn: $game.reflections)
      }

      Section {
        Toggle(isOn: $game.trafficOnLoad) {
          Text("Spawn Traffic on Map Load")
          Text("Otherwise, you can spawn traffic from the pause menu.")
        }
        .toggleStyle(.switch)

        Stepper(value: $game.trafficCars, in: GameSettings.trafficRange) {
          Text("AI Vehicles")
          Text("\(game.trafficCars) driving cars. Each simulates full physics on the CPU.")
        }

        Stepper(value: $game.parkedCars, in: GameSettings.parkedRange) {
          Text("Parked Vehicles")
          Text(game.parkedCars == 0 ? "None" : "\(game.parkedCars) along the roadside")
        }
      } header: {
        Text("Traffic")
      }

      Section("Controls") {
        Toggle(isOn: $game.wasdSteering) {
          Text("Drive with WASD")
          Text("W throttle, S brake, A and D steer. Arrow keys still work.")
        }
        .toggleStyle(.switch)
      }

      Section {
        Picker(selection: $launch.backend) {
          ForEach(Backend.choices) { Text($0.title).tag($0) }
        } label: {
          Text("Graphics Backend")
          Text(launch.backend.caption)
        }
      } header: {
        Text("Advanced")
      } footer: {
        Text("BeamMacX writes these values to the game on every launch. Changes made to the same settings in-game only last until the next launch from BeamMacX.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
    .formStyle(.grouped)
    .navigationTitle("Game")
  }

  private var frameLimit: Binding<Int> {
    Binding(
      get: { model.settings.frameLimit },
      set: {
        model.settings.frameLimit = $0
        model.game.markCustom()
      }
    )
  }

  private func effectToggle(_ title: String, _ caption: String, isOn: Binding<Bool>) -> some View {
    Toggle(isOn: isOn) {
      Text(title)
      Text(caption)
    }
    .toggleStyle(.switch)
  }

  private func worldCaption(_ size: (width: Int, height: Int), scale: Double) -> String {
    let pixels = GameSettings.backingScale * scale
    let width = Int((Double(size.width) * pixels).rounded())
    let height = Int((Double(size.height) * pixels).rounded())
    return "The world renders at \(width) × \(height). Lower means higher fps."
  }
}
