import SwiftUI
import Combine
import UIKit

// MARK: - Horizontal Shake GeometryEffect

private struct WordsHorizontalShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let offset = -7.0 * sin(animatableData * .pi * 4.0) * max(0, 1.0 - animatableData * 0.65)
        return ProjectionTransform(CGAffineTransform(translationX: offset, y: 0))
    }
}

// MARK: - Controlled 8-Bit Pixel Celebration Particle Burst

private struct WordsPixelCelebrationView: View {
    let triggerID: UUID
    let palette: WordsPaletteTheme

    private struct Particle {
        let vx: Double
        let vy: Double
        let size: Double
        let colorIndex: Int
        let spin: Double
    }

    private let particles: [Particle] = {
        var rng: UInt64 = 0x9E37_79B9_7F4A_7C15
        func nextUnit() -> Double {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            return Double((rng >> 32) & 0xFFFF_FFFF) / Double(UInt32.max)
        }
        var items: [Particle] = []
        items.reserveCapacity(42)
        for i in 0..<42 {
            let angle = (Double(i) / 42.0) * (.pi * 2.0) + (nextUnit() - 0.5) * 0.25
            let speed = 95.0 + nextUnit() * 185.0
            let vx = cos(angle) * speed
            let vy = sin(angle) * speed - 70.0
            let sz = 4.5 + Double(Int(nextUnit() * 3.0)) * 2.0
            items.append(Particle(vx: vx, vy: vy, size: sz, colorIndex: i % 4, spin: (nextUnit() - 0.5) * 5.0))
        }
        return items
    }()

    @State private var startTime: Date = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(startTime)
            Canvas { context, size in
                guard elapsed >= 0 && elapsed < 1.35 else { return }
                let cx = size.width * 0.5
                let cy = size.height * 0.36
                let gravity = 340.0
                let fade = max(0.0, 1.0 - max(0.0, elapsed - 0.55) / 0.80)

                let colors: [Color] = [
                    palette.correctColor,
                    palette.specialEffectColor,
                    palette.presentColor,
                    palette.highlightColor
                ]

                for p in particles {
                    let x = cx + p.vx * elapsed
                    let y = cy + p.vy * elapsed + 0.5 * gravity * elapsed * elapsed
                    let s = p.size * (0.65 + 0.35 * fade)
                    let rect = CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s)
                    context.opacity = fade
                    context.fill(Path(rect), with: .color(colors[p.colorIndex]))
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            startTime = Date()
        }
        .onChange(of: triggerID) { _, _ in
            startTime = Date()
        }
    }
}

// MARK: - WORDS ViewModel

@Observable
@MainActor
final class WordsViewModel {
    private let engine = WordsSessionEngine()

    let palette: WordsPaletteTheme = .midnightAmethyst

    var mode: WordsGameMode = .arcade
    var difficulty: WordsDifficulty = WordsPersistence.shared.savedDifficulty
    var isTimedArcadeEnabled: Bool = WordsPersistence.shared.savedTimedArcade

    // Grid & Keyboard Published Mirrors
    var rows: [WordsEvaluatedRow] = []
    var currentInput: [Character] = []
    var displayedKeyboardStates: [Character: WordsLetterFeedback] = [:]
    var status: WordsRoundStatus = .playing

    // Animation States
    var isRevealingSubmission: Bool = false
    var revealingRowIndex: Int? = nil
    var revealedColumnsInActiveRow: Set<Int> = []
    var flippingColumnInActiveRow: Int? = nil
    var poppedTileCoordinate: (row: Int, col: Int)? = nil
    var winningBounceRowIndex: Int? = nil
    var winningBounceColumns: Set<Int> = []
    var celebrationTriggerID: UUID? = nil
    var shakeTrigger: CGFloat = 0
    var warningHighlightActive: Bool = false

    // Banner & Mascot
    var mascotMood: MascotMood = .happy
    var bannerText: String = LanguageManager.shared.tr(
        "GUESS THE 5-LETTER WORD",
        "DEVINEZ LE MOT DE 5 LETTRES",
        "ADIVINA LA PALABRA DE 5 LETRAS"
    )
    var isBannerWarning: Bool = false

    // Scores, Timers & Modals
    var arcadeScore: Int = 0
    var arcadeRound: Int = 1
    var dailyPuzzleNumber: Int = 1
    var dailyDateKey: String = ""
    var remainingSeconds: TimeInterval = 0
    var stats: WordsStats = WordsPersistence.shared.loadStats()
    var maxAttemptsAllowed: Int = WordsEvaluator.maxAttempts
    var revealedClues: [Int: Character] = [:]
    var extraGuessesGranted: Int = 0
    var clueFeedbackMessage: String? = nil
    var isRequestingRewardedAd: Bool = false

    var hasShownInitialHelp: Bool = false
    var showModeSetup: Bool = false
    var showClueOverlay: Bool = false
    var showExtraGuessOfferOverlay: Bool = false
    var showHelpSheet: Bool = false
    var showResultOverlay: Bool = false
    var isPaused: Bool = false

    private var animationToken: UUID = UUID()
    private var bannerResetGeneration: Int = 0
    private var lastClockTick: Date = Date()
    private var isForegroundActive: Bool = true

    init() {
        RewardedAdManager.shared.preloadAllIfNeeded()
        startArcadeMode(
            difficulty: WordsPersistence.shared.savedDifficulty,
            timed: WordsPersistence.shared.savedTimedArcade,
            playSound: false
        )
    }

    // MARK: - Mode Launchers

    func startDailyMode(playStartupSound: Bool = true) {
        cancelPendingAnimations()
        engine.startDailyChallenge()
        syncFromEngine(syncKeyboardImmediately: true)
        showModeSetup = false
        isPaused = false

        if engine.isDailyAlreadyCompletedPriorToOpen {
            if case .won(let attempts, _) = status {
                mascotMood = .happy
                bannerText = LanguageManager.shared.tr(
                    "DAILY #\(dailyPuzzleNumber) SOLVED IN \(attempts)/6!",
                    "QUOTIDIEN #\(dailyPuzzleNumber) RÉSOLU EN \(attempts)/6 !",
                    "¡DIARIO #\(dailyPuzzleNumber) RESUELTO EN \(attempts)/6!"
                )
            } else if case .lost(let answer) = status {
                mascotMood = .wow
                bannerText = LanguageManager.shared.tr(
                    "TODAY'S WORD: \(answer)",
                    "MOT DU JOUR : \(answer)",
                    "PALABRA DE HOY: \(answer)"
                )
            }
            showResultOverlay = true
        } else {
            mascotMood = .happy
            bannerText = defaultBannerForCurrentState()
            showResultOverlay = false
            if playStartupSound {
                WordsAudioController.shared.play(.newRound)
            }
        }
    }

    func startArcadeMode(
        difficulty: WordsDifficulty,
        timed: Bool,
        playSound: Bool = true
    ) {
        cancelPendingAnimations()
        engine.startArcadeRun(difficulty: difficulty, timed: timed)
        syncFromEngine(syncKeyboardImmediately: true)
        showModeSetup = false
        showResultOverlay = false
        showClueOverlay = false
        showExtraGuessOfferOverlay = false
        isPaused = false
        mascotMood = .happy
        bannerText = defaultBannerForCurrentState()
        lastClockTick = Date()
        if playSound { WordsAudioController.shared.play(.newRound) }
    }

    func advanceToNextArcadePuzzle() {
        cancelPendingAnimations()
        engine.advanceNextArcadeRound()
        syncFromEngine(syncKeyboardImmediately: true)
        showResultOverlay = false
        isPaused = false
        mascotMood = .happy
        bannerText = LanguageManager.shared.tr(
            "ROUND \(arcadeRound) • KEEP IT GOING!",
            "MANCHE \(arcadeRound) • CONTINUEZ !",
            "¡RONDA \(arcadeRound) • SIGUE ASÍ!"
        )
        lastClockTick = Date()
        WordsAudioController.shared.play(.newRound)
    }

    // MARK: - Lifecycle & Timer

    func pauseGame() {
        guard !status.isTerminal, !showModeSetup, !isPaused else { return }
        isPaused = true
        lastClockTick = Date()
    }

    func resumeGame() {
        guard isPaused else { return }
        isPaused = false
        lastClockTick = Date()
    }

    func handleScenePhase(_ phase: ScenePhase) {
        isForegroundActive = (phase == .active)
        lastClockTick = Date()
        if phase != .active {
            if engine.isTimerActive {
                pauseGame()
            }
        } else if mode == .daily {
            // Handle midnight rollover automatically when returning to Daily mode
            let currentInfo = WordsDictionary.dailyKeyAndIndex()
            if currentInfo.dateKey != dailyDateKey && !isRevealingSubmission {
                startDailyMode(playStartupSound: false)
            }
        }
    }

