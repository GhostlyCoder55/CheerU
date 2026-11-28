import Foundation

// MARK: - Pure Word Evaluation & Share Formatter

enum WordsEvaluator {
    static let wordLength = 5
    static let maxAttempts = 6

    /// Evaluates a 5-letter guess against a 5-letter target word with exact duplicate-letter accounting.
    /// Pass 1 marks exact position matches (.correct) and counts unmatched target letters.
    /// Pass 2 marks misplaced letters (.present) up to the remaining target count; extras become .absent.
    static func evaluate(guess: String, target: String) -> [WordsLetterFeedback] {
        let gChars = Array(guess.uppercased())
        let tChars = Array(target.uppercased())
        guard gChars.count == wordLength, tChars.count == wordLength else {
            return Array(repeating: .absent, count: wordLength)
        }

        var result = Array(repeating: WordsLetterFeedback.absent, count: wordLength)
        var remainingTargetCounts: [Character: Int] = [:]
        remainingTargetCounts.reserveCapacity(wordLength)

        // Pass 1: Exact position matches
        for i in 0..<wordLength {
            if gChars[i] == tChars[i] {
                result[i] = .correct
            } else {
                remainingTargetCounts[tChars[i], default: 0] += 1
            }
        }

        // Pass 2: Misplaced matches bounded by remaining occurrences in target
        for i in 0..<wordLength where result[i] != .correct {
            let ch = gChars[i]
            if let available = remainingTargetCounts[ch], available > 0 {
                result[i] = .present
                remainingTargetCounts[ch] = available - 1
            } else {
                result[i] = .absent
            }
        }

        return result
    }

    /// Standard WORDS Arcade & Daily point scale based on attempts used (1..6).
    static func points(forAttempt attempt: Int, didWin: Bool) -> Int {
        guard didWin else { return 0 }
        switch attempt {
        case 1: return 100
        case 2: return 80
        case 3: return 60
        case 4: return 40
        case 5: return 25
        case 6: return 10
        case 7: return 5
        default: return 0
        }
    }

    /// Aggregates keyboard letter feedback across all submitted guesses (.correct > .present > .absent).
    static func aggregateKeyboardFeedback(from rows: [WordsEvaluatedRow]) -> [Character: WordsLetterFeedback] {
        var map: [Character: WordsLetterFeedback] = [:]
        for row in rows {
            let chars = Array(row.word.uppercased())
            for i in 0..<min(chars.count, row.feedbacks.count) {
                let ch = chars[i]
                let fb = row.feedbacks[i]
                if let current = map[ch] {
                    if fb > current {
                        map[ch] = fb
                    }
                } else {
                    map[ch] = fb
                }
            }
        }
        return map
    }

    /// Generates a spoiler-free shareable Daily Challenge text grid.
    static func shareSummary(
        puzzleNumber: Int,
        rows: [WordsEvaluatedRow],
        didWin: Bool,
        palette: WordsPaletteTheme = .midnightAmethyst
    ) -> String {
        let attemptLabel = didWin ? "\(rows.count)/\(maxAttempts)" : "X/\(maxAttempts)"
        var lines: [String] = ["CheerUp! WORDS #\(puzzleNumber) \(attemptLabel)", ""]
        for row in rows {
            let emojis = row.feedbacks.map { fb -> String in
                switch fb {
                case .correct: return palette.shareCorrectEmoji
                case .present: return palette.sharePresentEmoji
                default:       return palette.shareAbsentEmoji
                }
            }.joined()
            lines.append(emojis)
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Local Persistence for WORDS Stats, Daily Progress & Preferences

final class WordsPersistence {
    static let shared = WordsPersistence()

    private let defaults: UserDefaults
    private let keyPrefix: String
    private var cachedStats: WordsStats?
    private var cachedDaily: WordsDailyProgress?

    init(defaults: UserDefaults = .standard, keyPrefix: String = "cheerup.words.") {
        self.defaults = defaults
        self.keyPrefix = keyPrefix
    }

    private var statsKey: String  { keyPrefix + "stats.v1" }
    private var dailyKey: String  { keyPrefix + "daily.v1" }
    private var diffKey: String   { keyPrefix + "difficulty.v1" }
    private var timedKey: String  { keyPrefix + "timed.v1" }

    func loadStats() -> WordsStats {
        if let cachedStats { return cachedStats }
        guard let data = defaults.data(forKey: statsKey),
              let decoded = try? JSONDecoder().decode(WordsStats.self, from: data) else {
            let fresh = WordsStats()
            cachedStats = fresh
            return fresh
        }
        cachedStats = decoded
        return decoded
    }

    func saveStats(_ stats: WordsStats) {
        cachedStats = stats
        if let data = try? JSONEncoder().encode(stats) {
            defaults.set(data, forKey: statsKey)
        }
    }

    func loadDailyProgress() -> WordsDailyProgress? {
        if let cachedDaily { return cachedDaily }
        guard let data = defaults.data(forKey: dailyKey),
              let decoded = try? JSONDecoder().decode(WordsDailyProgress.self, from: data) else {
            return nil
        }
        cachedDaily = decoded
        return decoded
    }

    func saveDailyProgress(_ progress: WordsDailyProgress) {
        cachedDaily = progress
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: dailyKey)
        }
    }

    var savedDifficulty: WordsDifficulty {
        get {
            guard let raw = defaults.string(forKey: diffKey),
                  let diff = WordsDifficulty(rawValue: raw) else {
                return .normal
            }
            return diff
        }
        set {
            defaults.set(newValue.rawValue, forKey: diffKey)
        }
    }

    var savedTimedArcade: Bool {
        get { defaults.bool(forKey: timedKey) }
        set { defaults.set(newValue, forKey: timedKey) }
    }
}

// MARK: - WORDS Session Engine

final class WordsSessionEngine {
    let persistence: WordsPersistence
    var reportToGlobalManagers: Bool

