import Foundation
import SwiftUI
import UIKit

#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif
#if canImport(UserMessagingPlatform)
import UserMessagingPlatform
#endif

// MARK: - AdMob Configuration

enum AdMobConfig {
    // MARK: - Arcade Games (Tap, Rush, Gravity, Ping Pong) — Rewarded Video Ad
    /// Production Rewarded Ad Unit ID for Arcade game over continuation.
    static let arcadeRewardedAdUnitID = "ca-app-pub-8075634631393674/9803471775"
    /// Official Google Test Rewarded Ad Unit ID.
    static let testArcadeRewardedAdUnitID = "ca-app-pub-3940256099942544/1712485313"

    // MARK: - Wheels Section (Every 5 Spins) — Rewarded Interstitial Ad
    /// Production Rewarded Interstitial Ad Unit ID for Wheels.
    static let wheelsAdUnitID = "ca-app-pub-8075634631393674/3191805276"
    /// Official Google Test Rewarded Interstitial Ad Unit ID.
    static let testWheelsAdUnitID = "ca-app-pub-3940256099942544/6978759866"

    // MARK: - Menu & Global Ad Frequency / Duration Settings
    /// Present a short ad every 7 times the user arrives on the Arcade home menu.
    static let menuVisitsPerAd = 7
    /// Target maximum ad duration (30s). Enforced server-side in AdMob Console by disabling "High-engagement ads".
    static let preferredMaxAdDurationSeconds = 30

    // Backward compatibility aliases
    static var rewardedAdUnitID: String { arcadeRewardedAdUnitID }
    static var productionRewardedAdUnitID: String { arcadeRewardedAdUnitID }
    static var testRewardedAdUnitID: String { testArcadeRewardedAdUnitID }
}

// MARK: - Rewarded Ad State

enum RewardedAdState: Equatable {
    case idle
    case loading
    case ready
    case presenting
    case failed(String)

    var isBusy: Bool {
        self == .loading || self == .presenting
    }
}

// MARK: - Rewarded Ad Manager
// Manages Rewarded Ads for Arcade games and Rewarded Interstitials for Wheels using modern Swift async/await APIs.

@Observable
@MainActor
final class RewardedAdManager: NSObject {
    static let shared = RewardedAdManager()

    private(set) var arcadeState: RewardedAdState = .idle
    private(set) var wheelsState: RewardedAdState = .idle
    private(set) var isPresentingAd: Bool = false
    private(set) var menuVisitCount: Int = 0
    private(set) var isPrivacyOptionsRequired: Bool = false

    /// Backward compatibility alias for arcadeState
    var state: RewardedAdState {
        get { arcadeState }
        set { arcadeState = newValue }
    }

    private var hasEarnedRewardForCurrentAd: Bool = false
    private var isSDKStarted: Bool = false

    private var onRewardEarnedHandler: (() -> Void)?
    private var onDismissedWithoutRewardHandler: (() -> Void)?

    #if canImport(GoogleMobileAds)
    private var arcadeRewardedAd: RewardedAd?
    private var wheelsRewardedInterstitialAd: RewardedInterstitialAd?
    private var wheelsFallbackRewardedAd: RewardedAd?
    private var arcadeLoadTask: Task<Void, Never>?
    private var wheelsLoadTask: Task<Void, Never>?
    #endif

    private override init() {
        super.init()
    }

    // MARK: - UMP Consent & SDK Initialization

    /// Requests Google UMP consent (GDPR/EEA/UK/US states) if required, then starts MobileAds & preloads ads.
    func requestConsentAndStartAds() {
        #if canImport(UserMessagingPlatform)
        let parameters = RequestParameters()
        ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { [weak self] requestError in
            Self.runOnMain {
                guard let self else { return }
                self.isPrivacyOptionsRequired = (ConsentInformation.shared.privacyOptionsRequirementStatus == .required)
                if requestError != nil {
                    // Proceed gracefully if offline or UMP unavailable
                    if ConsentInformation.shared.canRequestAds {
                        self.startSDKIfNeeded()
                        self.preloadAllIfNeeded()
                    }
                    return
                }

                let presenter = Self.topViewController()
                ConsentForm.loadAndPresentIfRequired(from: presenter) { [weak self] _ in
                    Self.runOnMain {
                        guard let self else { return }
                        self.isPrivacyOptionsRequired = (ConsentInformation.shared.privacyOptionsRequirementStatus == .required)
                        if ConsentInformation.shared.canRequestAds {
                            self.startSDKIfNeeded()
                            self.preloadAllIfNeeded()
                        }
                    }
                }
            }
        }
        #else
        startSDKIfNeeded()
        preloadAllIfNeeded()
        #endif
    }