    func tickTimerIfNeeded(now: Date, reduceMotion: Bool) {
        let elapsed = now.timeIntervalSince(lastClockTick)
        lastClockTick = now
        guard isForegroundActive,
              !isPaused,
              !showModeSetup,
              !showHelpSheet,
              !showClueOverlay,
              !showExtraGuessOfferOverlay,
              !isRequestingRewardedAd,
              !isRevealingSubmission,
              engine.isTimerActive,
              elapsed > 0, elapsed < 2.0 else { return }

        let didExpire = engine.tickTimer(elapsed: elapsed)
        remainingSeconds = engine.remainingSeconds
        if didExpire {
            syncFromEngine(syncKeyboardImmediately: true)
            WordsAudioController.shared.play(.gameOver)
            presentSessionAd(token: animationToken)
            HapticsManager.shared.error()
            mascotMood = .sad
            isBannerWarning = true
            bannerText = LanguageManager.shared.tr(
                "TIME'S UP! WORD WAS \(engine.targetWord)",
                "TEMPS ÉCOULÉ ! MOT : \(engine.targetWord)",
                "¡TIEMPO AGOTADO! ERA \(engine.targetWord)"
            )
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: reduceMotion ? 200_000_000 : 650_000_000)
                self?.showResultOverlay = true
            }
        }
    }

    // MARK: - Keyboard Actions

    func tapLetter(_ ch: Character, reduceMotion: Bool) {
        guard canAcceptInput else { return }
        let upperChar = Character(String(ch).uppercased())
        guard displayedKeyboardStates[upperChar] != .absent,
              engine.keyboardStates[upperChar] != .absent else { return }
        guard engine.appendLetter(ch) else { return }

        currentInput = engine.currentInput
        let activeRow = rows.count
        let activeCol = max(0, currentInput.count - 1)

        WordsAudioController.shared.play(.letterEntered)
        HapticsManager.shared.lightTap()

        if isBannerWarning {
            isBannerWarning = false
            bannerText = defaultBannerForCurrentState()
        }

        guard !reduceMotion else { return }
        poppedTileCoordinate = (activeRow, activeCol)
        let captured = (activeRow, activeCol)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard let self,
                  let currentPop = self.poppedTileCoordinate,
                  currentPop.row == captured.0 && currentPop.col == captured.1 else { return }
            self.poppedTileCoordinate = nil
        }
    }

    func tapDelete() {
        guard canAcceptInput else { return }
        guard engine.deleteLastLetter() else { return }
        currentInput = engine.currentInput
        WordsAudioController.shared.play(.letterDeleted)
        HapticsManager.shared.selection()
        if isBannerWarning {
            isBannerWarning = false
            bannerText = defaultBannerForCurrentState()
        }
    }

    func tapSubmit(reduceMotion: Bool) {
        guard canAcceptInput else { return }

        let preSubmitKeyboard = displayedKeyboardStates
        let result = engine.submitCurrentGuess(deferLossForExtraGuessOffer: true)

        switch result {
        case .failure(let rejection):
            triggerInvalidGuessFeedback(for: rejection, reduceMotion: reduceMotion)

        case .success(let evaluatedRow):
            WordsAudioController.shared.play(.guessSubmitted)
            HapticsManager.shared.mediumImpact()

            rows = engine.rows
            currentInput = engine.currentInput
            let submittedRowIndex = rows.count - 1
            let postStatus = engine.status
            let updatedKeyboard = engine.keyboardStates
            stats = engine.stats
            arcadeScore = engine.arcadeScore
            displayedKeyboardStates = preSubmitKeyboard

            animateSubmittedRow(
                rowIndex: submittedRowIndex,
                evaluatedRow: evaluatedRow,
                resultingStatus: postStatus,
                updatedKeyboard: updatedKeyboard,
                reduceMotion: reduceMotion
            )
        }
    }

    var canAcceptInput: Bool {
        !isRevealingSubmission && status == .playing && !isPaused && !showModeSetup && !showClueOverlay && !showExtraGuessOfferOverlay && !showResultOverlay
    }

    var canRequestClueOrExtraGuess: Bool {
        !isRevealingSubmission && !status.isTerminal && !isPaused && !showModeSetup && !showResultOverlay && (engine.canRevealMoreClues || engine.canGrantExtraGuess)
    }

    var canRevealMoreClues: Bool {
        engine.canRevealMoreClues
    }

    var canGrantExtraGuess: Bool {
        engine.canGrantExtraGuess
    }

    // MARK: - Clue & Extra Guess (Watch Rewarded Ad)

    func openClueSheet() {
        guard !isRevealingSubmission, !status.isTerminal else { return }
        clueFeedbackMessage = nil
        RewardedAdManager.shared.preloadArcadeAdIfNeeded()
        showClueOverlay = true
    }

    func watchAdForClue() {
        guard !isRequestingRewardedAd, engine.canRevealMoreClues else { return }
        clueFeedbackMessage = nil
        isRequestingRewardedAd = true

        RewardedAdManager.shared.presentRewardedAd(
            onRewardEarned: { [weak self] in
                guard let self else { return }
                self.isRequestingRewardedAd = false
                RewardedAdManager.shared.preloadArcadeAdIfNeeded()
                if let clue = self.engine.revealNextClue() {
                    self.syncFromEngine(syncKeyboardImmediately: true)
                    self.showClueOverlay = false
                    WordsAudioController.shared.play(.correctLetter)
                    HapticsManager.shared.success()
                    self.mascotMood = .happy
                    self.isBannerWarning = false
                    let pos = clue.index + 1
                    self.bannerText = LanguageManager.shared.tr(
                        "CLUE: SPOT \(pos) IS \(clue.letter)!",
                        "INDICE : LETTRE \(pos) = \(clue.letter) !",
                        "¡PISTA: LETRA \(pos) ES \(clue.letter)!"
                    )
                }
            },
            onDismissedWithoutReward: { [weak self] in
                guard let self else { return }
                self.isRequestingRewardedAd = false
                RewardedAdManager.shared.preloadArcadeAdIfNeeded()
                self.clueFeedbackMessage = LanguageManager.shared.tr(
                    "Finish watching the video ad to unlock a clue, or try again once the ad finishes loading.",
                    "Regardez la vidéo jusqu'au bout pour débloquer un indice, ou réessayez.",
                    "Mira el video completo para obtener una pista o inténtalo de nuevo."
                )
            }
        )
    }

    func watchAdForExtraGuess() {
        guard !isRequestingRewardedAd, engine.canGrantExtraGuess else { return }
        clueFeedbackMessage = nil
        isRequestingRewardedAd = true

        RewardedAdManager.shared.presentRewardedAd(
            onRewardEarned: { [weak self] in
                guard let self else { return }
                self.isRequestingRewardedAd = false
                RewardedAdManager.shared.preloadArcadeAdIfNeeded()
                if self.engine.grantExtraGuess() {
                    self.syncFromEngine(syncKeyboardImmediately: true)
                    self.showClueOverlay = false
                    self.showExtraGuessOfferOverlay = false
                    WordsAudioController.shared.play(.newRound)
                    HapticsManager.shared.success()
                    self.mascotMood = .happy
                    self.isBannerWarning = false
                    self.bannerText = LanguageManager.shared.tr(
                        "+1 EXTRA GUESS UNLOCKED! GOOD LUCK!",
                        "+1 ESSAI BONUS DÉBLOQUÉ !",
                        "¡+1 INTENTO EXTRA DESBLOQUEADO!"
                    )
                }
            },
            onDismissedWithoutReward: { [weak self] in
                guard let self else { return }
                self.isRequestingRewardedAd = false
                RewardedAdManager.shared.preloadArcadeAdIfNeeded()
                self.clueFeedbackMessage = LanguageManager.shared.tr(
                    "Finish watching the video ad to get an extra guess, or try again in a moment.",
                    "Terminez la vidéo pour obtenir un essai bonus ou réessayez.",
                    "Termina el video para obtener un intento extra o inténtalo en un momento."
                )
            }
        )
    }

    func declineExtraGuessOffer() {
        showExtraGuessOfferOverlay = false
        clueFeedbackMessage = nil
        engine.declineExtraGuessAndFinishLoss()
        syncFromEngine(syncKeyboardImmediately: true)
        handlePostRevealOutcome(resultingStatus: engine.status, reduceMotion: true, token: animationToken)
    }

    // MARK: - Staggered Tile Reveal & Celebrations

    private func animateSubmittedRow(
        rowIndex: Int,
        evaluatedRow: WordsEvaluatedRow,
        resultingStatus: WordsRoundStatus,
        updatedKeyboard: [Character: WordsLetterFeedback],
        reduceMotion: Bool
    ) {
        let token = animationToken

        if reduceMotion {
            displayedKeyboardStates = updatedKeyboard
            status = resultingStatus
            handlePostRevealOutcome(resultingStatus: resultingStatus, reduceMotion: true, token: token)
            return
        }

        isRevealingSubmission = true
        revealingRowIndex = rowIndex
        revealedColumnsInActiveRow = []
        flippingColumnInActiveRow = nil

        Task { @MainActor [weak self] in
            for col in 0..<WordsEvaluator.wordLength {
                guard let self, self.animationToken == token else { return }
                withAnimation(.easeIn(duration: 0.11)) {
                    self.flippingColumnInActiveRow = col
                }
                try? await Task.sleep(nanoseconds: 110_000_000)
                guard self.animationToken == token else { return }

                self.revealedColumnsInActiveRow.insert(col)
                let fb = evaluatedRow.feedbacks[col]
                switch fb {
                case .correct:
                    WordsAudioController.shared.play(.correctLetter)
                    HapticsManager.shared.lightTap()
                case .present:
                    WordsAudioController.shared.play(.presentLetter)
                default:
                    WordsAudioController.shared.play(.wrongLetter)
                }

                withAnimation(.easeOut(duration: 0.12)) {
                    self.flippingColumnInActiveRow = nil
                }
                try? await Task.sleep(nanoseconds: 95_000_000)
            }

            guard let self, self.animationToken == token else { return }
            self.isRevealingSubmission = false
            self.revealingRowIndex = nil
            self.revealedColumnsInActiveRow = []
            self.flippingColumnInActiveRow = nil
            self.displayedKeyboardStates = updatedKeyboard
            self.status = resultingStatus

            self.handlePostRevealOutcome(resultingStatus: resultingStatus, reduceMotion: false, token: token)
        }
    }

    private func handlePostRevealOutcome(
        resultingStatus: WordsRoundStatus,
        reduceMotion: Bool,
        token: UUID
    ) {
        switch resultingStatus {
        case .playing:
            let lastRow = rows.last
            let greens = lastRow?.feedbacks.filter { $0 == .correct }.count ?? 0
            let yellows = lastRow?.feedbacks.filter { $0 == .present }.count ?? 0
            if greens >= 3 {
                mascotMood = .wow
                bannerText = LanguageManager.shared.tr(
                    "SO CLOSE! \(greens) LETTERS LOCKED IN!",
                    "SI PROCHE ! \(greens) LETTRES TROUVÉES !",
                    "¡MUY CERCA! ¡\(greens) LETRAS FIJAS!"
                )
            } else if greens + yellows >= 2 {
                mascotMood = .happy
                bannerText = LanguageManager.shared.tr(
                    "NICE CLUES! \(engine.attemptsRemaining) ATTEMPTS LEFT",
                    "BONS INDICES ! \(engine.attemptsRemaining) ESSAIS RESTANTS",
                    "¡BUENAS PISTAS! QUEDAN \(engine.attemptsRemaining) INTENTOS"
                )
            } else {
                mascotMood = .happy
                bannerText = defaultBannerForCurrentState()
            }

        case .awaitingExtraGuessOffer:
            WordsAudioController.shared.play(.wrongLetter)
            HapticsManager.shared.warning()
            mascotMood = .wow
            isBannerWarning = true
            bannerText = LanguageManager.shared.tr(
                "OUT OF ATTEMPTS! WATCH AD FOR +1 GUESS?",
                "PLUS D'ESSAIS ! VIDÉO POUR +1 ESSAI ?",
                "¡SIN INTENTOS! ¿VER ANUNCIO PARA +1?"
            )
            clueFeedbackMessage = nil
            RewardedAdManager.shared.preloadArcadeAdIfNeeded()
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: reduceMotion ? 150_000_000 : 450_000_000)
                guard let self, self.animationToken == token else { return }
                self.showExtraGuessOfferOverlay = true
            }

        case .won(let attempts, let points):
            WordsAudioController.shared.play(.correctWord)
            presentSessionAd(token: token)
            HapticsManager.shared.success()
            mascotMood = .happy
            isBannerWarning = false
            do {
                bannerText = LanguageManager.shared.tr(
                    "SOLVED IN \(attempts)/6 • +\(points) PTS!",
                    "RÉSOLU EN \(attempts)/6 • +\(points) PTS !",
                    "¡RESUELTO EN \(attempts)/6 • +\(points) PTS!"
                )
            }

            if !reduceMotion {
                celebrationTriggerID = UUID()
                let winRow = max(0, rows.count - 1)
                winningBounceRowIndex = winRow
                Task { @MainActor [weak self] in
                    for col in 0..<5 {
                        guard let self, self.animationToken == token else { return }
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.52)) {
                            _ = self.winningBounceColumns.insert(col)
                        }
                        try? await Task.sleep(nanoseconds: 65_000_000)
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
                            _ = self.winningBounceColumns.remove(col)
                        }
                    }
                    try? await Task.sleep(nanoseconds: 650_000_000)
                    guard let self, self.animationToken == token else { return }
                    self.winningBounceRowIndex = nil
                    self.showResultOverlay = true
                }
            } else {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    guard let self, self.animationToken == token else { return }
                    self.showResultOverlay = true
                }
            }

        case .lost(let answer):
            WordsAudioController.shared.play(.gameOver)
            presentSessionAd(token: token)
            HapticsManager.shared.error()
            mascotMood = .wow
            isBannerWarning = false
            bannerText = LanguageManager.shared.tr(
                "THE WORD WAS \(answer)",
                "LE MOT ÉTAIT \(answer)",
                "LA PALABRA ERA \(answer)"
            )
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: reduceMotion ? 300_000_000 : 800_000_000)
                guard let self, self.animationToken == token else { return }
                self.showResultOverlay = true
            }
        }
    }

    private func triggerInvalidGuessFeedback(for rejection: WordsGuessRejection, reduceMotion: Bool) {
        WordsAudioController.shared.play(.wrongLetter)
        HapticsManager.shared.warning()
        mascotMood = .wow
        isBannerWarning = true

        switch rejection {
        case .incompleteWord:
            bannerText = LanguageManager.shared.tr(
                "ENTER ALL 5 LETTERS",
                "ENTREZ 5 LETTRES",
                "ESCRIBE LAS 5 LETRAS"
            )
        case .notInDictionary:
            bannerText = LanguageManager.shared.tr(
                "NOT IN WORD LIST",
                "MOT NON RECONNU",
                "NO ESTÁ EN EL DICCIONARIO"
            )
        case .roundAlreadyFinished:
            return
        }

        if !reduceMotion {
            withAnimation(.linear(duration: 0.36)) {
                shakeTrigger += 1
            }
        }
        warningHighlightActive = true
        bannerResetGeneration += 1
        let gen = bannerResetGeneration

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 420_000_000)
            self?.warningHighlightActive = false
            try? await Task.sleep(nanoseconds: 1_450_000_000)
            guard let self, self.bannerResetGeneration == gen, !self.status.isTerminal else { return }
            self.isBannerWarning = false
            self.mascotMood = .happy
            self.bannerText = self.defaultBannerForCurrentState()
        }
    }

    // MARK: - Helpers

    /// Plays a video ad once at the end of every WORDS session (round).
    private func presentSessionAd(token: UUID) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard let self, self.animationToken == token, self.status.isTerminal else { return }
            RewardedAdManager.shared.presentWheelsAd(
                onRewardEarned: { RewardedAdManager.shared.preloadWheelsAdIfNeeded() },
                onDismissedWithoutReward: { RewardedAdManager.shared.preloadWheelsAdIfNeeded() }
            )
        }
    }

    func formattedTimer(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        let m = total / 60
        let s = total % 60
        return String(format: "%02d:%02d", m, s)
    }

    func nextDailyCountdownString(now: Date = Date()) -> String {
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: now)
        guard let nextMidnight = cal.date(byAdding: .day, value: 1, to: startOfToday) else {
            return "00:00:00"
        }
        let remaining = max(0, Int(nextMidnight.timeIntervalSince(now)))
        let h = remaining / 3600
        let m = (remaining % 3600) / 60
        let s = remaining % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    var targetAnswerForReveal: String {
        engine.targetWord
    }

    private func defaultBannerForCurrentState() -> String {
        switch mode {
        case .daily:
            return LanguageManager.shared.tr(
                "TAP MODE ▾ TO SWITCH TO ARCADE",
                "TOUCHEZ MODE ▾ POUR PASSER EN ARCADE",
                "TOCA MODO ▾ PARA CAMBIAR A ARCADE"
            )
        case .arcade:
            return "\(difficulty.localizedTitle.uppercased()) • \(LanguageManager.shared.tr("GUESS THE 5-LETTER WORD", "DEVINEZ LE MOT", "ADIVINA LA PALABRA"))"
        }
    }

    private func cancelPendingAnimations() {
        animationToken = UUID()
        isRevealingSubmission = false
        revealingRowIndex = nil
        revealedColumnsInActiveRow = []
        flippingColumnInActiveRow = nil
        poppedTileCoordinate = nil
        winningBounceRowIndex = nil
        winningBounceColumns = []
        celebrationTriggerID = nil
        isBannerWarning = false
        warningHighlightActive = false
    }

    private func syncFromEngine(syncKeyboardImmediately: Bool) {
        mode = engine.mode
        difficulty = engine.difficulty
        isTimedArcadeEnabled = engine.isTimedArcadeEnabled
        rows = engine.rows
        currentInput = engine.currentInput
        status = engine.status
        arcadeScore = engine.arcadeScore
        arcadeRound = engine.arcadeRound
        dailyPuzzleNumber = engine.dailyPuzzleNumber
        dailyDateKey = engine.dailyDateKey
        remainingSeconds = engine.remainingSeconds
        stats = engine.stats
        maxAttemptsAllowed = engine.maxAttemptsForCurrentRound
        revealedClues = engine.revealedClues
        extraGuessesGranted = engine.extraGuessesGranted
        if syncKeyboardImmediately {
            displayedKeyboardStates = engine.keyboardStates
        }
    }
}

