import Foundation
import UIKit

enum SpotifyInstallState: Equatable {
    case installed
    case notInstalled
    case unknownMissingQueryScheme
}

struct SpotifyInstallChecker {
    private static let querySchemeInfoKey = "LSApplicationQueriesSchemes"
    // Apps linked on iOS 15+ are limited to 50 entries in LSApplicationQueriesSchemes;
    // schemes beyond the first 50 behave as undeclared for canOpenURL(_:).
    private static let maxQueriedSchemesCount = 50
    // Check `spotify` first (documented by Spotify's iOS SDK for install checks),
    // and also support `spotify-action` (used internally by authorizeAndPlayURI).
    private static let candidateSchemes = ["spotify", "spotify-action"]

    /// Resolves whether the Spotify app is installed by verifying that a Spotify URL scheme is
    /// declared within Apple's `LSApplicationQueriesSchemes` limit before trusting `canOpenURL`.
    static func resolveInstallState(
        queriedSchemes: [String]?,
        canOpenURL: (URL) -> Bool
    ) -> SpotifyInstallState {
        let effectiveSchemes = Array((queriedSchemes ?? []).prefix(maxQueriedSchemesCount))
        let exactSchemes = Set(effectiveSchemes)
        let lowercasedSchemes = Set(effectiveSchemes.map { $0.lowercased() })

        let declaredCandidates = candidateSchemes.filter { lowercasedSchemes.contains($0) }
        guard !declaredCandidates.isEmpty else {
            return .unknownMissingQueryScheme
        }

        for scheme in declaredCandidates {
            if let url = URL(string: "\(scheme):"), canOpenURL(url) {
                return .installed
            }
        }

        // Only trust a negative canOpenURL result when at least one candidate scheme is
        // declared in exact lowercase, avoiding false `.notInstalled` on casing mismatches.
        let hasExactLowercaseCandidate = declaredCandidates.contains { exactSchemes.contains($0) }
        return hasExactLowercaseCandidate ? .notInstalled : .unknownMissingQueryScheme
    }

    /// Resolves Spotify install state against the bundle's `Info.plist` and `UIApplication`.
    static func currentInstallState(
        bundle: Bundle = .main,
        application: UIApplication = .shared
    ) -> SpotifyInstallState {
        let queriedSchemes = bundle.object(forInfoDictionaryKey: querySchemeInfoKey) as? [String]
        return resolveInstallState(queriedSchemes: queriedSchemes) { url in
            application.canOpenURL(url)
        }
    }
}