    private(set) var mode: WordsGameMode = .daily
    private(set) var difficulty: WordsDifficulty = .normal
    private(set) var isTimedArcadeEnabled: Bool = false

    private(set) var targetWord: String = "CRANE"
    private(set) var rows: [WordsEvaluatedRow] = []
    private(set) var currentInput: [Character] = []
    private(set) var status: WordsRoundStatus = .playing
    private(set) var keyboardStates: [Character: WordsLetterFeedback] = [:]
    private(set) var revealedClues: [Int: Character] = [:]
    private(set) var extraGuessesGranted: Int = 0

    // Mode-specific tracking
    private(set) var dailyDateKey: String = ""
    private(set) var dailyPuzzleNumber: Int = 1
    private(set) var isDailyAlreadyCompletedPriorToOpen: Bool = false

    private(set) var arcadeScore: Int = 0
    private(set) var arcadeRound: Int = 1
    private(set) var remainingSeconds: TimeInterval = 0
    private var recentSessionWords: Set<String> = []

    private(set) var stats: WordsStats

    init(
        persistence: WordsPersistence = .shared,
        reportToGlobalManagers: Bool = true
    ) {
        self.persistence = persistence
        self.reportToGlobalManagers = reportToGlobalManagers
        self.stats = persistence.loadStats()
        self.difficulty = persistence.savedDifficulty
        self.isTimedArcadeEnabled = persistence.savedTimedArcade
    }

    var currentGuessString: String {
        String(currentInput)
    }

    var maxAttemptsForCurrentRound: Int {
        WordsEvaluator.maxAttempts + extraGuessesGranted
    }

    var attemptsRemaining: Int {
        max(0, maxAttemptsForCurrentRound - rows.count)
    }

    var canGrantExtraGuess: Bool {
        extraGuessesGranted == 0 && !status.isTerminal
    }

    var canRevealMoreClues: Bool {
        !undiscoveredTargetIndices().isEmpty && status == .playing
    }

    var isTimerActive: Bool {
        mode == .arcade && isTimedArcadeEnabled && status == .playing
    }

    // MARK: - Mode Launchers

    func startDailyChallenge(now: Date = Date(), calendar: Calendar = .current) {
        mode = .daily
        let dailyInfo = WordsDictionary.dailyAnswer(for: now, calendar: calendar)
        dailyDateKey = dailyInfo.dateKey
        dailyPuzzleNumber = dailyInfo.puzzleNumber
        targetWord = dailyInfo.word
        currentInput = []
        remainingSeconds = 0

        // Refresh active daily streak if user missed more than 1 calendar day
        refreshDailyStreakIfExpired(currentDateKey: dailyInfo.dateKey)

        if let saved = persistence.loadDailyProgress(), saved.dateKey == dailyInfo.dateKey {
            targetWord = saved.targetWord
            rows = saved.submittedGuesses.map { guess in
                WordsEvaluatedRow(
                    word: guess,
                    feedbacks: WordsEvaluator.evaluate(guess: guess, target: saved.targetWord)
                )
            }
            var restoredClues: [Int: Character] = [:]
            if let savedClues = saved.revealedClues {
                for (idx, str) in savedClues {
                    if let ch = str.uppercased().first, idx >= 0 && idx < WordsEvaluator.wordLength {
                        restoredClues[idx] = ch
                    }
                }
            }
            revealedClues = restoredClues
            extraGuessesGranted = max(0, min(1, saved.extraGuessesGranted ?? 0))
            rebuildKeyboardStates()
            if saved.isCompleted {
                isDailyAlreadyCompletedPriorToOpen = true
                if saved.didWin {
                    status = .won(attempts: rows.count, pointsEarned: saved.pointsAwarded)
                } else {
                    status = .lost(answer: saved.targetWord)
                }
            } else {
                isDailyAlreadyCompletedPriorToOpen = false
                status = (rows.count >= maxAttemptsForCurrentRound) ? .awaitingExtraGuessOffer : .playing
            }
        } else {
            isDailyAlreadyCompletedPriorToOpen = false
            rows = []
            revealedClues = [:]
            extraGuessesGranted = 0
            keyboardStates = [:]
            status = .playing
            persistInProgressDaily(isCompleted: false, didWin: false, pointsAwarded: 0)
        }
    }