// MARK: - WORDS Main View

struct WordsView: View {
    let onExit: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel = WordsViewModel()

    // Mode Setup Draft State
    @State private var draftMode: WordsGameMode = .arcade
    @State private var draftDifficulty: WordsDifficulty = .normal
    @State private var draftTimedArcade: Bool = false

    private let clockTimer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    private let qwertyRow1: [Character] = Array("QWERTYUIOP")
    private let qwertyRow2: [Character] = Array("ASDFGHJKL")
    private let qwertyRow3: [Character] = Array("ZXCVBNM")

    var body: some View {
        let theme = viewModel.palette

        ZStack {
            // Pixel-Arcade Dark Gradient Foundation
            LinearGradient(
                colors: [
                    theme.backgroundSecondary,
                    theme.backgroundPrimary,
                    theme.backgroundPrimary
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                let safeHeight = geo.size.height
                let safeWidth = geo.size.width
                let isCompactHeight = safeHeight < 710

                let keyHeight: CGFloat = isCompactHeight ? 42 : 47
                let keyRowSpacing: CGFloat = isCompactHeight ? 6 : 7
                let keyboardTotalHeight: CGFloat = keyHeight * 3 + keyRowSpacing * 2
                let headerAndBannerHeight: CGFloat = isCompactHeight ? 98 : 114
                let footerHeight: CGFloat = isCompactHeight ? 34 : 40
                let verticalGaps: CGFloat = isCompactHeight ? 24 : 34

                let availableGridHeight = max(210, safeHeight - headerAndBannerHeight - keyboardTotalHeight - footerHeight - verticalGaps)
                let rowCount = max(WordsEvaluator.maxAttempts, viewModel.maxAttemptsAllowed)
                let gridSpacing: CGFloat = rowCount > 6 ? 5 : (isCompactHeight ? 6 : 7)
                let maxTileByHeight = (availableGridHeight - gridSpacing * CGFloat(rowCount - 1)) / CGFloat(rowCount)
                let maxTileByWidth = (min(safeWidth - 36, 360) - gridSpacing * 4) / 5.0
                let tileSize = floor(max(36, min(58, min(maxTileByHeight, maxTileByWidth))))

                VStack(spacing: isCompactHeight ? 5 : 9) {
                    headerBar

                    mascotAndSubtitleBar(compact: isCompactHeight)

                    if !viewModel.revealedClues.isEmpty && !viewModel.status.isTerminal {
                        revealedClueBar
                    }

                    Spacer(minLength: 0)

                    wordGrid(tileSize: tileSize, spacing: gridSpacing)

                    Spacer(minLength: 0)

                    qwertyKeyboard(
                        containerWidth: safeWidth - 16,
                        keyHeight: keyHeight,
                        rowSpacing: keyRowSpacing
                    )

                    footerBar
                }
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Controlled 8-bit Pixel Explosion on Win
            if let trigger = viewModel.celebrationTriggerID, !reduceMotion {
                WordsPixelCelebrationView(triggerID: trigger, palette: theme)
                    .ignoresSafeArea()
            }

            // Clue & Watch-Ad-for-Guess Modal
            if viewModel.showClueOverlay {
                clueOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            // Out of Guesses -> Watch Ad for +1 Guess Prompt
            if viewModel.showExtraGuessOfferOverlay {
                extraGuessOfferOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            // Round Complete / Game Over Summary Modal
            if viewModel.showResultOverlay {
                resultSummaryOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            // Mode & Difficulty Selector Modal
            if viewModel.showModeSetup {
                modeSetupOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }

            // Standard CheerUp! Pause Overlay (Resume & Arcade ONLY)
            if viewModel.isPaused {
                pauseOverlay
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: viewModel.showClueOverlay)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: viewModel.showExtraGuessOfferOverlay)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: viewModel.showResultOverlay)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: viewModel.showModeSetup)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.18), value: viewModel.isPaused)
        .sheet(isPresented: $viewModel.showHelpSheet) {
            WordsHelpSheetView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
                .presentationBackground {
                    LinearGradient(
                        colors: [theme.backgroundSecondary, theme.backgroundPrimary],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
        }
        .onAppear {
            // Show How To Play once when player taps Play to enter WORDS (never re-show after ads/rounds)
            if !viewModel.hasShownInitialHelp {
                viewModel.hasShownInitialHelp = true
                viewModel.showHelpSheet = true
            }
        }
        .onReceive(clockTimer) { now in
            viewModel.tickTimerIfNeeded(now: now, reduceMotion: reduceMotion)
        }
        .onChange(of: scenePhase) { _, newPhase in
            viewModel.handleScenePhase(newPhase)
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        let theme = viewModel.palette
        let btnSize: CGFloat = 42

        return HStack(spacing: 8) {
            // Exit Button (bigger & brighter, silent per user preference)
            Button(action: {
                HapticsManager.shared.selection()
                onExit()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: btnSize, height: btnSize)
                    .background(
                        Circle()
                            .fill(Color(hex: 0x2C2146))
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.32), lineWidth: 1.5)
                            )
                    )
                    .shadow(color: Color.black.opacity(0.35), radius: 4, y: 2)
            }
            .accessibilityLabel(LanguageManager.shared.tr("Exit to Arcade", "Retour à l'arcade", "Salir al Arcade"))

            // Help Button
            Button(action: {
                HapticsManager.shared.selection()
                WordsAudioController.shared.play(.buttonTap)
                viewModel.showHelpSheet = true
            }) {
                Image(systemName: "questionmark")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: btnSize, height: btnSize)
                    .background(
                        Circle()
                            .fill(Color(hex: 0x2C2146))
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.32), lineWidth: 1.5)
                            )
                    )
                    .shadow(color: Color.black.opacity(0.35), radius: 4, y: 2)
            }
            .accessibilityLabel(LanguageManager.shared.tr("How to Play", "Comment jouer", "Cómo jugar"))

            Spacer(minLength: 2)

            // Tappable Active Mode Pill (shows full game mode, zero truncation)
            Button(action: {
                HapticsManager.shared.selection()
                WordsAudioController.shared.play(.buttonTap)
                openModeSelector()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: viewModel.mode.iconName)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(theme.highlightColor)
                    Text(modePillSubtitle)
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .black))
                        .foregroundStyle(theme.highlightColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color(hex: 0x22193A))
                        .overlay(
                            Capsule()
                                .stroke(theme.correctColor.opacity(0.55), lineWidth: 1.4)
                        )
                )
            }
            .buttonStyle(PressableButtonStyle())
            .layoutPriority(1)

            Spacer(minLength: 2)

            // Word Clue / Extra Guess Button (Replaces Statistics Button)
            Button(action: {
                HapticsManager.shared.selection()
                WordsAudioController.shared.play(.buttonTap)
                if viewModel.status == .awaitingExtraGuessOffer {
                    viewModel.showExtraGuessOfferOverlay = true
                } else {
                    viewModel.openClueSheet()
                }
            }) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(viewModel.canRequestClueOrExtraGuess ? theme.presentColor : Color.white.opacity(0.4))
                    .frame(width: btnSize, height: btnSize)
                    .background(
                        Circle()
                            .fill(Color(hex: 0x2C2146))
                            .overlay(
                                Circle()
                                    .stroke(
                                        viewModel.canRequestClueOrExtraGuess
                                            ? theme.presentColor.opacity(0.80)
                                            : Color.white.opacity(0.18),
                                        lineWidth: 1.6
                                    )
                            )
                    )
                    .shadow(
                        color: viewModel.canRequestClueOrExtraGuess ? theme.presentColor.opacity(0.28) : Color.black.opacity(0.35),
                        radius: 5,
                        y: 2
                    )
            }
            .disabled(!viewModel.canRequestClueOrExtraGuess)
            .accessibilityLabel(LanguageManager.shared.tr("Word Clue", "Indice", "Pista"))

            // Pause Button
            Button(action: {
                HapticsManager.shared.selection()
                WordsAudioController.shared.play(.buttonTap)
                if viewModel.status.isTerminal {
                    viewModel.showResultOverlay = true
                } else {
                    viewModel.pauseGame()
                }
            }) {
                Image(systemName: viewModel.status.isTerminal ? "flag.checkered" : "pause.fill")
                    .font(.system(size: 16.5, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: btnSize, height: btnSize)
                    .background(
                        Circle()
                            .fill(Color(hex: 0x2C2146))
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.32), lineWidth: 1.5)
                            )
                    )
                    .shadow(color: Color.black.opacity(0.35), radius: 4, y: 2)
            }
            .accessibilityLabel(LanguageManager.shared.tr("Pause", "Pause", "Pausa"))
        }
        .padding(.horizontal, 4)
    }

    private var revealedClueBar: some View {
        let theme = viewModel.palette
        return HStack(spacing: 6) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(theme.presentColor)
            Text(LanguageManager.shared.tr("CLUES:", "INDICES :", "PISTAS:"))
                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                .foregroundStyle(theme.presentColor)
            ForEach(0..<WordsEvaluator.wordLength, id: \.self) { idx in
                if let ch = viewModel.revealedClues[idx] {
                    Text(String(ch))
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x090710))
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 5).fill(theme.correctColor))
                } else {
                    Text("_")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(CheerUpColors.mutedSilver)
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 5).fill(theme.emptyTileFill))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(theme.backgroundSecondary)
                .overlay(Capsule().stroke(theme.presentColor.opacity(0.45), lineWidth: 1))
        )
    }

    private var modePillSubtitle: String {
        switch viewModel.mode {
        case .daily:
            return "\(WordsGameMode.daily.localizedTitle.uppercased()) #\(viewModel.dailyPuzzleNumber)"
        case .arcade:
            return "ARCADE • \(viewModel.difficulty.localizedTitle.uppercased())"
        }
    }

    // MARK: - Mascot & Subtitle Callout Strip

    private func mascotAndSubtitleBar(compact: Bool) -> some View {
        let theme = viewModel.palette

        return HStack(spacing: 8) {
            CheerUpMascotView(mood: viewModel.mascotMood, size: compact ? 34 : 38)

            HStack(spacing: 6) {
                Text(viewModel.bannerText)
                    .font(.system(size: compact ? 11.5 : 12.5, weight: .heavy, design: .monospaced))
                    .tracking(0.5)
                    .foregroundStyle(viewModel.isBannerWarning ? Color(hex: 0xFCA5A5) : theme.highlightColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Spacer(minLength: 0)

                if viewModel.mode == .arcade && viewModel.isTimedArcadeEnabled && !viewModel.status.isTerminal {
                    HStack(spacing: 4) {
                        Image(systemName: "timer")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(viewModel.formattedTimer(viewModel.remainingSeconds))
                            .font(.system(size: 11.5, weight: .black, design: .monospaced))
                    }
                    .foregroundStyle(viewModel.remainingSeconds <= 15 ? Color(hex: 0xFF6B6B) : theme.presentColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.35))
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, compact ? 6 : 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.backgroundSecondary.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(
                                viewModel.isBannerWarning
                                    ? Color(hex: 0xF87171).opacity(0.65)
                                    : theme.emptyTileStroke.opacity(0.85),
                                lineWidth: 1
                            )
                    )
            )
        }
        .padding(.horizontal, 6)
    }

    // MARK: - 5×6 Illuminated Pixel Tile Grid

    private func wordGrid(tileSize: CGFloat, spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            ForEach(0..<viewModel.maxAttemptsAllowed, id: \.self) { rowIdx in
                let isCurrentInputRow = (rowIdx == viewModel.rows.count && !viewModel.status.isTerminal)
                HStack(spacing: spacing) {
                    ForEach(0..<WordsEvaluator.wordLength, id: \.self) { colIdx in
                        wordTile(row: rowIdx, col: colIdx, size: tileSize)
                    }
                }
                .modifier(
                    WordsHorizontalShakeEffect(
                        animatableData: isCurrentInputRow ? viewModel.shakeTrigger : 0
                    )
                )
            }
        }
        .padding(.horizontal, 8)
    }

    private func wordTile(row: Int, col: Int, size: CGFloat) -> some View {
        let theme = viewModel.palette
        let isSubmittedRow = row < viewModel.rows.count
        let isActiveTypingRow = (row == viewModel.rows.count && !viewModel.status.isTerminal)

        let letter: String
        let feedback: WordsLetterFeedback
        var showPlaceholderUnderscore = false

        if isSubmittedRow {
            let evaluated = viewModel.rows[row]
            let chars = Array(evaluated.word)
            letter = col < chars.count ? String(chars[col]) : ""
            if viewModel.revealingRowIndex == row && !viewModel.revealedColumnsInActiveRow.contains(col) {
                feedback = .typing
            } else {
                feedback = col < evaluated.feedbacks.count ? evaluated.feedbacks[col] : .absent
            }
        } else if isActiveTypingRow {
            if col < viewModel.currentInput.count {
                letter = String(viewModel.currentInput[col])
                feedback = .typing
            } else {
                letter = ""
                feedback = .empty
                showPlaceholderUnderscore = true
            }
        } else {
            letter = ""
            feedback = .empty
            showPlaceholderUnderscore = true
        }

        let isCursorSlot = isActiveTypingRow && col == viewModel.currentInput.count && viewModel.canAcceptInput
        let isPopped = viewModel.poppedTileCoordinate?.row == row && viewModel.poppedTileCoordinate?.col == col
        let isFlipping = viewModel.revealingRowIndex == row && viewModel.flippingColumnInActiveRow == col
        let isWinBouncing = viewModel.winningBounceRowIndex == row && viewModel.winningBounceColumns.contains(col)
        let isWinRowGlow = (viewModel.winningBounceRowIndex == row)

        let tileFill: Color = {
            switch feedback {
            case .correct: return theme.correctColor
            case .present: return theme.presentColor
            case .absent:  return theme.absentColor
            case .typing:  return theme.backgroundSecondary.opacity(0.98)
            case .empty:   return theme.emptyTileFill.opacity(0.88)
            }
        }()

        let tileBorder: Color = {
            if isActiveTypingRow && viewModel.warningHighlightActive {
                return Color(hex: 0xF87171).opacity(0.85)
            }
            switch feedback {
            case .correct:
                return theme.highlightColor.opacity(0.75)
            case .present:
                return theme.presentColor.opacity(0.9)
            case .absent:
                return Color.white.opacity(0.08)
            case .typing:
                return theme.highlightColor.opacity(0.70)
            case .empty:
                return isCursorSlot ? theme.correctColor.opacity(0.55) : theme.emptyTileStroke
            }
        }()

        let textColor: Color = {
            switch feedback {
            case .correct:
                return Color(hex: 0x090710)
            case .present:
                return Color(hex: 0x090710)
            case .absent:
                return Color.white.opacity(0.88)
            case .typing, .empty:
                return .white
            }
        }()

        return ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tileFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(tileBorder, lineWidth: feedback == .typing || isCursorSlot ? 1.8 : 1.3)
                )
                .shadow(
                    color: (feedback == .correct || isWinRowGlow)
                        ? theme.correctColor.opacity(isWinRowGlow ? 0.55 : 0.22)
                        : .clear,
                    radius: isWinRowGlow ? 10 : 4
                )

            if !letter.isEmpty {
                Text(letter)
                    .font(.system(size: size * 0.48, weight: .black, design: .rounded))
                    .foregroundStyle(textColor)
            } else if showPlaceholderUnderscore {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(isCursorSlot ? theme.highlightColor.opacity(0.75) : Color.white.opacity(0.24))
                    .frame(width: size * 0.28, height: 2.5)
                    .offset(y: size * 0.16)
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(isPopped ? 1.11 : (isWinBouncing ? 1.10 : 1.0))
        .offset(y: isWinBouncing ? -7 : 0)
        .rotation3DEffect(
            .degrees(isFlipping ? 88 : 0),
            axis: (x: 1, y: 0, z: 0),
            perspective: 0.55
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tileAccessibilityLabel(letter: letter, feedback: feedback, col: col))
    }

    private func tileAccessibilityLabel(letter: String, feedback: WordsLetterFeedback, col: Int) -> String {
        let pos = col + 1
        guard !letter.isEmpty else {
            return "Tile \(pos), empty"
        }
        switch feedback {
        case .correct: return "Tile \(pos), \(letter), correct position"
        case .present: return "Tile \(pos), \(letter), wrong position"
        case .absent:  return "Tile \(pos), \(letter), not in word"
        case .typing, .empty: return "Tile \(pos), \(letter)"
        }
    }

    // MARK: - Custom On-Screen QWERTY Keyboard

    private func qwertyKeyboard(
        containerWidth: CGFloat,
        keyHeight: CGFloat,
        rowSpacing: CGFloat
    ) -> some View {
        let keySpacing: CGFloat = 5
        let effectiveWidth = min(containerWidth, 430)
        let regularKeyWidth = floor((effectiveWidth - keySpacing * 9) / 10.0)
        let actionKeyWidth = floor(max(regularKeyWidth * 1.48, (effectiveWidth - (regularKeyWidth * 7 + keySpacing * 8)) / 2.0))

        return VStack(spacing: rowSpacing) {
            // Row 1: Q - P
            HStack(spacing: keySpacing) {
                ForEach(qwertyRow1, id: \.self) { ch in
                    letterKeyButton(ch, width: regularKeyWidth, height: keyHeight)
                }
            }

            // Row 2: A - L
            HStack(spacing: keySpacing) {
                ForEach(qwertyRow2, id: \.self) { ch in
                    letterKeyButton(ch, width: regularKeyWidth, height: keyHeight)
                }
            }

            // Row 3: ENTER + Z - M + DELETE
            HStack(spacing: keySpacing) {
                enterKeyButton(width: actionKeyWidth, height: keyHeight)

                ForEach(qwertyRow3, id: \.self) { ch in
                    letterKeyButton(ch, width: regularKeyWidth, height: keyHeight)
                }

                deleteKeyButton(width: actionKeyWidth, height: keyHeight)
            }
        }
    }

    private func letterKeyButton(_ ch: Character, width: CGFloat, height: CGFloat) -> some View {
        let theme = viewModel.palette
        let fb = viewModel.displayedKeyboardStates[ch]

        let bg: Color = {
            switch fb {
            case .correct: return theme.correctColor
            case .present: return theme.presentColor
            case .absent:  return theme.backgroundSecondary.opacity(0.75)
            default:       return theme.keyDefaultFill
            }
        }()

        let fg: Color = {
            switch fb {
            case .correct, .present:
                return Color(hex: 0x090710)
            case .absent:
                return Color.white.opacity(0.32)
            default:
                return .white
            }
        }()

        return Button(action: {
            viewModel.tapLetter(ch, reduceMotion: reduceMotion)
        }) {
            Text(String(ch))
                .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                .foregroundStyle(fg)
                .frame(width: width, height: height)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(bg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(
                                    fb == nil ? Color.white.opacity(0.10) : Color.white.opacity(0.06),
                                    lineWidth: 1
                                )
                        )
                )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(fb == .absent)
        .opacity(fb == .absent ? 0.50 : 1.0)
        .accessibilityLabel(String(ch))
    }

    private func enterKeyButton(width: CGFloat, height: CGFloat) -> some View {
        let theme = viewModel.palette
        let ready = viewModel.currentInput.count == WordsEvaluator.wordLength && viewModel.canAcceptInput

        return Button(action: {
            viewModel.tapSubmit(reduceMotion: reduceMotion)
        }) {
            Text(LanguageManager.shared.tr("ENTER", "ENTRÉE", "ENVIAR"))
                .font(.system(size: 11.5, weight: .black, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(ready ? Color(hex: 0x090710) : .white)
                .frame(width: width, height: height)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(ready ? theme.highlightColor : theme.keyDefaultFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.white.opacity(ready ? 0.30 : 0.12), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(LanguageManager.shared.tr("Submit Guess", "Valider le mot", "Enviar palabra"))
    }

    private func deleteKeyButton(width: CGFloat, height: CGFloat) -> some View {
        let theme = viewModel.palette

        return Button(action: {
            viewModel.tapDelete()
        }) {
            Image(systemName: "delete.left.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: width, height: height)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(theme.keyDefaultFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.white.opacity(0.12), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(LanguageManager.shared.tr("Delete Letter", "Effacer une lettre", "Borrar letra"))
    }

    // MARK: - Footer Bar

    private var footerBar: some View {
        let theme = viewModel.palette
        let remaining = max(0, viewModel.maxAttemptsAllowed - viewModel.rows.count)

        return HStack(spacing: 8) {
            switch viewModel.mode {
            case .daily:
                Text(
                    viewModel.rows.isEmpty
                        ? LanguageManager.shared.tr(
                            "6 ATTEMPTS • 1 DAILY PUZZLE",
                            "6 ESSAIS • 1 DÉFI QUOTIDIEN",
                            "6 INTENTOS • 1 RETO DIARIO"
                        )
                        : LanguageManager.shared.tr(
                            "\(remaining) ATTEMPTS LEFT • STREAK: \(viewModel.stats.currentDailyStreak)",
                            "\(remaining) ESSAIS • SÉRIE : \(viewModel.stats.currentDailyStreak)",
                            "\(remaining) INTENTOS • RACHA: \(viewModel.stats.currentDailyStreak)"
                        )
                )
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .tracking(0.6)
                .foregroundStyle(theme.correctColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                Button(action: {
                    HapticsManager.shared.selection()
                    WordsAudioController.shared.play(.buttonTap)
                    viewModel.startArcadeMode(
                        difficulty: viewModel.difficulty,
                        timed: viewModel.isTimedArcadeEnabled
                    )
                }) {
                    HStack(spacing: 4) {
                        Text("ARCADE")
                            .font(.system(size: 10.5, weight: .black, design: .monospaced))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9.5, weight: .black))
                    }
                    .foregroundStyle(Color(hex: 0x090710))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.highlightColor))
                }

            case .arcade:
                HStack(spacing: 10) {
                    Label("\(LanguageManager.shared.tr("SCORE", "SCORE", "PUNTOS")): \(viewModel.arcadeScore)", systemImage: "bolt.fill")
                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                        .foregroundStyle(theme.presentColor)

                    Text("•")
                        .foregroundStyle(CheerUpColors.mutedSilver)

                    Text("\(LanguageManager.shared.tr("ROUND", "MANCHE", "RONDA")) \(viewModel.arcadeRound) • \(remaining)/\(viewModel.maxAttemptsAllowed)")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.highlightColor)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            }
        }
        .frame(height: 28)
        .padding(.horizontal, 8)
    }

    // MARK: - Round Summary / Game Over Overlay

    private var resultSummaryOverlay: some View {
        let theme = viewModel.palette
        let isWin: Bool = {
            if case .won = viewModel.status { return true }
            return false
        }()

        return ZStack {
            Color.black.opacity(0.68)
                .ignoresSafeArea()

            VStack(spacing: Spacing.md) {
                CheerUpMascotView(mood: isWin ? .happy : .wow, size: 58)

                VStack(spacing: 4) {
                    Text(
                        isWin
                            ? LanguageManager.shared.tr("PUZZLE SOLVED!", "MOT TROUVÉ !", "¡PALABRA RESUELTA!")
                            : LanguageManager.shared.tr("OUT OF ATTEMPTS", "FIN DES ESSAIS", "SIN INTENTOS")
                    )
                    .font(CheerUpFont.title2)
                    .foregroundStyle(.white)

                    if case .won(let attempts, let pts) = viewModel.status {
                        Text(
                            LanguageManager.shared.tr(
                                "Solved in \(attempts)/\(viewModel.maxAttemptsAllowed) • +\(pts) Points",
                                "Résolu en \(attempts)/\(viewModel.maxAttemptsAllowed) • +\(pts) Points",
                                "Resuelto en \(attempts)/\(viewModel.maxAttemptsAllowed) • +\(pts) Puntos"
                            )
                        )
                        .font(CheerUpFont.callout)
                        .foregroundStyle(theme.highlightColor)
                    } else {
                        Text(LanguageManager.shared.tr("Hidden Word", "Mot caché", "Palabra oculta"))
                            .font(CheerUpFont.caption)
                            .foregroundStyle(CheerUpColors.mutedSilver)
                    }
                }

                // Illuminated 5-Letter Answer Display
                HStack(spacing: 6) {
                    ForEach(Array(viewModel.targetAnswerForReveal.enumerated()), id: \.offset) { _, ch in
                        Text(String(ch))
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: 0x090710))
                            .frame(width: 42, height: 42)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isWin ? theme.correctColor : theme.presentColor)
                            )
                    }
                }
                .padding(.vertical, 4)

                // Quick Stats Strip
                HStack(spacing: 12) {
                    summaryStatBox(
                        value: "\(viewModel.stats.winPercentage)%",
                        label: LanguageManager.shared.tr("Win %", "% Victoire", "% Victoria")
                    )
                    summaryStatBox(
                        value: viewModel.mode == .daily ? "\(viewModel.stats.currentDailyStreak)" : "\(viewModel.stats.currentWinStreak)",
                        label: LanguageManager.shared.tr("Streak", "Série", "Racha")
                    )
                    summaryStatBox(
                        value: viewModel.mode == .arcade ? "\(viewModel.arcadeScore)" : "\(viewModel.stats.bestArcadeScore)",
                        label: viewModel.mode == .arcade
                            ? LanguageManager.shared.tr("Run Score", "Score", "Puntos")
                            : LanguageManager.shared.tr("Best Arcade", "Record", "Récord")
                    )
                }

                // Mode-Specific Actions
                VStack(spacing: 10) {
                    if viewModel.mode == .daily {
                        TimelineView(.periodic(from: .now, by: 1.0)) { context in
                            Text("\(LanguageManager.shared.tr("NEXT DAILY IN", "PROCHAIN MOT DANS", "PRÓXIMO RETO EN")) \(viewModel.nextDailyCountdownString(now: context.date))")
                                .font(.system(size: 12, weight: .black, design: .monospaced))
                                .foregroundStyle(theme.presentColor)
                        }
                        .padding(.bottom, 2)

                        CheerUpSecondaryButton(
                            LanguageManager.shared.tr("Play Arcade Mode", "Jouer en Mode Arcade", "Jugar Modo Arcade"),
                            icon: "arcade.stick.console.fill"
                        ) {
                            WordsAudioController.shared.play(.buttonTap)
                            viewModel.startArcadeMode(
                                difficulty: viewModel.difficulty,
                                timed: viewModel.isTimedArcadeEnabled
                            )
                        }
                    } else if viewModel.mode == .arcade {
                        if isWin {
                            CheerUpPrimaryButton(
                                LanguageManager.shared.tr("Next Puzzle", "Mot Suivant", "Siguiente Palabra"),
                                icon: "arrow.right"
                            ) {
                                viewModel.advanceToNextArcadePuzzle()
                            }
                        } else {
                            CheerUpPrimaryButton(
                                LanguageManager.shared.tr("New Arcade Run", "Nouvelle Partie", "Nueva Partida"),
                                icon: "arrow.clockwise"
                            ) {
                                viewModel.startArcadeMode(
                                    difficulty: viewModel.difficulty,
                                    timed: viewModel.isTimedArcadeEnabled
                                )
                            }
                        }

                        CheerUpSecondaryButton(
                            LanguageManager.shared.tr("Change Mode", "Changer de mode", "Cambiar Modo"),
                            icon: "slider.horizontal.3"
                        ) {
                            WordsAudioController.shared.play(.buttonTap)
                            viewModel.showResultOverlay = false
                            openModeSelector()
                        }
                    }
                }
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 356)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(theme.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(theme.correctColor.opacity(0.35), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
            )
            .padding(.horizontal, Spacing.screenPadding)
        }
    }

    private func summaryStatBox(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 19, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(CheerUpColors.mutedSilver)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.black.opacity(0.28))
        )
    }

    // MARK: - Mode & Difficulty Selector Overlay

    private func openModeSelector() {
        draftMode = viewModel.mode
        draftDifficulty = viewModel.difficulty
        draftTimedArcade = viewModel.isTimedArcadeEnabled
        viewModel.showModeSetup = true
    }

    private var modeSetupOverlay: some View {
        let theme = viewModel.palette

        return ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .onTapGesture {
                    viewModel.showModeSetup = false
                }

            VStack(spacing: Spacing.md) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("WORDS")
                            .font(.system(size: 24, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Text(LanguageManager.shared.tr("Select Game Mode & Rules", "Choisissez le mode et les règles", "Elige modo y reglas"))
                            .font(CheerUpFont.caption)
                            .foregroundStyle(CheerUpColors.mutedSilver)
                    }
                    Spacer()
                    Button(action: {
                        viewModel.showModeSetup = false
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(CheerUpColors.mutedSilver)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                }

                // Game Modes: Arcade (default) and Daily
                HStack(spacing: 8) {
                    ForEach(WordsGameMode.allCases) { item in
                        let selected = (draftMode == item)
                        Button(action: {
                            HapticsManager.shared.selection()
                            WordsAudioController.shared.play(.buttonTap)
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                draftMode = item
                            }
                        }) {
                            VStack(spacing: 4) {
                                Image(systemName: item.iconName)
                                    .font(.system(size: 14, weight: .bold))
                                Text(item.localizedTitle)
                                    .font(.system(size: 12.5, weight: .black, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .foregroundStyle(selected ? Color(hex: 0x090710) : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(selected ? theme.correctColor : Color.black.opacity(0.28))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .stroke(selected ? theme.highlightColor : Color.white.opacity(0.10), lineWidth: 1)
                                    )
                            )
                        }
                    }
                }

                Text(draftMode.localizedSubtitle)
                    .font(CheerUpFont.caption)
                    .foregroundStyle(theme.highlightColor)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                // Difficulty & Options for Arcade
                if draftMode == .arcade {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(LanguageManager.shared.tr("DIFFICULTY", "DIFFICULTÉ", "DIFICULTAD"))
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(CheerUpColors.mutedSilver)

                        ForEach(WordsDifficulty.allCases) { diff in
                            let selected = (draftDifficulty == diff)
                            Button(action: {
                                HapticsManager.shared.selection()
                                WordsAudioController.shared.play(.buttonTap)
                                draftDifficulty = diff
                            }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(diff.localizedTitle)
                                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(selected ? Color(hex: 0x090710) : .white)
                                        Text(diff.localizedDescription)
                                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                            .foregroundStyle(selected ? Color(hex: 0x090710).opacity(0.78) : CheerUpColors.mutedSilver)
                                    }
                                    Spacer()
                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(selected ? Color(hex: 0x090710) : CheerUpColors.mutedSilver)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .fill(selected ? CheerUpColors.lightGrey : Color.black.opacity(0.28))
                                )
                            }
                        }

                        if draftMode == .arcade {
                            Toggle(isOn: $draftTimedArcade) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(LanguageManager.shared.tr("Timed Challenge", "Défi Chronométré", "Reto con Reloj"))
                                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                    Text(LanguageManager.shared.tr(
                                        "\(draftDifficulty.timedSeconds)s clock per round for extra pressure",
                                        "\(draftDifficulty.timedSeconds)s par manche pour plus d'adrénaline",
                                        "\(draftDifficulty.timedSeconds)s por ronda para más adrenalina"
                                    ))
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(CheerUpColors.mutedSilver)
                                }
                            }
                            .tint(theme.presentColor)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.24)))
                        }
                    }
                }

                CheerUpPrimaryButton(
                    LanguageManager.shared.tr("Start", "Jouer", "Empezar"),
                    icon: "play.fill"
                ) {
                    HapticsManager.shared.mediumImpact()
                    switch draftMode {
                    case .daily:
                        viewModel.startDailyMode()
                    case .arcade:
                        viewModel.startArcadeMode(
                            difficulty: draftDifficulty,
                            timed: draftTimedArcade
                        )
                    }
                }
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 364)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(theme.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(theme.correctColor.opacity(0.35), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
            )
            .padding(.horizontal, Spacing.screenPadding)
        }
    }

    // MARK: - Pause Overlay (Strictly Resume + Arcade Only)

    private var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.68)
                .ignoresSafeArea()

            VStack(spacing: Spacing.lg) {
                Text(LanguageManager.shared.tr("PAUSED", "PAUSE", "PAUSA"))
                    .font(CheerUpFont.title)
                    .foregroundStyle(CheerUpColors.lightGrey)

                VStack(spacing: Spacing.md) {
                    CheerUpPrimaryButton(
                        LanguageManager.shared.tr("Resume", "Reprendre", "Reanudar"),
                        icon: "play.fill"
                    ) {
                        WordsAudioController.shared.play(.buttonTap)
                        viewModel.resumeGame()
                    }

                    CheerUpSecondaryButton(
                        LanguageManager.shared.tr("Arcade", "Arcade", "Arcade"),
                        icon: "square.grid.2x2.fill"
                    ) {
                        WordsAudioController.shared.play(.buttonTap)
                        onExit()
                    }
                }
            }
            .padding(Spacing.xxl)
            .frame(maxWidth: 320)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(CheerUpColors.darkBlue)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1.5)
                    )
            )
            .padding(.horizontal, Spacing.screenPadding)
        }
    }

    // MARK: - Word Clue & Watch Ad For Extra Guess Overlays

    private var clueOverlay: some View {
        let theme = viewModel.palette

        return ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .onTapGesture {
                    viewModel.isRequestingRewardedAd = false
                    viewModel.showClueOverlay = false
                }

            VStack(spacing: Spacing.md) {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(theme.presentColor)
                        Text(LanguageManager.shared.tr("WORD CLUE", "INDICE", "PISTA"))
                            .font(.system(size: 20, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Button(action: {
                        viewModel.isRequestingRewardedAd = false
                        viewModel.showClueOverlay = false
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Circle())
                    }
                }

                // Current Revealed Clues Preview
                HStack(spacing: 6) {
                    ForEach(0..<WordsEvaluator.wordLength, id: \.self) { idx in
                        if let ch = viewModel.revealedClues[idx] {
                            Text(String(ch))
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0x090710))
                                .frame(width: 38, height: 38)
                                .background(RoundedRectangle(cornerRadius: 8).fill(theme.correctColor))
                        } else {
                            Text("_")
                                .font(.system(size: 18, weight: .black, design: .monospaced))
                                .foregroundStyle(CheerUpColors.mutedSilver)
                                .frame(width: 38, height: 38)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(theme.emptyTileFill)
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.emptyTileStroke, lineWidth: 1))
                                )
                        }
                    }
                }
                .padding(.vertical, 4)

                Text(LanguageManager.shared.tr(
                    "Need help solving this word? Watch a short rewarded video to reveal a letter spot or unlock an extra guess.",
                    "Besoin d'un coup de pouce ? Regardez une vidéo pour révéler une lettre ou gagner un essai bonus.",
                    "¿Necesitas ayuda? Mira un video corto para revelar una letra o desbloquear un intento extra."
                ))
                .font(CheerUpFont.callout)
                .foregroundStyle(CheerUpColors.lightGrey)
                .multilineTextAlignment(.center)

                if let msg = viewModel.clueFeedbackMessage {
                    Text(msg)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: 0xFCA5A5))
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    if viewModel.canRevealMoreClues {
                        Button(action: {
                            HapticsManager.shared.selection()
                            WordsAudioController.shared.play(.buttonTap)
                            viewModel.watchAdForClue()
                        }) {
                            HStack(spacing: 8) {
                                if viewModel.isRequestingRewardedAd {
                                    ProgressView().tint(Color(hex: 0x090710))
                                } else {
                                    Image(systemName: "play.rectangle.fill")
                                        .font(.system(size: 16, weight: .bold))
                                }
                                Text(LanguageManager.shared.tr("Watch Ad for Letter Clue", "Voir pub pour une lettre", "Ver anuncio por pista"))
                                    .font(CheerUpFont.headline)
                            }
                            .foregroundStyle(Color(hex: 0x090710))
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(theme.presentColor)
                            .clipShape(RoundedRectangle(cornerRadius: Spacing.buttonCornerRadius, style: .continuous))
                        }
                        .disabled(viewModel.isRequestingRewardedAd)
                    }

                    if viewModel.canGrantExtraGuess {
                        Button(action: {
                            HapticsManager.shared.selection()
                            WordsAudioController.shared.play(.buttonTap)
                            viewModel.watchAdForExtraGuess()
                        }) {
                            HStack(spacing: 8) {
                                if viewModel.isRequestingRewardedAd {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 16, weight: .bold))
                                }
                                Text(LanguageManager.shared.tr("Watch Ad for 1 Guess", "Voir pub pour 1 essai", "Ver anuncio por 1 intento"))
                                    .font(CheerUpFont.headline)
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(theme.absentColor)
                            .clipShape(RoundedRectangle(cornerRadius: Spacing.buttonCornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: Spacing.buttonCornerRadius, style: .continuous)
                                    .stroke(theme.highlightColor.opacity(0.45), lineWidth: 1)
                            )
                        }
                        .disabled(viewModel.isRequestingRewardedAd)
                    }
                }
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 356)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(theme.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(theme.presentColor.opacity(0.5), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
            )
            .padding(.horizontal, Spacing.screenPadding)
        }
    }

    private var extraGuessOfferOverlay: some View {
        let theme = viewModel.palette

        return ZStack {
            Color.black.opacity(0.75)
                .ignoresSafeArea()

            VStack(spacing: Spacing.md) {
                CheerUpMascotView(mood: .wow, size: 58)

                VStack(spacing: 4) {
                    Text(LanguageManager.shared.tr("OUT OF GUESSES!", "PLUS D'ESSAIS !", "¡SIN INTENTOS!"))
                        .font(CheerUpFont.title2)
                        .foregroundStyle(.white)

                    Text(LanguageManager.shared.tr(
                        "Watch a short video ad to unlock 1 extra guess and keep playing!",
                        "Regardez une courte vidéo pour débloquer 1 essai bonus !",
                        "¡Mira un video corto para desbloquear 1 intento extra!"
                    ))
                    .font(CheerUpFont.callout)
                    .foregroundStyle(theme.highlightColor)
                    .multilineTextAlignment(.center)
                }

                if let msg = viewModel.clueFeedbackMessage {
                    Text(msg)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: 0xFCA5A5))
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    Button(action: {
                        HapticsManager.shared.selection()
                        WordsAudioController.shared.play(.buttonTap)
                        viewModel.watchAdForExtraGuess()
                    }) {
                        HStack(spacing: 8) {
                            if viewModel.isRequestingRewardedAd {
                                ProgressView().tint(Color(hex: 0x090710))
                            } else {
                                Image(systemName: "play.rectangle.fill")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            Text(LanguageManager.shared.tr("Watch Ad for 1 Guess", "Voir pub pour 1 essai", "Ver anuncio por 1 intento"))
                                .font(CheerUpFont.headline)
                        }
                        .foregroundStyle(Color(hex: 0x090710))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(theme.presentColor)
                        .clipShape(RoundedRectangle(cornerRadius: Spacing.buttonCornerRadius, style: .continuous))
                    }
                    .disabled(viewModel.isRequestingRewardedAd)

                    CheerUpSecondaryButton(
                        LanguageManager.shared.tr("Reveal Word", "Révéler le mot", "Revelar palabra"),
                        icon: "eye.fill"
                    ) {
                        viewModel.declineExtraGuessOffer()
                    }
                }
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 356)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(theme.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(theme.presentColor.opacity(0.5), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
            )
            .padding(.horizontal, Spacing.screenPadding)
        }
    }
}

