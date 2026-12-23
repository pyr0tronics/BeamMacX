import AppKit
import Foundation

struct GitHubRelease: Decodable, Sendable {
    let tagName: String
    let htmlURL: URL
    let body: String?
    let assets: [Asset]

    struct Asset: Decodable, Sendable {
        let name: String
        let browserDownloadURL: URL

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case body
        case assets
    }
}

@MainActor
@Observable
final class GitHubUpdater {
    static let shared = GitHubUpdater()

    private let owner = "pyr0tronics"
    private let repo = "BeamMacX"

    var latestVersion: String?
    var downloadURL: URL?
    var releaseNotes: String?
    var updateAvailable = false
    var isChecking = false
    var errorMessage: String?

    private init() {}

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    func checkForUpdates() async {
        guard !isChecking else { return }
        isChecking = true
        errorMessage = nil
        defer { isChecking = false }

        guard let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/releases/latest") else {
            return
        }

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("BeamMacX/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                errorMessage = "Could not reach GitHub Releases."
                return
            }

            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let remoteVersion = release.tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))

            latestVersion = remoteVersion
            releaseNotes = release.body
            // Prefer a direct .zip or .dmg download if attached, otherwise open the release page
            downloadURL = release.assets.first(where: {
                $0.name.hasSuffix(".zip") || $0.name.hasSuffix(".dmg")
            })?.browserDownloadURL ?? release.htmlURL

            updateAvailable = remoteVersion.compare(currentVersion, options: .numeric) == .orderedDescending
        } catch {
            errorMessage = "Update check failed: \(error.localizedDescription)"
        }
    }

    func openDownload() {
        guard let url = downloadURL else { return }
        NSWorkspace.shared.open(url)
    }
}
