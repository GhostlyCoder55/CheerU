import Foundation
import SwiftUI
import AVFoundation

// MARK: - WORDS Game Modes & Difficulty

enum WordsGameMode: String, CaseIterable, Codable, Identifiable {
    case daily = "daily"
    case arcade = "arcade"

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .daily:
            return LanguageManager.shared.tr("Daily", "Quotidien", "Diario")
        case .arcade:
            return LanguageManager.shared.tr("Arcade", "Arcade", "Arcade")
        }
    }

    var localizedFullTitle: String {
        switch self {
        case .daily:
            return LanguageManager.shared.tr("Daily Challenge", "Défi Quotidien", "Reto Diario")
        case .arcade:
            return LanguageManager.shared.tr("Arcade Mode", "Mode Arcade", "Modo Arcade")
        }
    }

    var localizedSubtitle: String {
        switch self {
        case .daily:
            return LanguageManager.shared.tr(
                "One shared puzzle per day. Build your daily streak.",
                "Un mot commun par jour. Gardez votre série.",
                "Un reto común al día. Mantén tu racha."
            )
        case .arcade:
            return LanguageManager.shared.tr(
                "Unlimited rounds, escalating challenge & high scores.",
                "Manches illimitées, difficulté croissante et score.",
                "Rondas ilimitadas, dificultad creciente y récord."
            )
        }
    }

    var iconName: String {
        switch self {
        case .daily:    return "calendar"
        case .arcade:   return "arcade.stick.console.fill"
        }
    }
}

enum WordsDifficulty: String, CaseIterable, Codable, Identifiable {
    case easy = "easy"
    case normal = "normal"
    case hard = "hard"

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .easy:
            return LanguageManager.shared.tr("Easy", "Facile", "Fácil")
        case .normal:
            return LanguageManager.shared.tr("Normal", "Normal", "Normal")
        case .hard:
            return LanguageManager.shared.tr("Hard", "Difficile", "Difícil")
        }
    }

    var localizedDescription: String {
        switch self {
        case .easy:
            return LanguageManager.shared.tr(
                "Everyday familiar 5-letter words",
                "Mots anglais courants et familiers",
                "Palabras cotidianas y familiares"
            )
        case .normal:
            return LanguageManager.shared.tr(
                "Balanced mix of classic & tricky words",
                "Équilibre entre mots courants et subtils",
                "Equilibrio de palabras comunes y retadoras"
            )
        case .hard:
            return LanguageManager.shared.tr(
                "Challenging vocabulary & double letters",
                "Vocabulaire exigeant et lettres doublées",
                "Vocabulario exigente y letras dobles"
            )
        }
    }

    /// Countdown seconds per round when Timed Challenge is enabled in Arcade Mode.
    var timedSeconds: Int {
        switch self {
        case .easy:   return 120
        case .normal: return 90
        case .hard:   return 75
        }
    }
}

// MARK: - Visual Palette Theme (Midnight Amethyst Default + Classic Arcade Green)

enum WordsPaletteTheme: String, CaseIterable, Codable, Identifiable {
    case midnightAmethyst = "midnightAmethyst"

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .midnightAmethyst:
            return LanguageManager.shared.tr("Midnight Amethyst", "Améthyste Nuit", "Amatista Nocturna")
        }
    }

    var backgroundPrimary: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0x090710) // Midnight black
        }
    }

    var backgroundSecondary: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0x171225) // Deep plum
        }
    }

    var correctColor: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0xA78BFA) // Lavender purple (#A78BFA)
        }
    }

    var presentColor: Color {
        // Electric gold (#F5C451) across both palettes for crystal-clear contrast
        Color(hex: 0xF5C451)
    }

    var absentColor: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0x302442) // Dark plum grey (#302442)
        }
    }

    var emptyTileFill: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0x171225)
        }
    }

    var emptyTileStroke: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0x302442).opacity(0.95)
        }
    }

    var highlightColor: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0xD8B4FE) // Soft lavender (#D8B4FE)
        }
    }

    var specialEffectColor: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0xE879F9) // Magenta (#E879F9)
        }
    }

    var keyDefaultFill: Color {
        switch self {
        case .midnightAmethyst: return Color(hex: 0x241C38)
        }
    }

    var shareCorrectEmoji: String {
        switch self {
        case .midnightAmethyst: return "🟪"
        }
    }

    var sharePresentEmoji: String { "🟨" }
    var shareAbsentEmoji: String  { "⬛" }
}