    func startArcadeRun(
        difficulty: WordsDifficulty,
        timed: Bool,
        overrideWord: String? = nil
    ) {
        self.mode = .arcade
        self.difficulty = difficulty
        self.isTimedArcadeEnabled = timed
        persistence.savedDifficulty = difficulty
        persistence.savedTimedArcade = timed

        self.arcadeScore = 0
        self.arcadeRound = 1
        self.isDailyAlreadyCompletedPriorToOpen = false
        setupNewNonDailyPuzzle(overrideWord: overrideWord)
    }

    func advanceNextArcadeRound(overrideWord: String? = nil) {
        guard mode == .arcade else { return }
        arcadeRound += 1
        setupNewNonDailyPuzzle(overrideWord: overrideWord)
    }

    private func setupNewNonDailyPuzzle(overrideWord: String?) {
        if recentSessionWords.count > 250 {
            recentSessionWords.removeAll()
        }
        let chosen = overrideWord?.uppercased() ?? WordsDictionary.randomAnswer(
            difficulty: difficulty,
            arcadeRound: mode == .arcade ? arcadeRound : 1,
            excluding: recentSessionWords
        )
        recentSessionWords.insert(chosen)
        targetWord = chosen
        rows = []
        currentInput = []
        revealedClues = [:]
        extraGuessesGranted = 0
        keyboardStates = [:]
        status = .playing

        if mode == .arcade && isTimedArcadeEnabled {
            // Progressive timer pressure in Arcade Mode (gentle 4s step-down per round, 45s floor)
            let base = difficulty.timedSeconds
            let reduction = (arcadeRound - 1) * 4
            remainingSeconds = TimeInterval(max(45, base - reduction))
        } else {
            remainingSeconds = 0
        }
    }

    // MARK: - Input, Clues, Extra Guesses & Submission

    @discardableResult
    func appendLetter(_ rawChar: Character) -> Bool {
        guard status == .playing, currentInput.count < WordsEvaluator.wordLength else { return false }
        let upper = String(rawChar).uppercased()
        guard let ch = upper.first, ch.isASCII, ch.isLetter else { return false }
        currentInput.append(ch)
        return true
    }

    @discardableResult
    func deleteLastLetter() -> Bool {
        guard status == .playing, !currentInput.isEmpty else { return false }
        currentInput.removeLast()
        return true
    }

    func undiscoveredTargetIndices() -> [Int] {
        var exactIndices = Set<Int>(revealedClues.keys)
        for row in rows {
            for (idx, fb) in row.feedbacks.enumerated() where fb == .correct {
                exactIndices.insert(idx)
            }
        }
        return (0..<WordsEvaluator.wordLength).filter { !exactIndices.contains($0) }
    }

    /// Reveals an undiscovered letter at its exact position in the hidden word.
    @discardableResult
    func revealNextClue() -> (index: Int, letter: Character)? {
        guard status == .playing else { return nil }
        let candidates = undiscoveredTargetIndices()
        guard !candidates.isEmpty else { return nil }

        let targetChars = Array(targetWord)
        // Prefer letters not already confirmed even as .present if possible
        let unconfirmedPool = candidates.filter { idx in
            let ch = targetChars[idx]
            return keyboardStates[ch] != .present && keyboardStates[ch] != .correct
        }
        let chosenIndex = (unconfirmedPool.randomElement() ?? candidates.randomElement())!
        let revealedChar = targetChars[chosenIndex]
        revealedClues[chosenIndex] = revealedChar
        rebuildKeyboardStates()

        if mode == .daily {
            persistInProgressDaily(isCompleted: false, didWin: false, pointsAwarded: 0)
        }
        return (chosenIndex, revealedChar)
    }