// MARK: - How To Play / Rules Sheet

private struct WordsHelpSheetView: View {
    private let palette: WordsPaletteTheme = .midnightAmethyst
    @Environment(\.dismiss) private var dismiss

    private let scoringTiers: [(rank: String, pts: Int)] = [
        ("1st", 100),
        ("2nd", 80),
        ("3rd", 60),
        ("4th", 40),
        ("5th", 25),
        ("6th", 10)
    ]

    var body: some View {
        let theme = palette

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                HStack {
                    Text(LanguageManager.shared.tr("HOW TO PLAY WORDS", "COMMENT JOUER À WORDS", "CÓMO JUGAR WORDS"))
                        .font(.system(size: 18, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                    Spacer()
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Circle())
                    }
                }

                Text(LanguageManager.shared.tr(
                    "Guess the hidden 5-letter English word in 6 attempts. Each guess must be a valid 5-letter word. Tile colors reveal how close your guess was:",
                    "Devinez le mot anglais caché de 5 lettres en 6 essais. Chaque essai doit être un mot valide de 5 lettres :",
                    "Adivina la palabra en inglés de 5 letras en 6 intentos. Cada intento debe ser una palabra válida:"
                ))
                .font(CheerUpFont.callout)
                .foregroundStyle(CheerUpColors.lightGrey)

                // Visual Tile Examples (C A R E S)
                VStack(alignment: .leading, spacing: 14) {
                    exampleRow(
                        word: ["C", "R", "A", "N", "E"],
                        states: [.correct, .empty, .empty, .empty, .empty],
                        caption: LanguageManager.shared.tr(
                            "C is in the word and in the exact spot.",
                            "C est dans le mot et bien placée.",
                            "C está en la palabra y en la posición exacta."
                        )
                    )

                    exampleRow(
                        word: ["S", "H", "I", "N", "E"],
                        states: [.empty, .empty, .present, .empty, .empty],
                        caption: LanguageManager.shared.tr(
                            "I is in the word, but in a different spot.",
                            "I est dans le mot, mais ailleurs.",
                            "I está en la palabra, pero en otro lugar."
                        )
                    )

                    exampleRow(
                        word: ["P", "L", "A", "N", "T"],
                        states: [.empty, .empty, .empty, .empty, .absent],
                        caption: LanguageManager.shared.tr(
                            "T does not appear anywhere in the hidden word.",
                            "T n'apparaît pas dans le mot caché.",
                            "T no aparece en la palabra oculta."
                        )
                    )
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.28)))

                // Vertical Arcade Scoring Table
                VStack(alignment: .leading, spacing: 8) {
                    Text(LanguageManager.shared.tr("ARCADE SCORING", "POINTS ARCADE", "PUNTUACIÓN ARCADE"))
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(theme.presentColor)

                    VStack(spacing: 6) {
                        ForEach(scoringTiers, id: \.rank) { tier in
                            HStack {
                                Text("\(tier.rank) \(LanguageManager.shared.tr("Attempt", "Essai", "Intento"))")
                                    .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(CheerUpColors.lightGrey)
                                Spacer()
                                Text("\(tier.pts) pts")
                                    .font(.system(size: 13.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(theme.correctColor)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.28)))

                // Quick Tip
                VStack(alignment: .leading, spacing: 6) {
                    Text(LanguageManager.shared.tr("QUICK TIP", "ASTUCE", "CONSEJO RÁPIDO"))
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(theme.highlightColor)

                    Text(LanguageManager.shared.tr(
                        "Tap the top mode pill to switch between Arcade and the Daily Challenge. Tap 💡 anytime for a clue or +1 guess.",
                        "Touchez le mode en haut pour alterner Arcade et Défi Quotidien. Touchez 💡 pour un indice ou +1 essai.",
                        "Toca el modo arriba para cambiar entre Arcade y el Reto Diario. Toca 💡 para una pista o +1 intento."
                    ))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(CheerUpColors.lightGrey)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.28)))
            }
            .padding(Spacing.xl)
        }
    }

    private func exampleRow(word: [String], states: [WordsLetterFeedback], caption: String) -> some View {
        let theme = palette
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(0..<word.count, id: \.self) { i in
                    let st = states[i]
                    let bg: Color = {
                        switch st {
                        case .correct: return theme.correctColor
                        case .present: return theme.presentColor
                        case .absent:  return theme.absentColor
                        default:       return theme.emptyTileFill
                        }
                    }()
                    let fg: Color = (st == .correct || st == .present) ? Color(hex: 0x090710) : .white

                    Text(word[i])
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundStyle(fg)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(bg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                                )
                        )
                }
            }
            Text(caption)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundStyle(CheerUpColors.mutedSilver)
        }
    }
}