// MARK: - Tile & Letter Feedback State

enum WordsLetterFeedback: Int, Codable, Equatable, Comparable {
    case empty = 0
    case typing = 1
    case absent = 2
    case present = 3
    case correct = 4

    static func < (lhs: WordsLetterFeedback, rhs: WordsLetterFeedback) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

struct WordsEvaluatedRow: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    let word: String
    let feedbacks: [WordsLetterFeedback]
}

enum WordsRoundStatus: Equatable {
    case playing
    case awaitingExtraGuessOffer
    case won(attempts: Int, pointsEarned: Int)
    case lost(answer: String)

    var isTerminal: Bool {
        switch self {
        case .playing, .awaitingExtraGuessOffer: return false
        case .won, .lost: return true
        }
    }
}

enum WordsGuessRejection: Error, Equatable {
    case incompleteWord
    case notInDictionary
    case roundAlreadyFinished
}

// MARK: - Persistent Statistics & Daily State

struct WordsStats: Codable, Equatable {
    var bestArcadeScore: Int = 0
    var dailyChallengePoints: Int = 0
    var totalPuzzlesPlayed: Int = 0
    var totalPuzzlesWon: Int = 0
    var currentWinStreak: Int = 0
    var longestWinStreak: Int = 0
    var currentDailyStreak: Int = 0
    var longestDailyStreak: Int = 0
    var lastCompletedDailyDateKey: String? = nil
    var lastWonDailyDateKey: String? = nil
    var totalAttemptsInWins: Int = 0
    var guessDistribution: [Int] = Array(repeating: 0, count: 6)

    var winPercentage: Int {
        guard totalPuzzlesPlayed > 0 else { return 0 }
        return Int((Double(totalPuzzlesWon) / Double(totalPuzzlesPlayed) * 100.0).rounded())
    }

    var averageAttempts: Double {
        guard totalPuzzlesWon > 0 else { return 0.0 }
        return Double(totalAttemptsInWins) / Double(totalPuzzlesWon)
    }
}

struct WordsDailyProgress: Codable, Equatable {
    let dateKey: String
    let puzzleNumber: Int
    let targetWord: String
    var submittedGuesses: [String]
    var isCompleted: Bool
    var didWin: Bool
    var pointsAwarded: Int
    var revealedClues: [Int: String]? = nil
    var extraGuessesGranted: Int? = nil
}

// MARK: -Synthesized Pixel-Arcade Sound Identity for WORDS

final class WordsAudioController: @unchecked Sendable {
    static let shared = WordsAudioController()

    enum Effect: CaseIterable {
        case letterEntered
        case letterDeleted
        case guessSubmitted
        case correctLetter
        case presentLetter
        case wrongLetter
        case correctWord
        case gameOver
        case newRound
        case buttonTap
    }

    private let queue = DispatchQueue(label: "com.gc.cheerup.words.audio", qos: .userInitiated)
    private var pools: [Effect: [AVAudioPlayer]] = [:]
    private var lastPlayTimestamp: [Effect: TimeInterval] = [:]
    private let poolSize = 3

    private init() {
        queue.async { [weak self] in
            self?.preloadSynthesizedPools()
        }
    }

    func play(_ effect: Effect) {
        guard AudioManager.shared.isEnabled else { return }
        queue.async { [weak self] in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            let minGap: TimeInterval = (effect == .letterEntered || effect == .letterDeleted) ? 0.025 : 0.04
            if let prev = self.lastPlayTimestamp[effect], now - prev < minGap {
                return
            }
            self.lastPlayTimestamp[effect] = now

            guard let pool = self.pools[effect], !pool.isEmpty else { return }
            if let idle = pool.first(where: { !$0.isPlaying }) {
                idle.currentTime = 0
                idle.play()
            } else {
                pool[0].currentTime = 0
                pool[0].play()
            }
        }
    }

