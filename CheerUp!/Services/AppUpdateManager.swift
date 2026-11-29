import Foundation
import Observation
#if canImport(UIKit)
import UIKit
#endif

/// Checks the Apple App Store for newer versions of CheerUp! and presents a
/// non-intrusive prompt without interrupting active gameplay.
@Observable
@MainActor
final class AppUpdateManager {
    static let shared = AppUpdateManager()

    /// Minimum time between automatic App Store lookup requests (6 hours).
    static let checkCooldown: TimeInterval = 6 * 60 * 60

    /// Minimum time before reminding again for a version the user dismissed with "Later" (48 hours).
    static let laterCooldown: TimeInterval = 48 * 60 * 60

    private static let lastCheckDateKey = "cheerup.appUpdate.lastCheckDate"
    private static let dismissedVersionKey = "cheerup.appUpdate.dismissedVersion"
    private static let dismissedDateKey = "cheerup.appUpdate.dismissedDate"
    private static let fallbackBundleIdentifier = "com.gc.CheerUp-"

    struct AvailableUpdate: Equatable, Sendable {
        let currentVersion: String
        let latestVersion: String
        let appStoreURL: URL
        let releaseNotes: String?
    }

    struct ITunesLookupResponse: Decodable, Sendable {
        struct Entry: Decodable, Sendable {
            let version: String
            let trackViewUrl: String?
            let trackId: Int?
            let releaseNotes: String?
        }

        let resultCount: Int
        let results: [Entry]
    }

    private(set) var availableUpdate: AvailableUpdate?
    private(set) var isChecking = false

    private let defaults: UserDefaults
    private let session: URLSession
    private let bundle: Bundle

