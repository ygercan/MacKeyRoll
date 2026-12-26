import Foundation

/// Parses GitHub web release redirect URLs without touching the rate-limited REST API.
public enum GitHubReleaseURLParser {
    public static func extractTag(from url: URL) -> String? {
        let components = url.pathComponents
        guard let tagIndex = components.firstIndex(of: "tag"),
              tagIndex + 1 < components.count
        else {
            return nil
        }
        let candidate = components[tagIndex + 1].trimmingCharacters(in: .whitespacesAndNewlines)
        return candidate.isEmpty ? nil : candidate
    }

    public static func isReleasesIndexURL(_ url: URL) -> Bool {
        let path = url.path.lowercased()
        return path.hasSuffix("/releases") || path.hasSuffix("/releases/")
    }
}
