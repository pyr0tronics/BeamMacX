import Foundation

@MainActor
final class ProcessActivity {
    static let shared = ProcessActivity()
    private var token: NSObjectProtocol?

    private init() {}

    func beginGamingSession() {
        guard token == nil else { return }
        token = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .latencyCritical],
            reason: "Keeping BeamMacX responsive while BeamNG.drive is running"
        )
    }

    func endGamingSession() {
        if let token {
            ProcessInfo.processInfo.endActivity(token)
            self.token = nil
        }
    }
}