    /// Grants 1 extra guess attempt (expanding the board from 6 to 7 rows), once per puzzle.
    @discardableResult
    func grantExtraGuess() -> Bool {
        guard extraGuessesGranted == 0,
              (status == .playing || status == .awaitingExtraGuessOffer) else {
            return false
        }
        extraGuessesGranted = 1
        if status == .awaitingExtraGuessOffer {
            status = .playing
        }
        if mode == .arcade && isTimedArcadeEnabled && remainingSeconds < 30 {
            remainingSeconds += 30
        }
        if mode == .daily {
            persistInProgressDaily(isCompleted: false, didWin: false, pointsAwarded: 0)
        }
        return true
    }

    /// Finalizes a loss when the player declines the extra-guess offer after exhausting attempt 6.
    func declineExtraGuessAndFinishLoss() {
        guard status == .awaitingExtraGuessOffer else { return }
        status = .lost(answer: targetWord)
        finalizeRoundOutcome(didWin: false, attempts: rows.count, pointsEarned: 0)
    }

    func submitCurrentGuess(
        now: Date = Date(),
        calendar: Calendar = .current,
        deferLossForExtraGuessOffer: Bool = false
    ) -> Result<WordsEvaluatedRow, WordsGuessRejection> {
        guard status == .playing else {
            return .failure(.roundAlreadyFinished)
        }
        guard currentInput.count == WordsEvaluator.wordLength else {
            return .failure(.incompleteWord)
        }

        let guess = String(currentInput)
        guard WordsDictionary.isValidGuess(guess) else {
            return .failure(.notInDictionary)
        }

        let feedbacks = WordsEvaluator.evaluate(guess: guess, target: targetWord)
        let evaluatedRow = WordsEvaluatedRow(word: guess, feedbacks: feedbacks)
        rows.append(evaluatedRow)
        currentInput = []
        rebuildKeyboardStates()

        let isWin = (guess == targetWord)
        let isExhausted = (rows.count >= maxAttemptsForCurrentRound)

        if isWin {
            let attemptNumber = rows.count
            let earned = WordsEvaluator.points(forAttempt: attemptNumber, didWin: true)
            status = .won(attempts: attemptNumber, pointsEarned: earned)
            finalizeRoundOutcome(didWin: true, attempts: attemptNumber, pointsEarned: earned)
        } else if isExhausted {
            if deferLossForExtraGuessOffer && extraGuessesGranted == 0 {
                status = .awaitingExtraGuessOffer
                if mode == .daily {
                    persistInProgressDaily(isCompleted: false, didWin: false, pointsAwarded: 0)
                }
            } else {
                status = .lost(answer: targetWord)
                finalizeRoundOutcome(didWin: false, attempts: rows.count, pointsEarned: 0)
            }
        } else if mode == .daily {
            // Persist mid-round daily guesses so leaving & returning restores exact state
            persistInProgressDaily(isCompleted: false, didWin: false, pointsAwarded: 0)
        }

        return .success(evaluatedRow)
    }

    private func rebuildKeyboardStates() {
        var map = WordsEvaluator.aggregateKeyboardFeedback(from: rows)
        for ch in revealedClues.values {
            map[ch] = .correct
        }
        keyboardStates = map
    }

    private func persistInProgressDaily(isCompleted: Bool, didWin: Bool, pointsAwarded: Int) {
        let clueStrings = Dictionary(uniqueKeysWithValues: revealedClues.map { ($0.key, String($0.value)) })
        let progress = WordsDailyProgress(
            dateKey: dailyDateKey,
            puzzleNumber: dailyPuzzleNumber,
            targetWord: targetWord,
            submittedGuesses: rows.map(\.word),
            isCompleted: isCompleted,
            didWin: didWin,
            pointsAwarded: pointsAwarded,
            revealedClues: clueStrings.isEmpty ? nil : clueStrings,
            extraGuessesGranted: extraGuessesGranted > 0 ? extraGuessesGranted : nil
        )
        persistence.saveDailyProgress(progress)
    }

    /// Invoked by the countdown clock when Timed Arcade hits 0.0s.
    @discardableResult
    func tickTimer(elapsed: TimeInterval) -> Bool {
        guard isTimerActive, elapsed > 0 else { return false }
        remainingSeconds = max(0, remainingSeconds - elapsed)
        if remainingSeconds <= 0 {
            currentInput = []
            status = .lost(answer: targetWord)
            finalizeRoundOutcome(didWin: false, attempts: rows.count, pointsEarned: 0)
            return true
        }
        return false
    }