    /// Presents the Google UMP Privacy Options form from Settings for EEA/UK users.
    func presentPrivacyOptionsForm() {
        #if canImport(UserMessagingPlatform)
        guard let presenter = Self.topViewController() else { return }
        ConsentForm.presentPrivacyOptionsForm(from: presenter) { [weak self] _ in
            Self.runOnMain {
                self?.isPrivacyOptionsRequired = (ConsentInformation.shared.privacyOptionsRequirementStatus == .required)
            }
        }
        #endif
    }

    func startSDKIfNeeded() {
        guard !isSDKStarted else { return }
        #if canImport(UserMessagingPlatform)
        guard ConsentInformation.shared.canRequestAds else { return }
        #endif
        isSDKStarted = true
        #if canImport(GoogleMobileAds)
        MobileAds.shared.start { _ in }
        #endif
    }

    // MARK: - Preload (Never auto-presents)

    func preloadAllIfNeeded() {
        preloadArcadeAdIfNeeded()
        preloadWheelsAdIfNeeded()
    }

    /// Preloads arcade rewarded ad (Tap, Rush, Gravity, Ping Pong, Words Clues/Extra Guess)
    func preloadArcadeAdIfNeeded() {
        startSDKIfNeeded()

        guard !isPresentingAd else { return }
        guard arcadeState != .loading && arcadeState != .ready else { return }

        #if canImport(GoogleMobileAds)
        arcadeState = .loading
        arcadeLoadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.arcadeLoadTask = nil }
            do {
                let ad = try await RewardedAd.load(with: AdMobConfig.arcadeRewardedAdUnitID, request: Request())
                self.arcadeRewardedAd = ad
                self.arcadeRewardedAd?.fullScreenContentDelegate = self
                self.arcadeState = .ready
            } catch {
                self.arcadeRewardedAd = nil
                self.arcadeState = .failed(error.localizedDescription)
            }
        }
        #else
        arcadeState = .failed(
            LanguageManager.shared.tr(
                "AdMob SDK not linked yet.",
                "SDK AdMob non lié.",
                "SDK de AdMob no vinculado."
            )
        )
        #endif
    }

    /// Preloads Wheels / Words end-of-round video ad
    func preloadWheelsAdIfNeeded() {
        startSDKIfNeeded()

        guard !isPresentingAd else { return }
        guard wheelsState != .loading && wheelsState != .ready else { return }

        #if canImport(GoogleMobileAds)
        wheelsState = .loading
        wheelsLoadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.wheelsLoadTask = nil }
            do {
                let ad = try await RewardedInterstitialAd.load(with: AdMobConfig.wheelsAdUnitID, request: Request())
                self.wheelsRewardedInterstitialAd = ad
                self.wheelsRewardedInterstitialAd?.fullScreenContentDelegate = self
                self.wheelsState = .ready
            } catch {
                // Fallback to standard RewardedAd if unit was created with Rewarded format
                do {
                    let fallbackAd = try await RewardedAd.load(with: AdMobConfig.wheelsAdUnitID, request: Request())
                    self.wheelsFallbackRewardedAd = fallbackAd
                    self.wheelsFallbackRewardedAd?.fullScreenContentDelegate = self
                    self.wheelsState = .ready
                } catch let fallbackError {
                    self.wheelsRewardedInterstitialAd = nil
                    self.wheelsFallbackRewardedAd = nil
                    self.wheelsState = .failed(fallbackError.localizedDescription)
                }
            }
        }
        #else
        wheelsState = .failed(
            LanguageManager.shared.tr(
                "AdMob SDK not linked yet.",
                "SDK AdMob non lié.",
                "SDK de AdMob no vinculado."
            )
        )
        #endif
    }

    /// Backward compatibility alias for preloadArcadeAdIfNeeded
    func preloadIfNeeded() {
        preloadArcadeAdIfNeeded()
    }

    // MARK: - Arcade Home Menu Ad Trigger (Every 5 Menu Visits)

    /// Records a visit to the Arcade home menu and returns `true` every 5th visit.
    @discardableResult
    func recordMenuVisit() -> Bool {
        menuVisitCount += 1
        return menuVisitCount > 0 && menuVisitCount % AdMobConfig.menuVisitsPerAd == 0
    }

    func resetMenuVisitCount() {
        menuVisitCount = 0
    }

    /// Call when the user lands on the Arcade home menu. Every 5th visit, presents a short ad.
    func handleMenuAppeared(isStillOnMenu: @escaping @MainActor () -> Bool) {
        preloadAllIfNeeded()
        guard recordMenuVisit() else { return }
        guard !isPresentingAd else { return }

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self, !self.isPresentingAd, isStillOnMenu() else { return }
            self.presentWheelsAd(
                onRewardEarned: {
                    self.preloadWheelsAdIfNeeded()
                },
                onDismissedWithoutReward: {
                    self.preloadWheelsAdIfNeeded()
                }
            )
        }
    }

    // MARK: - Arcade Games Ad Presentation (Tap, Rush, Gravity, Ping Pong, Words Clues/Guess)

    func presentRewardedAd(
        onRewardEarned: @escaping () -> Void,
        onDismissedWithoutReward: (() -> Void)? = nil
    ) {
        guard !isPresentingAd, arcadeState != .presenting else {
            onDismissedWithoutReward?()
            return
        }

        startSDKIfNeeded()

        #if canImport(GoogleMobileAds)
        if let ad = arcadeRewardedAd {
            presentLoadedArcadeAd(
                ad,
                onRewardEarned: onRewardEarned,
                onDismissedWithoutReward: onDismissedWithoutReward
            )
            return
        }

        Task { @MainActor [weak self] in
            guard let self else { return }

            // If an active preload is already in flight, wait for it instead of silently returning
            if let activeTask = self.arcadeLoadTask {
                await activeTask.value
            }

            if self.isPresentingAd {
                onDismissedWithoutReward?()
                return
            }

            if let loadedAd = self.arcadeRewardedAd {
                self.presentLoadedArcadeAd(
                    loadedAd,
                    onRewardEarned: onRewardEarned,
                    onDismissedWithoutReward: onDismissedWithoutReward
                )
                return
            }

            // Otherwise load now (with fallback to secondary Rewarded / RewardedInterstitial unit if primary fails)
            self.arcadeState = .loading
            do {
                let ad = try await RewardedAd.load(with: AdMobConfig.arcadeRewardedAdUnitID, request: Request())
                self.arcadeRewardedAd = ad
                self.presentLoadedArcadeAd(
                    ad,
                    onRewardEarned: onRewardEarned,
                    onDismissedWithoutReward: onDismissedWithoutReward
                )
            } catch {
                // Fallback 1: check already-cached fallback rewarded / wheels interstitial ad
                if let fallbackAd = self.wheelsFallbackRewardedAd {
                    self.presentLoadedWheelsRewardedAd(
                        fallbackAd,
                        onRewardEarned: onRewardEarned,
                        onDismissedWithoutReward: onDismissedWithoutReward
                    )
                    return
                }
                if let interstitial = self.wheelsRewardedInterstitialAd {
                    self.presentLoadedWheelsInterstitialAd(
                        interstitial,
                        onRewardEarned: onRewardEarned,
                        onDismissedWithoutReward: onDismissedWithoutReward
                    )
                    return
                }
                // Fallback 2: attempt live load of wheelsAdUnitID as RewardedAd / RewardedInterstitialAd
                do {
                    let ad = try await RewardedAd.load(with: AdMobConfig.wheelsAdUnitID, request: Request())
                    self.wheelsFallbackRewardedAd = ad
                    self.presentLoadedWheelsRewardedAd(
                        ad,
                        onRewardEarned: onRewardEarned,
                        onDismissedWithoutReward: onDismissedWithoutReward
                    )
                } catch {
                    do {
                        let ri = try await RewardedInterstitialAd.load(with: AdMobConfig.wheelsAdUnitID, request: Request())
                        self.wheelsRewardedInterstitialAd = ri
                        self.presentLoadedWheelsInterstitialAd(
                            ri,
                            onRewardEarned: onRewardEarned,
                            onDismissedWithoutReward: onDismissedWithoutReward
                        )
                    } catch let finalError {
                        self.arcadeRewardedAd = nil
                        self.arcadeState = .failed(finalError.localizedDescription)
                        onDismissedWithoutReward?()
                    }
                }
            }
        }
        #else
        arcadeState = .failed(
            LanguageManager.shared.tr(
                "Add GoogleMobileAds Swift Package in Xcode to enable rewarded videos.",
                "Ajoutez le package GoogleMobileAds dans Xcode pour activer les vidéos.",
                "Agrega el paquete GoogleMobileAds en Xcode para activar los videos."
            )
        )
        onDismissedWithoutReward?()
        #endif
    }

    // MARK: - Wheels & Session End Ad Presentation

    func presentWheelsAd(
        onRewardEarned: @escaping () -> Void,
        onDismissedWithoutReward: (() -> Void)? = nil
    ) {
        guard !isPresentingAd, wheelsState != .presenting else {
            onDismissedWithoutReward?()
            return
        }

        startSDKIfNeeded()

        #if canImport(GoogleMobileAds)
        if let ad = wheelsRewardedInterstitialAd {
            presentLoadedWheelsInterstitialAd(
                ad,
                onRewardEarned: onRewardEarned,
                onDismissedWithoutReward: onDismissedWithoutReward
            )
            return
        }

        if let ad = wheelsFallbackRewardedAd {
            presentLoadedWheelsRewardedAd(
                ad,
                onRewardEarned: onRewardEarned,
                onDismissedWithoutReward: onDismissedWithoutReward
            )
            return
        }

        Task { @MainActor [weak self] in
            guard let self else { return }

            if let activeTask = self.wheelsLoadTask {
                await activeTask.value
            }

            if self.isPresentingAd {
                onDismissedWithoutReward?()
                return
            }

            if let ad = self.wheelsRewardedInterstitialAd {
                self.presentLoadedWheelsInterstitialAd(
                    ad,
                    onRewardEarned: onRewardEarned,
                    onDismissedWithoutReward: onDismissedWithoutReward
                )
                return
            }

            if let ad = self.wheelsFallbackRewardedAd {
                self.presentLoadedWheelsRewardedAd(
                    ad,
                    onRewardEarned: onRewardEarned,
                    onDismissedWithoutReward: onDismissedWithoutReward
                )
                return
            }

            self.wheelsState = .loading
            do {
                let ad = try await RewardedInterstitialAd.load(with: AdMobConfig.wheelsAdUnitID, request: Request())
                self.wheelsRewardedInterstitialAd = ad
                self.presentLoadedWheelsInterstitialAd(
                    ad,
                    onRewardEarned: onRewardEarned,
                    onDismissedWithoutReward: onDismissedWithoutReward
                )
            } catch {
                // Fallback to standard RewardedAd
                do {
                    let fallbackAd = try await RewardedAd.load(with: AdMobConfig.wheelsAdUnitID, request: Request())
                    self.wheelsFallbackRewardedAd = fallbackAd
                    self.presentLoadedWheelsRewardedAd(
                        fallbackAd,
                        onRewardEarned: onRewardEarned,
                        onDismissedWithoutReward: onDismissedWithoutReward
                    )
                } catch let fallbackError {
                    self.wheelsState = .failed(fallbackError.localizedDescription)
                    onDismissedWithoutReward?()
                }
            }
        }
        #else
        wheelsState = .failed(
            LanguageManager.shared.tr(
                "Add GoogleMobileAds Swift Package in Xcode to enable video ads.",
                "Ajoutez le package GoogleMobileAds dans Xcode pour activer les vidéos.",
                "Agrega el paquete GoogleMobileAds en Xcode para activer los videos."
            )
        )
        onDismissedWithoutReward?()
        #endif
    }

    #if canImport(GoogleMobileAds)
    @discardableResult
    private func beginAdPresentation(
        isWheels: Bool,
        onRewardEarned: @escaping () -> Void,
        onDismissedWithoutReward: (() -> Void)?
    ) -> UIViewController? {
        guard let rootViewController = Self.topViewController() else {
            if isWheels {
                wheelsState = .failed("Unable to find active window.")
            } else {
                arcadeState = .failed("Unable to find active window.")
            }
            onDismissedWithoutReward?()
            return nil
        }

        isPresentingAd = true
        hasEarnedRewardForCurrentAd = false
        onRewardEarnedHandler = onRewardEarned
        onDismissedWithoutRewardHandler = onDismissedWithoutReward
        if isWheels {
            wheelsState = .presenting
        } else {
            arcadeState = .presenting
        }
        return rootViewController
    }

    private func presentLoadedArcadeAd(
        _ ad: RewardedAd,
        onRewardEarned: @escaping () -> Void,
        onDismissedWithoutReward: (() -> Void)?
    ) {
        guard let rootViewController = beginAdPresentation(
            isWheels: false,
            onRewardEarned: onRewardEarned,
            onDismissedWithoutReward: onDismissedWithoutReward
        ) else { return }

        arcadeRewardedAd = nil
        ad.fullScreenContentDelegate = self
        ad.present(from: rootViewController) { [weak self] in
            Self.runOnMain {
                self?.markRewardEarned()
            }
        }
    }

    private func presentLoadedWheelsInterstitialAd(
        _ ad: RewardedInterstitialAd,
        onRewardEarned: @escaping () -> Void,
        onDismissedWithoutReward: (() -> Void)?
    ) {
        guard let rootViewController = beginAdPresentation(
            isWheels: true,
            onRewardEarned: onRewardEarned,
            onDismissedWithoutReward: onDismissedWithoutReward
        ) else { return }

        wheelsRewardedInterstitialAd = nil
        ad.fullScreenContentDelegate = self
        ad.present(from: rootViewController) { [weak self] in
            Self.runOnMain {
                self?.markRewardEarned()
            }
        }
    }

    private func presentLoadedWheelsRewardedAd(
        _ ad: RewardedAd,
        onRewardEarned: @escaping () -> Void,
        onDismissedWithoutReward: (() -> Void)?
    ) {
        guard let rootViewController = beginAdPresentation(
            isWheels: true,
            onRewardEarned: onRewardEarned,
            onDismissedWithoutReward: onDismissedWithoutReward
        ) else { return }

        wheelsFallbackRewardedAd = nil
        ad.fullScreenContentDelegate = self
        ad.present(from: rootViewController) { [weak self] in
            Self.runOnMain {
                self?.markRewardEarned()
            }
        }
    }
    #endif

    private nonisolated static func runOnMain(_ block: @escaping @MainActor () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                block()
            }
        } else {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    block()
                }
            }
        }
    }

    // MARK: - Reward & Lifecycle State Helpers (Internal for Unit Testing)

    @discardableResult
    func markRewardEarned() -> Bool {
        guard isPresentingAd, !hasEarnedRewardForCurrentAd else {
            return false
        }
        hasEarnedRewardForCurrentAd = true
        return true
    }

    func completePresentation(didFailToPresent: Bool = false, errorMessage: String? = nil) {
        let earned = !didFailToPresent && hasEarnedRewardForCurrentAd
        let rewardHandler = onRewardEarnedHandler
        let dismissHandler = onDismissedWithoutRewardHandler

        isPresentingAd = false
        hasEarnedRewardForCurrentAd = false
        onRewardEarnedHandler = nil
        onDismissedWithoutRewardHandler = nil

        #if canImport(GoogleMobileAds)
        if arcadeState == .presenting { arcadeState = .idle }
        if wheelsState == .presenting { wheelsState = .idle }
        #endif

        if didFailToPresent {
            let msg = errorMessage ?? "Ad failed to present."
            arcadeState = .failed(msg)
            wheelsState = .failed(msg)
            dismissHandler?()
        } else {
            if arcadeRewardedAd == nil { arcadeState = .idle }
            if wheelsRewardedInterstitialAd == nil && wheelsFallbackRewardedAd == nil { wheelsState = .idle }
            if earned {
                rewardHandler?()
            } else {
                dismissHandler?()
            }
            // Keep ads preloaded for the next clue or end-of-round moment
            preloadAllIfNeeded()
        }
    }

    func beginTestPresentation(
        onRewardEarned: @escaping () -> Void,
        onDismissedWithoutReward: (() -> Void)? = nil
    ) -> Bool {
        guard !isPresentingAd else { return false }
        isPresentingAd = true
        hasEarnedRewardForCurrentAd = false
        arcadeState = .presenting
        wheelsState = .presenting
        onRewardEarnedHandler = onRewardEarned
        onDismissedWithoutRewardHandler = onDismissedWithoutReward
        return true
    }

    private static func topViewController() -> UIViewController? {
        guard let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
              let root = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController
                ?? windowScene.windows.first?.rootViewController
        else {
            return nil
        }

        var top = root
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}

#if canImport(GoogleMobileAds)
extension RewardedAdManager: FullScreenContentDelegate {
    nonisolated func ad(
        _ ad: FullScreenPresentingAd,
        didFailToPresentFullScreenContentWithError error: Error
    ) {
        Self.runOnMain { [weak self] in
            self?.completePresentation(
                didFailToPresent: true,
                errorMessage: error.localizedDescription
            )
        }
    }

    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Self.runOnMain { [weak self] in
            self?.completePresentation(didFailToPresent: false)
        }
    }
}
#endif