    init(
        defaults: UserDefaults = .standard,
        session: URLSession? = nil,
        bundle: Bundle = .main
    ) {
        self.defaults = defaults
        self.bundle = bundle
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 8
            configuration.timeoutIntervalForResource = 12
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: configuration)
        }
    }

    /// Dynamically reads the installed marketing version (`CFBundleShortVersionString`).
    var installedVersion: String {
        (bundle.infoDictionary?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "0"
    }

    /// Dynamically reads the app's bundle identifier for the App Store lookup query.
    var bundleIdentifier: String {
        let identifier = bundle.bundleIdentifier?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (identifier?.isEmpty == false ? identifier : nil) ?? Self.fallbackBundleIdentifier
    }

    /// Checks the App Store on launch and foreground transitions while respecting request throttling.
    func checkForUpdatesIfNeeded(force: Bool = false, now: Date = .now) async {
        guard !isChecking else { return }

        if !force, let lastCheck = defaults.object(forKey: Self.lastCheckDateKey) as? Date {
            guard now.timeIntervalSince(lastCheck) >= Self.checkCooldown else {
                return
            }
        }

        isChecking = true
        defer { isChecking = false }

        defaults.set(now, forKey: Self.lastCheckDateKey)

        guard let update = await fetchLatestAvailableUpdate() else {
            return
        }

        guard !isUpdateSuppressedByLater(latestVersion: update.latestVersion, now: now) else {
            return
        }

        availableUpdate = update
    }

    /// Dismisses the prompt politely when the user taps "Later".
    func dismissForLater(now: Date = .now) {
        if let version = availableUpdate?.latestVersion {
            defaults.set(version, forKey: Self.dismissedVersionKey)
            defaults.set(now, forKey: Self.dismissedDateKey)
        }
        availableUpdate = nil
    }

    /// Opens CheerUp!'s official App Store product page.
    func openAppStore() {
        let targetURL = availableUpdate?.appStoreURL ?? Self.fallbackStoreURL(for: bundleIdentifier)
        availableUpdate = nil
        #if canImport(UIKit)
        UIApplication.shared.open(targetURL)
        #endif
    }

    // MARK: - Networking & Parsing

    private func fetchLatestAvailableUpdate() async -> AvailableUpdate? {
        let regionCode = Locale.current.region?.identifier.lowercased()
        let candidateURLs = [
            Self.lookupURL(bundleIdentifier: bundleIdentifier, countryCode: regionCode),
            Self.lookupURL(bundleIdentifier: bundleIdentifier, countryCode: nil)
        ].compactMap { $0 }

        var seenURLs = Set<URL>()
        for url in candidateURLs where seenURLs.insert(url).inserted {
            do {
                let (data, response) = try await session.data(from: url)
                guard let httpResponse = response as? HTTPURLResponse,
                      (200..<300).contains(httpResponse.statusCode) else {
                    continue
                }
                if let parsed = Self.evaluateLookupData(data, installedVersion: installedVersion) {
                    return parsed
                }
            } catch {
                // Fail silently on offline/timeout/network errors so gameplay is never affected.
                continue
            }
        }

        return nil
    }

    // MARK: - Pure Testable Helpers

    static func lookupURL(bundleIdentifier: String, countryCode: String?) -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")
        var queryItems = [URLQueryItem(name: "bundleId", value: bundleIdentifier)]
        if let countryCode, !countryCode.isEmpty {
            queryItems.append(URLQueryItem(name: "country", value: countryCode))
        }
        components?.queryItems = queryItems
        return components?.url
    }

    static func fallbackStoreURL(for bundleIdentifier: String, trackId: Int? = nil) -> URL {
        if let trackId {
            return URL(string: "https://apps.apple.com/app/id\(trackId)")!
        }
        var components = URLComponents(string: "https://apps.apple.com/search")
        components?.queryItems = [URLQueryItem(name: "term", value: bundleIdentifier)]
        return components?.url ?? URL(string: "https://apps.apple.com")!
    }

    static func evaluateLookupData(
        _ data: Data,
        installedVersion: String
    ) -> AvailableUpdate? {
        guard let decoded = try? JSONDecoder().decode(ITunesLookupResponse.self, from: data),
              let entry = decoded.results.first else {
            return nil
        }

        let storeVersion = entry.version.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !storeVersion.isEmpty,
              isVersion(storeVersion, newerThan: installedVersion) else {
            return nil
        }

        let resolvedURL: URL = {
            if let raw = entry.trackViewUrl,
               let parsed = sanitizedAppStoreURL(from: raw) {
                return parsed
            }
            return fallbackStoreURL(for: fallbackBundleIdentifier, trackId: entry.trackId)
        }()

        let trimmedNotes = entry.releaseNotes?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return AvailableUpdate(
            currentVersion: installedVersion,
            latestVersion: storeVersion,
            appStoreURL: resolvedURL,
            releaseNotes: trimmedNotes?.isEmpty == true ? nil : trimmedNotes
        )
    }

    static func sanitizedAppStoreURL(from rawURL: String) -> URL? {
        guard var components = URLComponents(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return nil
        }
        if components.scheme?.lowercased() == "http" {
            components.scheme = "https"
        }
        guard let scheme = components.scheme?.lowercased(),
              scheme == "https" || scheme == "itms-apps",
              components.host?.isEmpty == false else {
            return nil
        }
        return components.url
    }

    /// Parses numeric segments from semantic version strings such as `"2.4"`, `"v2.4.1"`, `"2.10.0-beta"`.
    static func parseVersionComponents(_ version: String) -> [Int] {
        var cleaned = version.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.lowercased().hasPrefix("v") {
            cleaned.removeFirst()
        }
        if let separatorIndex = cleaned.firstIndex(where: { $0 == "-" || $0 == "+" }) {
            cleaned = String(cleaned[..<separatorIndex])
        }
        let segments = cleaned
            .split(separator: ".")
            .map { part -> Int in
                let digits = part.prefix(while: \.isNumber)
                return Int(digits) ?? 0
            }
        return segments.isEmpty ? [0] : segments
    }

    /// Compares two version strings numerically segment-by-segment (e.g., `"2.10"` > `"2.9"`, `"2.4.1"` > `"2.4"`).
    static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        let lhs = parseVersionComponents(candidate)
        let rhs = parseVersionComponents(current)
        let maxCount = max(lhs.count, rhs.count)

        for index in 0..<maxCount {
            let leftPart = index < lhs.count ? lhs[index] : 0
            let rightPart = index < rhs.count ? rhs[index] : 0
            if leftPart != rightPart {
                return leftPart > rightPart
            }
        }
        return false
    }

    func isUpdateSuppressedByLater(latestVersion: String, now: Date = .now) -> Bool {
        guard let dismissedVersion = defaults.string(forKey: Self.dismissedVersionKey),
              let dismissedDate = defaults.object(forKey: Self.dismissedDateKey) as? Date else {
            return false
        }
        // If an even newer version arrived than the one the user dismissed, show the prompt again.
        if Self.isVersion(latestVersion, newerThan: dismissedVersion) {
            return false
        }
        return now.timeIntervalSince(dismissedDate) < Self.laterCooldown
    }
}