    private func preloadSynthesizedPools() {
        for effect in Effect.allCases {
            let (wavData, volume) = Self.makeWAV(for: effect)
            guard let wavData else { continue }
            var players: [AVAudioPlayer] = []
            players.reserveCapacity(poolSize)
            for _ in 0..<poolSize {
                if let p = try? AVAudioPlayer(data: wavData) {
                    p.prepareToPlay()
                    p.volume = volume
                    players.append(p)
                }
            }
            pools[effect] = players
        }
    }

    // MARK: - Procedural 8-Bit / 16-Bit Arcade Waveform Synthesis

    private static func makeWAV(for effect: Effect) -> (Data?, Float) {
        let sr = 44100
        switch effect {
        case .letterEntered:
            // Short mechanical pixel key-click (crisp transient + high wood/switch pop)
            return (synthToneSweep(sr: sr, duration: 0.036, f0: 980, f1: 540, squareMix: 0.35, noiseMix: 0.25, decay: 68.0), 0.55)

        case .letterDeleted:
            // Soft digital reverse blip
            return (synthToneSweep(sr: sr, duration: 0.055, f0: 460, f1: 270, squareMix: 0.25, noiseMix: 0.05, decay: 38.0), 0.50)

        case .guessSubmitted:
            // Retro arcade confirmation two-step chirp
            let notes: [(Double, Double, Double, Double)] = [
                (0.00, 0.055, 523.25, 0.35), // C5
                (0.055, 0.125, 659.25, 0.35) // E5
            ]
            return (synthNoteSequence(sr: sr, duration: 0.13, notes: notes, decay: 22.0), 0.58)

        case .correctLetter:
            // Bright digital chime
            let notes: [(Double, Double, Double, Double)] = [
                (0.00, 0.14, 880.0, 0.30) // A5 bright bell/pulse
            ]
            return (synthNoteSequence(sr: sr, duration: 0.15, notes: notes, decay: 18.0, harmonic2: 0.28), 0.62)

        case .presentLetter:
            // Warm mid chime for yellow wrong-spot match
            let notes: [(Double, Double, Double, Double)] = [
                (0.00, 0.12, 659.25, 0.28) // E5
            ]
            return (synthNoteSequence(sr: sr, duration: 0.13, notes: notes, decay: 20.0, harmonic2: 0.18), 0.54)

        case .wrongLetter:
            // Muted electronic thud
            return (synthToneSweep(sr: sr, duration: 0.075, f0: 210, f1: 135, squareMix: 0.15, noiseMix: 0.08, decay: 30.0), 0.44)

        case .correctWord:
            // Satisfying 8-bit victory jingle (A4 -> C#5 -> E5 -> A5)
            let notes: [(Double, Double, Double, Double)] = [
                (0.00, 0.09, 440.00, 0.42),
                (0.09, 0.18, 554.37, 0.42),
                (0.18, 0.28, 659.25, 0.42),
                (0.28, 0.62, 880.00, 0.38)
            ]
            return (synthNoteSequence(sr: sr, duration: 0.64, notes: notes, decay: 5.5, harmonic2: 0.25), 0.72)

        case .gameOver:
            // Short descending arcade sound (E4 -> Eb4 -> D4 -> B3)
            let notes: [(Double, Double, Double, Double)] = [
                (0.00, 0.11, 329.63, 0.38),
                (0.11, 0.22, 311.13, 0.38),
                (0.22, 0.34, 293.66, 0.38),
                (0.34, 0.56, 246.94, 0.35)
            ]
            return (synthNoteSequence(sr: sr, duration: 0.58, notes: notes, decay: 6.5, harmonic2: 0.15), 0.62)

        case .newRound:
            // Retro electronic startup sound
            let notes: [(Double, Double, Double, Double)] = [
                (0.00, 0.06, 392.00, 0.32), // G4
                (0.06, 0.12, 523.25, 0.32), // C5
                (0.12, 0.24, 783.99, 0.28)  // G5
            ]
            return (synthNoteSequence(sr: sr, duration: 0.25, notes: notes, decay: 12.0, harmonic2: 0.22), 0.55)

        case .buttonTap:
            // Subtle UI click
            return (synthToneSweep(sr: sr, duration: 0.028, f0: 760, f1: 520, squareMix: 0.20, noiseMix: 0.10, decay: 80.0), 0.45)
        }
    }