    // MARK: - Stats, Streaks & Leaderboard Reporting

    private func refreshDailyStreakIfExpired(currentDateKey: String) {
        guard let lastWonKey = stats.lastWonDailyDateKey else { return }
        if lastWonKey == currentDateKey { return }
        if !WordsDictionary.isNextCalendarDay(from: lastWonKey, to: currentDateKey) {
            if stats.currentDailyStreak != 0 {
                stats.currentDailyStreak = 0
                persistence.saveStats(stats)
            }
        }
    }

    private func finalizeRoundOutcome(didWin: Bool, attempts: Int, pointsEarned: Int) {
        switch mode {
        case .daily:
            // Prevent replaying the same daily puzzle for extra points or duplicate streak increments
            let alreadyCompletedToday = (stats.lastCompletedDailyDateKey == dailyDateKey)
            let awarded = alreadyCompletedToday ? (persistence.loadDailyProgress()?.pointsAwarded ?? 0) : pointsEarned
            persistInProgressDaily(isCompleted: true, didWin: didWin, pointsAwarded: awarded)
            guard !alreadyCompletedToday else { return }

            stats.lastCompletedDailyDateKey = dailyDateKey
            stats.totalPuzzlesPlayed += 1

            if didWin {
                stats.totalPuzzlesWon += 1
                stats.totalAttemptsInWins += attempts
                if attempts >= 1 && attempts <= 6 {
                    stats.guessDistribution[attempts - 1] += 1
                }
                stats.dailyChallengePoints += pointsEarned
                stats.currentWinStreak += 1
                stats.longestWinStreak = max(stats.longestWinStreak, stats.currentWinStreak)

                if let prevWonKey = stats.lastWonDailyDateKey,
                   WordsDictionary.isNextCalendarDay(from: prevWonKey, to: dailyDateKey) {
                    stats.currentDailyStreak += 1
                } else {
                    stats.currentDailyStreak = 1
                }
                stats.lastWonDailyDateKey = dailyDateKey
                stats.longestDailyStreak = max(stats.longestDailyStreak, stats.currentDailyStreak)
            } else {
                stats.currentWinStreak = 0
                stats.currentDailyStreak = 0
            }

            persistence.saveStats(stats)
            submitLeaderboardsIfNeeded(
                arcadeBest: nil,
                dailyPoints: stats.dailyChallengePoints,
                longestStreak: stats.longestWinStreak
            )

        case .arcade:
            stats.totalPuzzlesPlayed += 1
            if didWin {
                arcadeScore += pointsEarned
                stats.totalPuzzlesWon += 1
                stats.totalAttemptsInWins += attempts
                if attempts >= 1 && attempts <= 6 {
                    stats.guessDistribution[attempts - 1] += 1
                }
                stats.currentWinStreak += 1
                stats.longestWinStreak = max(stats.longestWinStreak, stats.currentWinStreak)
                if arcadeScore > stats.bestArcadeScore {
                    stats.bestArcadeScore = arcadeScore
                }
                persistence.saveStats(stats)

                if reportToGlobalManagers {
                    ScoreManager.shared.updateHighScore(for: .words, score: stats.bestArcadeScore)
                }
                submitLeaderboardsIfNeeded(
                    arcadeBest: stats.bestArcadeScore,
                    dailyPoints: nil,
                    longestStreak: stats.longestWinStreak
                )
            } else {
                stats.currentWinStreak = 0
                persistence.saveStats(stats)
                // Submit final Arcade run score on game over if > 0
                if arcadeScore > 0 {
                    submitLeaderboardsIfNeeded(
                        arcadeBest: max(arcadeScore, stats.bestArcadeScore),
                        dailyPoints: nil,
                        longestStreak: nil
                    )
                }
            }
        }
    }

    private func submitLeaderboardsIfNeeded(
        arcadeBest: Int?,
        dailyPoints: Int?,
        longestStreak: Int?
    ) {
        guard reportToGlobalManagers else { return }
        if let arcadeBest, arcadeBest > 0 {
            GameCenterManager.shared.submitScore(arcadeBest, for: .words)
        }
        if let dailyPoints, dailyPoints > 0 {
            GameCenterManager.shared.submitCustomLeaderboardScore(
                dailyPoints,
                leaderboardID: GameCenterManager.wordsDailyPointsLeaderboardID
            )
        }
        if let longestStreak, longestStreak > 0 {
            GameCenterManager.shared.submitCustomLeaderboardScore(
                longestStreak,
                leaderboardID: GameCenterManager.wordsLongestStreakLeaderboardID
            )
        }
    }
}