    private static func synthToneSweep(
        sr: Int,
        duration: Double,
        f0: Double,
        f1: Double,
        squareMix: Double,
        noiseMix: Double,
        decay: Double
    ) -> Data? {
        let count = max(1, Int(duration * Double(sr)))
        var pcm = [Int16](repeating: 0, count: count)
        var phase = 0.0
        var rng: UInt64 = 0xA5A5_1337_BEEF_CAFE

        for i in 0..<count {
            let t = Double(i) / Double(sr)
            let progress = t / duration
            let freq = f0 + (f1 - f0) * progress
            phase += 2.0 * .pi * freq / Double(sr)

            let sine = sin(phase)
            let square = sine >= 0 ? 0.65 : -0.65
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double(Int64(bitPattern: rng) >> 33) / Double(Int32.max)

            let attack = min(1.0, t / 0.002)
            let env = attack * exp(-t * decay)
            let raw = ((1.0 - squareMix) * sine + squareMix * square + noiseMix * noise * exp(-t * 110.0)) * env
            let clamped = max(-0.95, min(0.95, raw))
            pcm[i] = Int16(clamped * 32767.0)
        }
        return encodeWAV(pcm: pcm, sampleRate: sr)
    }

    private static func synthNoteSequence(
        sr: Int,
        duration: Double,
        notes: [(start: Double, end: Double, freq: Double, squareMix: Double)],
        decay: Double,
        harmonic2: Double = 0.20
    ) -> Data? {
        let count = max(1, Int(duration * Double(sr)))
        var pcm = [Int16](repeating: 0, count: count)
        var phase = 0.0

        for i in 0..<count {
            let t = Double(i) / Double(sr)
            guard let n = notes.first(where: { t >= $0.start && t < $0.end }) else { continue }
            let nt = t - n.start
            let attack = min(1.0, nt / 0.005)
            let release = min(1.0, max(0.0, (n.end - t) / 0.018))
            let env = attack * release * exp(-nt * decay)

            phase += 2.0 * .pi * n.freq / Double(sr)
            let s1 = sin(phase)
            let sq = s1 >= 0 ? 0.6 : -0.6
            let s2 = sin(phase * 2.0) * harmonic2
            let wave = (1.0 - n.squareMix) * s1 + n.squareMix * sq + s2
            let sample = tanh(wave * env * 1.05) * 0.85
            pcm[i] = Int16(max(-32767.0, min(32767.0, sample * 32767.0)))
        }
        return encodeWAV(pcm: pcm, sampleRate: sr)
    }

    private static func encodeWAV(pcm: [Int16], sampleRate: Int) -> Data? {
        guard !pcm.isEmpty else { return nil }
        let dataBytes = pcm.count * 2
        let riffSize = 36 + dataBytes
        var data = Data(capacity: 44 + dataBytes)

        func appendU32(_ v: UInt32) { var le = v.littleEndian; data.append(Data(bytes: &le, count: 4)) }
        func appendU16(_ v: UInt16) { var le = v.littleEndian; data.append(Data(bytes: &le, count: 2)) }

        data.append(Data("RIFF".utf8))
        appendU32(UInt32(riffSize))
        data.append(Data("WAVE".utf8))
        data.append(Data("fmt ".utf8))
        appendU32(16)
        appendU16(1)
        appendU16(1)
        appendU32(UInt32(sampleRate))
        appendU32(UInt32(sampleRate * 2))
        appendU16(2)
        appendU16(16)
        data.append(Data("data".utf8))
        appendU32(UInt32(dataBytes))

        pcm.withUnsafeBufferPointer { ptr in
            if let base = ptr.baseAddress {
                data.append(UnsafeBufferPointer(
                    start: UnsafeRawPointer(base).assumingMemoryBound(to: UInt8.self),
                    count: dataBytes
                ))
            }
        }
        return data
    }
}
