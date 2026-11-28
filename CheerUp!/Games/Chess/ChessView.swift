import SwiftUI
import SpriteKit
import Combine

// MARK: - Chess View Model

@Observable
@MainActor
final class ChessViewModel: ChessSceneDelegate {
    private(set) var engine = ChessSessionEngine(difficulty: .intermediate, timeControl: .untimed)
    let scene: ChessScene

    var gameMode: ChessGameMode = .vsAI
    var difficulty: ChessDifficulty = .intermediate
    var humanColor: PieceColor = .light
    var timeControl: ChessTimeControl = .untimed
    var showModeSetup: Bool = true
    var selectedSquare: ChessSquare? = nil
    var highlightedMoves: [ChessMove] = []
    var pendingPromotion: PendingPromotion? = nil

    var isPaused: Bool = false
    var isThinking: Bool = false
    var isAnimating: Bool = false
    var status: ChessGameStatus = .playing
    var turn: PieceColor = .light
    var lastMoveNotation: String = ""
    var fullMoveNumber: Int = 1
    var canUndoHistory: Bool = false

    var activeControllableColor: PieceColor {
        gameMode == .twoPlayer ? turn : humanColor
    }

    var isUndoAvailable: Bool {
        gameMode == .vsAI && canUndoHistory && !isAnimating && !status.isTerminal && pendingPromotion == nil && !showModeSetup && !isPaused
    }

    var whiteTimeRemaining: TimeInterval = 0
    var blackTimeRemaining: TimeInterval = 0

    // MiniCheerUp! Mascot & Speech Bubble State
    var mascotMood: MascotMood = .happy
    var speechText: String = LanguageManager.shared.tr(
        "Pick your challenge to begin the match!",
        "Choisissez votre niveau pour commencer !",
        "¡Elige la dificultad para empezar!"
    )

    // Dynamic arcade callout pill ("CHECK!", "CASTLED!", "PROMOTION!")
    var calloutText: String? = nil
    var calloutColor: Color = Color(hex: 0xF3DDB0)
    private var calloutGeneration: Int = 0

    private var aiTask: Task<Void, Never>?
    private var sessionToken: UUID = UUID()
    private var isActiveInForeground = true
    private var lastTickDate = Date()
    private var hasPresentedEndOfSessionAd = false
    private var hasRecordedOutcomeForMatch = false

    var gamesWon: Int = ScoreManager.shared.highScore(for: .chess)

    init() {
        self.scene = ChessScene()
        self.scene.gameDelegate = self
        self.scene.syncBoardImmediately(from: engine.state)
        syncPublishedState()
        RewardedAdManager.shared.preloadWheelsAdIfNeeded()
    }

    // MARK: - Lifecycle, Pause & Clocks

    func pauseGame() {
        guard !showModeSetup, !status.isTerminal, !isPaused else { return }
        isPaused = true
        scene.isGamePaused = true
        lastTickDate = Date()
    }

    func resumeGame() {
        guard isPaused else { return }
        isPaused = false
        scene.isGamePaused = false
        lastTickDate = Date()
    }

    func handleScenePhaseChange(_ phase: ScenePhase) {
        isActiveInForeground = (phase == .active)
        lastTickDate = Date()
        if phase != .active {
            pauseGame()
        } else if !showModeSetup && !status.isTerminal && !isPaused {
            scene.isGamePaused = false
        }
    }

    func tickClockIfNeeded(now: Date) {
        let elapsed = now.timeIntervalSince(lastTickDate)
        lastTickDate = now
        guard isActiveInForeground,
              !showModeSetup,
              !isPaused,
              pendingPromotion == nil,
              !status.isTerminal,
              timeControl.initialSeconds != nil,
              elapsed > 0, elapsed < 2.0 else { return }

        if let winner = engine.tickClock(elapsed: elapsed) {
            cancelAI()
            selectedSquare = nil
            highlightedMoves = []
            scene.clearSelectionAndMarkers()
            syncPublishedState()
            recordOutcomeIfNeeded(winner: winner)
            if gameMode == .twoPlayer {
                AudioManager.shared.play(.win)
                mascotMood = .party
                speechText = winner == .light
                    ? LanguageManager.shared.tr("Brown ran out of time! Cream wins!", "Temps des Bruns écoulé ! Victoire Crème !", "¡Tiempo de Marrón agotado! ¡Gana Crema!")
                    : LanguageManager.shared.tr("Cream ran out of time! Brown wins!", "Temps des Crèmes écoulé ! Victoire Brun !", "¡Tiempo de Crema agotado! ¡Gana Marrón!")
            } else {
                AudioManager.shared.play(winner == humanColor ? .win : .error)
                mascotMood = winner == humanColor ? .party : .sad
                speechText = winner == humanColor
                    ? LanguageManager.shared.tr("Opponent's clock ran out! Victory!", "Temps adverse écoulé ! Victoire !", "¡Tiempo rival agotado! ¡Victoria!")
                    : LanguageManager.shared.tr("Out of time! Better luck next game.", "Temps écoulé ! Retentez votre chance.", "¡Sin tiempo! Inténtalo de nuevo.")
            }
            presentEndOfSessionAdIfNeeded()
        } else {
            whiteTimeRemaining = engine.whiteTimeRemaining
            blackTimeRemaining = engine.blackTimeRemaining
        }
    }

    // MARK: - Match Setup & Game Controls

    func beginMatch(
        mode: ChessGameMode = .vsAI,
        difficulty: ChessDifficulty,
        playerColor: PieceColor,
        timeControl: ChessTimeControl
    ) {
        self.gameMode = mode
        self.difficulty = difficulty
        self.humanColor = mode == .twoPlayer ? .light : playerColor
        self.timeControl = timeControl
        self.showModeSetup = false
        startNewGame(mode: mode, difficulty: difficulty, playerColor: self.humanColor, timeControl: timeControl)
    }

    func openModeSetup() {
        cancelAI()
        sessionToken = UUID()
        isPaused = false
        isAnimating = false
        pendingPromotion = nil
        selectedSquare = nil
        highlightedMoves = []
        calloutText = nil
        scene.isGamePaused = false
        scene.clearSelectionAndMarkers()
        status = .playing
        showModeSetup = true
    }

    func startNewGame(
        mode: ChessGameMode? = nil,
        difficulty: ChessDifficulty? = nil,
        playerColor: PieceColor? = nil,
        timeControl: ChessTimeControl? = nil
    ) {
        cancelAI()
        sessionToken = UUID()
        if let mode { self.gameMode = mode }
        if let difficulty { self.difficulty = difficulty }
        if let playerColor { self.humanColor = playerColor }
        if let timeControl { self.timeControl = timeControl }

        let effectiveBoardColor: PieceColor = self.gameMode == .twoPlayer ? .light : self.humanColor
        scene.gameMode = self.gameMode
        scene.playerColor = effectiveBoardColor
        isPaused = false
        scene.isGamePaused = false
        hasPresentedEndOfSessionAd = false
        hasRecordedOutcomeForMatch = false
        gamesWon = ScoreManager.shared.highScore(for: .chess)
        RewardedAdManager.shared.preloadWheelsAdIfNeeded()
        engine.reset(difficulty: self.difficulty, timeControl: self.timeControl)
        selectedSquare = nil
        highlightedMoves = []
        pendingPromotion = nil
        calloutText = nil
        isAnimating = false
        lastTickDate = Date()
        scene.syncBoardImmediately(from: engine.state)
        syncPublishedState()

        mascotMood = .happy
        if self.gameMode == .twoPlayer {
            speechText = LanguageManager.shared.tr(
                "Two-player match! Cream moves first!",
                "Match à 2 joueurs ! Trait aux Crèmes !",
                "¡Partida de 2 jugadores! ¡Mueven Crema!"
            )
        } else if self.humanColor == .light {
            speechText = LanguageManager.shared.tr(
                "Tap or drag any cream piece to make your move!",
                "Touchez ou glissez une pièce crème pour jouer !",
                "¡Toca o arrastra una pieza crema para mover!"
            )
        } else {
            speechText = LanguageManager.shared.tr(
                "Cream moves first! AI opening...",
                "Les crèmes jouent d'abord ! Ouverture de l'IA...",
                "¡Mueven las crema primero! Apertura de la IA..."
            )
            scheduleAIMove()
        }
        HapticsManager.shared.selection()
    }

    /// Reverses the last move (2 plies in AI mode so both player & AI reply roll back; 1 ply in 2-player mode).
    func undoMove() {
        guard isUndoAvailable else { return }
        cancelAI()
        sessionToken = UUID()

        let undone = engine.undo(mode: gameMode, humanColor: humanColor)
        guard undone > 0 else { return }

        selectedSquare = nil
        highlightedMoves = []
        pendingPromotion = nil
        calloutText = nil
        isAnimating = false
        lastTickDate = Date()
        scene.syncBoardImmediately(from: engine.state)
        syncPublishedState()

        AudioManager.shared.play(.switchOff)
        HapticsManager.shared.selection()
        mascotMood = .happy
        if gameMode == .twoPlayer {
            speechText = turn == .light
                ? LanguageManager.shared.tr("Move undone! Cream to move.", "Coup annulé ! Trait aux Crèmes.", "¡Jugada deshecha! Mueven Crema.")
                : LanguageManager.shared.tr("Move undone! Brown to move.", "Coup annulé ! Trait aux Bruns.", "¡Jugada deshecha! Mueven Marrón.")
        } else {
            speechText = LanguageManager.shared.tr(
                "Move undone! Try a fresh strategy.",
                "Coup annulé ! Essayez une autre idée.",
                "¡Jugada deshecha! Prueba otra estrategia."
            )
        }
    }

    func selectPromotion(_ move: ChessMove) {
        pendingPromotion = nil
        executeMoveWithAnimation(move, byHuman: true)
    }

    func cleanupOnExit() {
        cancelAI()
        sessionToken = UUID()
    }

    // MARK: - ChessSceneDelegate (Tap & Drag)

    func chessSceneDidTapSquare(_ square: ChessSquare) {
        handleBoardTap(square)
    }

    private func matchesMoveDestination(_ move: ChessMove, targetSquare: ChessSquare) -> Bool {
        if move.to == targetSquare { return true }
        if move.isCastlingKingside && targetSquare == ChessSquare(file: 7, rank: move.from.rank) { return true }
        if move.isCastlingQueenside && targetSquare == ChessSquare(file: 0, rank: move.from.rank) { return true }
        return false
    }

    func chessSceneDidDragPiece(from: ChessSquare, to: ChessSquare) -> Bool {
        guard !showModeSetup, !isAnimating, !isThinking, !isPaused, pendingPromotion == nil else { return false }
        let moverColor = activeControllableColor
        guard !status.isTerminal, turn == moverColor else { return false }

        let legal = engine.state.legalMoves(from: from).filter { matchesMoveDestination($0, targetSquare: to) }
        guard !legal.isEmpty else { return false }

        selectedSquare = nil
        highlightedMoves = []
        scene.clearSelectionAndMarkers()

        if legal.count > 1, legal.allSatisfy({ $0.promotion != nil }) {
            scene.syncBoardImmediately(from: engine.state)
            pendingPromotion = PendingPromotion(from: from, to: to, color: moverColor, options: legal)
            AudioManager.shared.play(.tap)
            return true
        } else if let move = legal.first {
            executeMoveWithAnimation(move, byHuman: true)
            return true
        }
        return false
    }

    private func handleBoardTap(_ square: ChessSquare) {
        guard !showModeSetup, !isAnimating, !isThinking, !isPaused, pendingPromotion == nil else { return }
        let moverColor = activeControllableColor
        guard !status.isTerminal, turn == moverColor else { return }

        if let _ = selectedSquare {
            let matchingMoves = highlightedMoves.filter { matchesMoveDestination($0, targetSquare: square) }
            if !matchingMoves.isEmpty {
                if matchingMoves.count > 1, matchingMoves.allSatisfy({ $0.promotion != nil }) {
                    selectedSquare = nil
                    highlightedMoves = []
                    scene.clearSelectionAndMarkers()
                    pendingPromotion = PendingPromotion(
                        from: matchingMoves[0].from,
                        to: square,
                        color: moverColor,
                        options: matchingMoves
                    )
                    AudioManager.shared.play(.tap)
                    return
                } else if let move = matchingMoves.first {
                    selectedSquare = nil
                    highlightedMoves = []
                    executeMoveWithAnimation(move, byHuman: true)
                    return
                }
            }
        }

        if let tappedPiece = engine.state.piece(at: square), tappedPiece.color == moverColor {
            let legal = engine.state.legalMoves(from: square)
            if legal.isEmpty {
                selectedSquare = nil
                highlightedMoves = []
                scene.clearSelectionAndMarkers()
                let inCheck = engine.state.isKingInCheck(for: moverColor)
                let kingSq = engine.state.kingSquare(for: moverColor)
                scene.nudgeBlockedPiece(pieceID: tappedPiece.id, kingSquare: inCheck ? kingSq : nil)
                mascotMood = .wow
                speechText = inCheck
                    ? LanguageManager.shared.tr(
                        "Your King is in check! Move to protect the King.",
                        "Votre Roi est en échec ! Protégez le Roi.",
                        "¡Tu Rey está en jaque! Protege al Rey."
                    )
                    : LanguageManager.shared.tr(
                        "No legal moves for that piece right now!",
                        "Aucun coup légal pour cette pièce !",
                        "¡Esa pieza no tiene jugadas legales ahora!"
                    )
                return
            }

            selectedSquare = square
            highlightedMoves = legal
            scene.showSelection(pieceID: tappedPiece.id, legalMoves: legal)
            AudioManager.shared.play(.tap)
        } else {
            deselectSquare()
        }
    }

    private func deselectSquare() {
        selectedSquare = nil
        highlightedMoves = []
        scene.clearSelectionAndMarkers()
    }

    // MARK: - Move Execution & AI Pipeline

    private func recordOutcomeIfNeeded(winner: PieceColor?) {
        guard gameMode == .vsAI, !hasRecordedOutcomeForMatch else { return }
        hasRecordedOutcomeForMatch = true
        gamesWon = ScoreManager.shared.recordChessOutcome(winner: winner, humanColor: humanColor)
    }

    private func executeMoveWithAnimation(_ move: ChessMove, byHuman: Bool) {
        let activeToken = sessionToken
        guard engine.performMove(move) else { return }
        let postState = engine.state
        syncPublishedState()
        updateMascotAndCallout(for: move, status: postState.status, byHuman: byHuman)

        if postState.status.isTerminal {
            // Persist win streak immediately so exiting mid-animation never drops a win
            recordOutcomeIfNeeded(winner: postState.status.winner)
        }

        isAnimating = true
        scene.animateMove(move, resultingState: postState) { [weak self] in
            guard let self, self.sessionToken == activeToken else { return }
            self.isAnimating = false
            if postState.status.isTerminal {
                self.recordOutcomeIfNeeded(winner: postState.status.winner)
                self.presentEndOfSessionAdIfNeeded()
            } else if self.gameMode == .vsAI && postState.turn != self.humanColor {
                self.scheduleAIMove()
            }
        }
    }

    /// Presents a forced ad once when a Chess game session finishes.
    private func presentEndOfSessionAdIfNeeded() {
        guard !hasPresentedEndOfSessionAd else { return }
        hasPresentedEndOfSessionAd = true
        let activeToken = sessionToken

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 850_000_000)
            guard let self, self.sessionToken == activeToken, self.status.isTerminal else { return }
            RewardedAdManager.shared.presentWheelsAd(
                onRewardEarned: {
                    RewardedAdManager.shared.preloadWheelsAdIfNeeded()
                },
                onDismissedWithoutReward: {
                    RewardedAdManager.shared.preloadWheelsAdIfNeeded()
                }
            )
        }
    }

    private func scheduleAIMove() {
        cancelAI()
        let activeToken = sessionToken
        let boardSnapshot = engine.state
        let chosenDifficulty = difficulty
        isThinking = true

        aiTask = Task { [weak self] in
            let thinkStart = Date()
            let chosenMove = await Task.detached(priority: .userInitiated) {
                ChessAI.bestMove(for: boardSnapshot, difficulty: chosenDifficulty)
            }.value

            let elapsed = Date().timeIntervalSince(thinkStart)
            let minDelay: TimeInterval = 0.20
            if elapsed < minDelay {
                let waitNs = UInt64((minDelay - elapsed) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: waitNs)
            }

            guard let self, !Task.isCancelled, self.sessionToken == activeToken else { return }
            self.isThinking = false
            guard let move = chosenMove, !self.engine.state.status.isTerminal else { return }
            self.executeMoveWithAnimation(move, byHuman: false)
        }
    }

    private func cancelAI() {
        aiTask?.cancel()
        aiTask = nil
        isThinking = false
    }

    private func syncPublishedState() {
        status = engine.state.status
        turn = engine.state.turn
        fullMoveNumber = engine.state.fullMoveNumber
        lastMoveNotation = engine.state.lastMove?.notation ?? ""
        whiteTimeRemaining = engine.whiteTimeRemaining
        blackTimeRemaining = engine.blackTimeRemaining
        canUndoHistory = engine.canUndo(mode: gameMode, humanColor: humanColor)
    }

    private func triggerCallout(_ text: String, color: Color) {
        calloutGeneration += 1
        let gen = calloutGeneration
        calloutColor = color
        withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
            calloutText = text
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_700_000_000)
            if self.calloutGeneration == gen {
                withAnimation(.easeOut(duration: 0.25)) {
                    self.calloutText = nil
                }
            }
        }
    }

    private func updateMascotAndCallout(for move: ChessMove, status: ChessGameStatus, byHuman: Bool) {
        let isTwoPlayer = (gameMode == .twoPlayer)
        switch status {
        case .checkmate(let winner):
            let positiveColor = isTwoPlayer || winner == humanColor
            triggerCallout(
                LanguageManager.shared.tr("CHECKMATE!", "ÉCHEC ET MAT !", "¡JAQUE MATE!"),
                color: positiveColor ? Color(hex: 0xF3DDB0) : CheerUpColors.Tap.red
            )
            if isTwoPlayer {
                mascotMood = .party
                speechText = winner == .light
                    ? LanguageManager.shared.tr("CHECKMATE! Cream wins the match!", "ÉCHEC ET MAT ! Les Crèmes gagnent !", "¡JAQUE MATE! ¡Ganan las Crema!")
                    : LanguageManager.shared.tr("CHECKMATE! Brown wins the match!", "ÉCHEC ET MAT ! Les Bruns gagnent !", "¡JAQUE MATE! ¡Ganan las Marrón!")
            } else if winner == humanColor {
                mascotMood = .party
                speechText = LanguageManager.shared.tr("CHECKMATE! Brilliant victory!", "ÉCHEC ET MAT ! Magnifique victoire !", "¡JAQUE MATE! ¡Victoria brillante!")
            } else {
                mascotMood = .sad
                speechText = LanguageManager.shared.tr("Checkmate! Rematch anytime!", "Échec et mat ! On prend la revanche ?", "¡Jaque mate! ¿Revancha cuando quieras?")
            }
        case .check(let victimColor):
            if isTwoPlayer {
                triggerCallout(
                    LanguageManager.shared.tr("CHECK!", "ÉCHEC !", "¡JAQUE!"),
                    color: CheerUpColors.Tap.red
                )
                mascotMood = .wow
                speechText = victimColor == .light
                    ? LanguageManager.shared.tr("Cream's King is in check!", "Le Roi Crème est en échec !", "¡El Rey Crema está en jaque!")
                    : LanguageManager.shared.tr("Brown's King is in check!", "Le Roi Brun est en échec !", "¡El Rey Marrón está en jaque!")
            } else {
                let aiInCheck = victimColor != humanColor
                triggerCallout(
                    LanguageManager.shared.tr("CHECK!", "ÉCHEC !", "¡JAQUE!"),
                    color: aiInCheck ? Color(hex: 0x2EDB8A) : CheerUpColors.Tap.red
                )
                mascotMood = aiInCheck ? .party : .wow
                speechText = aiInCheck
                    ? LanguageManager.shared.tr("Nice check! Keep up the pressure!", "Joli échec ! Maintenez la pression !", "¡Buen jaque! ¡Sigue presionando!")
                    : LanguageManager.shared.tr("Watch out — your King is in check!", "Attention — votre Roi est en échec !", "¡Cuidado! ¡Tu Rey está en jaque!")
            }
        case .stalemate:
            triggerCallout(LanguageManager.shared.tr("STALEMATE", "PAT", "AHOGADO"), color: CheerUpColors.lightGrey)
            mascotMood = .sus
            speechText = LanguageManager.shared.tr("Stalemate! A hard-fought draw.", "Pat ! Match nul très disputé.", "¡Ahogado! Empate muy reñido.")
        case .drawFiftyMove, .drawThreefoldRepetition, .drawInsufficientMaterial:
            triggerCallout(LanguageManager.shared.tr("DRAW GAME", "MATCH NUL", "TABLAS"), color: CheerUpColors.lightGrey)
            mascotMood = .sus
            speechText = LanguageManager.shared.tr("Draw game! Well balanced.", "Partie nulle ! Bien équilibré.", "¡Tablas! Partida muy equilibrada.")
        default:
            if move.promotion != nil {
                triggerCallout(
                    LanguageManager.shared.tr("PROMOTION!", "PROMOTION !", "¡CORONACIÓN!"),
                    color: Color(hex: 0xF3DDB0)
                )
                mascotMood = (isTwoPlayer || byHuman) ? .party : .wow
                speechText = (isTwoPlayer || byHuman)
                    ? LanguageManager.shared.tr("Pawn promoted! Royal power unlocked!", "Pion promu ! Puissance royale !", "¡Peón coronado! ¡Nuevo poder real!")
                    : LanguageManager.shared.tr("Whoa! Opponent promoted a pawn!", "Oh ! L'adversaire a promu un pion !", "¡Vaya! ¡El rival coronó un peón!")
            } else if move.isCastling {
                triggerCallout(
                    LanguageManager.shared.tr("CASTLED!", "ROQUE !", "¡ENROQUE!"),
                    color: Color(hex: 0x22D3EE)
                )
                mascotMood = .happy
                speechText = LanguageManager.shared.tr("Crisp castling! King safely tucked.", "Joli roque ! Le Roi est à l'abri.", "¡Buen enroque! El Rey está seguro.")
            } else if move.isEnPassant {
                triggerCallout("EN PASSANT!", color: Color(hex: 0xF3DDB0))
                mascotMood = .party
                speechText = LanguageManager.shared.tr("En Passant! Classic master tactic!", "Prise en passant ! Coup de maître !", "¡Al paso! ¡Jugada maestra!")
            } else if let cap = move.capturedPiece {
                if cap.kind.value >= 5 {
                    triggerCallout(
                        (isTwoPlayer || byHuman)
                            ? LanguageManager.shared.tr("BIG CAPTURE!", "GROSSE PRISE !", "¡GRAN CAPTURA!")
                            : LanguageManager.shared.tr("WATCH OUT!", "ATTENTION !", "¡CUIDADO!"),
                        color: (isTwoPlayer || byHuman) ? Color(hex: 0xF3DDB0) : CheerUpColors.Tap.red
                    )
                }
                if isTwoPlayer {
                    mascotMood = .party
                    speechText = turn == .light
                        ? LanguageManager.shared.tr("Sharp capture! Cream's turn!", "Belle prise ! Aux Crèmes !", "¡Buena captura! ¡Turno de Crema!")
                        : LanguageManager.shared.tr("Sharp capture! Brown's turn!", "Belle prise ! Aux Bruns !", "¡Buena captura! ¡Turno de Marrón!")
                } else {
                    mascotMood = byHuman ? .party : .dizzy
                    speechText = byHuman
                        ? (cap.kind.value >= 5
                           ? LanguageManager.shared.tr("Huge capture! What a strike!", "Prise énorme ! Quel coup !", "¡Gran captura! ¡Vaya golpe!")
                           : LanguageManager.shared.tr("Clean capture! Material up!", "Jolie prise !", "¡Buena captura!"))
                        : LanguageManager.shared.tr("Ouch! Careful on the next move!", "Aïe ! Attention au prochain coup !", "¡Ay! ¡Ojo en la siguiente jugada!")
                }
            } else if isTwoPlayer {
                mascotMood = .happy
                speechText = turn == .light
                    ? LanguageManager.shared.tr("Cream to move! Spot the best line.", "Trait aux Crèmes ! À vous de jouer.", "¡Mueven Crema! Busca la mejor jugada.")
                    : LanguageManager.shared.tr("Brown to move! Counter with style.", "Trait aux Bruns ! À vous de jouer.", "¡Mueven Marrón! Responde con estilo.")
            } else if byHuman {
                mascotMood = .happy
                speechText = LanguageManager.shared.tr("Thinking of a reply...", "Réflexion en cours...", "Pensando respuesta...")
            } else {
                mascotMood = .happy
                speechText = LanguageManager.shared.tr("Your turn! Spot the best tactic.", "À vous ! Trouvez le meilleur coup.", "¡Tu turno! Busca la mejor táctica.")
            }
        }
    }

    func formattedClock(_ seconds: TimeInterval) -> String {
        let clamped = max(0, Int(ceil(seconds)))
        let m = clamped / 60
        let s = clamped % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Chess Main Portrait View

struct ChessView: View {
    let onExit: () -> Void

    @State private var viewModel = ChessViewModel()
    @State private var selectedGameMode: ChessGameMode = .vsAI
    @State private var selectedDifficulty: ChessDifficulty = .intermediate
    @State private var selectedPlayerColor: PieceColor = .light
    @State private var selectedTimeControl: ChessTimeControl = .untimed
    @Environment(\.scenePhase) private var scenePhase

    private let clockTimer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            // Unified Dark Slate Arcade Background matching all CheerUp! games
            LinearGradient(
                colors: CheerUpColors.backgroundGradient,
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Subtle warm amber ambient glow behind the wooden pixel chessboard
            RadialGradient(
                colors: [
                    Color(hex: 0xB87A44).opacity(0.18),
                    Color.clear
                ],
                center: .center,
                startRadius: 20,
                endRadius: 300
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 4) {
                topNavigationBar
                    .padding(.horizontal, Spacing.screenPadding)
                    .padding(.top, 2)

                mascotAndClockStage
                    .padding(.horizontal, Spacing.screenPadding)

                Spacer(minLength: 0)

                // Maximized SpriteKit 2D Brown-and-Cream Pixel Chessboard
                ZStack(alignment: .top) {
                    SpriteView(
                        scene: viewModel.scene,
                        preferredFramesPerSecond: MobileDisplayConfig.preferredGameFPS,
                        options: [.allowsTransparency, .ignoresSiblingOrder, .shouldCullNonVisibleNodes]
                    )
                    .aspectRatio(ChessScene.sceneWidth / ChessScene.sceneHeight, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if let callout = viewModel.calloutText {
                        HStack(spacing: 6) {
                            Image(systemName: "crown.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(viewModel.calloutColor)
                            Text(callout)
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .foregroundStyle(viewModel.calloutColor)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(CheerUpColors.darkBlue.opacity(0.95))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(viewModel.calloutColor.opacity(0.75), lineWidth: 1.5)
                        )
                        .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .padding(.top, 2)
                    }
                }
                .layoutPriority(1)

                Spacer(minLength: 0)

                bottomActionBar
                    .padding(.horizontal, Spacing.screenPadding)
                    .padding(.bottom, 6)
            }

            // Pre-Match Difficulty & Clock Selection Overlay
            if viewModel.showModeSetup {
                modeSetupOverlay
                    .transition(.opacity)
                    .zIndex(12)
            }

            // Pawn Promotion Modal
            if let promo = viewModel.pendingPromotion {
                promotionOverlay(promo)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                    .zIndex(15)
            }

            // Pause Modal Overlay
            if viewModel.isPaused {
                pauseOverlay
                    .transition(.opacity)
                    .zIndex(20)
            }

            // End-of-Game Modal
            if viewModel.status.isTerminal && !viewModel.isAnimating && !viewModel.showModeSetup {
                gameOverOverlay
                    .transition(.opacity)
                    .zIndex(25)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            viewModel.handleScenePhaseChange(newPhase)
        }
        .onReceive(clockTimer) { now in
            viewModel.tickClockIfNeeded(now: now)
        }
        .onDisappear {
            if !RewardedAdManager.shared.isPresentingAd {
                viewModel.cleanupOnExit()
            }
        }
    }

    // MARK: - Top Navigation Bar

    private var topNavigationBar: some View {
        HStack(alignment: .center, spacing: 8) {
            Button(action: {
                HapticsManager.shared.selection()
                viewModel.cleanupOnExit()
                onExit()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(CheerUpColors.lightGrey.opacity(0.9))
                    .frame(width: 34, height: 34)
                    .background(CheerUpColors.blueGrey.opacity(0.75))
                    .clipShape(Circle())
            }

            Spacer()

            // Active Match Mode Pill (e.g. "CHESS • Hard" or "CHESS • 2 Players")
            HStack(spacing: 6) {
                Image(systemName: viewModel.gameMode == .twoPlayer ? "person.2.fill" : "crown.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(hex: 0xF3DDB0))
                Text(
                    viewModel.gameMode == .twoPlayer
                        ? "CHESS • \(ChessGameMode.twoPlayer.localizedTitle)"
                        : "CHESS • \(difficultyTitle(viewModel.difficulty))"
                )
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(CheerUpColors.lightGrey)
                if viewModel.timeControl != .untimed {
                    Text("• \(viewModel.timeControl.shortTitle)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: 0xF3DDB0))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(CheerUpColors.darkBlue.opacity(0.9))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1))

            Spacer()

            Button(action: {
                HapticsManager.shared.selection()
                viewModel.pauseGame()
            }) {
                Image(systemName: "pause.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(CheerUpColors.lightGrey.opacity(0.9))
                    .frame(width: 34, height: 34)
                    .background(CheerUpColors.blueGrey.opacity(0.75))
                    .clipShape(Circle())
            }
        }
    }

    // MARK: - Top-Left MiniCheerUp! Mascot Stage + Optional Clocks

    private var mascotAndClockStage: some View {
        HStack(spacing: 10) {
            CheerUpMascotView(mood: viewModel.mascotMood, size: 48)

            HStack(spacing: 0) {
                Text(viewModel.speechText)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(CheerUpColors.deepNavy)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(minHeight: 42)
            .background(
                SpeechBubbleShape()
                    .fill(CheerUpColors.lightGrey)
                    .shadow(color: Color.black.opacity(0.28), radius: 5, x: 0, y: 2)
            )

            if viewModel.timeControl.initialSeconds != nil {
                let bottomColor: PieceColor = viewModel.gameMode == .twoPlayer ? .light : viewModel.humanColor
                let topColor: PieceColor = bottomColor.opponent
                VStack(spacing: 3) {
                    clockPill(
                        time: viewModel.formattedClock(topColor == .dark ? viewModel.blackTimeRemaining : viewModel.whiteTimeRemaining),
                        active: viewModel.turn == topColor && !viewModel.status.isTerminal,
                        isDarkPiece: topColor == .dark
                    )
                    clockPill(
                        time: viewModel.formattedClock(bottomColor == .dark ? viewModel.blackTimeRemaining : viewModel.whiteTimeRemaining),
                        active: viewModel.turn == bottomColor && !viewModel.status.isTerminal,
                        isDarkPiece: bottomColor == .dark
                    )
                }
            }
        }
    }

    private func clockPill(time: String, active: Bool, isDarkPiece: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(isDarkPiece ? Color(hex: 0x7A482F) : Color(hex: 0xF3DDB0))
                .overlay(Circle().stroke(Color(hex: 0x24130B), lineWidth: 1))
                .frame(width: 8, height: 8)
            Text(time)
                .font(.system(size: 12, weight: .black, design: .monospaced))
                .foregroundStyle(active ? CheerUpColors.deepNavy : CheerUpColors.lightGrey)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(active ? Color(hex: 0xF3DDB0) : CheerUpColors.darkBlue.opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(active ? Color(hex: 0xFBF0D9) : CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1)
        )
    }

    // MARK: - Bottom Status, Undo & New Match Bar

    private var bottomActionBar: some View {
        HStack(spacing: 8) {
            // Turn / Notation Pill
            HStack(spacing: 6) {
                if viewModel.isThinking {
                    ProgressView()
                        .tint(Color(hex: 0xF3DDB0))
                        .scaleEffect(0.75)
                } else {
                    Circle()
                        .fill(viewModel.turn == .light ? Color(hex: 0xF3DDB0) : Color(hex: 0x7A482F))
                        .overlay(Circle().stroke(Color(hex: 0x24130B), lineWidth: 1.5))
                        .frame(width: 11, height: 11)
                }
                Text(turnSummaryText)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(CheerUpColors.lightGrey)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(CheerUpColors.darkBlue.opacity(0.92))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1))

            Spacer(minLength: 4)

            // Undo Move Button (AI mode only — hidden in local 2-Player PvP)
            if viewModel.gameMode == .vsAI {
                Button(action: {
                    viewModel.undoMove()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .bold))
                        Text(LanguageManager.shared.tr("Undo", "Annuler", "Deshacer"))
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(viewModel.isUndoAvailable ? CheerUpColors.lightGrey : CheerUpColors.mutedSilver.opacity(0.5))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(viewModel.isUndoAvailable ? CheerUpColors.blueGrey.opacity(0.85) : CheerUpColors.darkBlue.opacity(0.92))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(
                            viewModel.isUndoAvailable ? CheerUpColors.lightGrey.opacity(0.45) : CheerUpColors.blueGrey.opacity(0.4),
                            lineWidth: 1.2
                        )
                    )
                }
                .disabled(!viewModel.isUndoAvailable)
                .opacity(viewModel.isUndoAvailable ? 1.0 : 0.55)
            }

            // New Match Button (opens mode, difficulty, side & clock selection)
            Button(action: {
                HapticsManager.shared.selection()
                selectedGameMode = viewModel.gameMode
                selectedDifficulty = viewModel.difficulty
                selectedPlayerColor = viewModel.humanColor
                selectedTimeControl = viewModel.timeControl
                viewModel.openModeSetup()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .bold))
                    Text(LanguageManager.shared.tr("New", "Nouveau", "Nueva"))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .lineLimit(1)
                }
                .foregroundStyle(CheerUpColors.deepNavy)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(CheerUpColors.lightGrey)
                .clipShape(Capsule())
            }
        }
    }

    private var turnSummaryText: String {
        if viewModel.isThinking {
            return LanguageManager.shared.tr("AI thinking...", "IA réfléchit...", "IA pensando...")
        }
        if viewModel.gameMode == .twoPlayer {
            let sideLabel = viewModel.turn == .light
                ? LanguageManager.shared.tr("Cream", "Crème", "Crema")
                : LanguageManager.shared.tr("Brown", "Brun", "Marrón")
            if !viewModel.lastMoveNotation.isEmpty {
                return "\(sideLabel) • \(viewModel.lastMoveNotation)"
            }
            return viewModel.turn == .light
                ? LanguageManager.shared.tr("Cream to move", "Trait aux Crèmes", "Mueven Crema")
                : LanguageManager.shared.tr("Brown to move", "Trait aux Bruns", "Mueven Marrón")
        }
        if !viewModel.lastMoveNotation.isEmpty {
            return "\(viewModel.fullMoveNumber). \(viewModel.lastMoveNotation)"
        }
        return viewModel.turn == .light
            ? LanguageManager.shared.tr("Cream to move", "Trait aux Crèmes", "Mueven Crema")
            : LanguageManager.shared.tr("Brown to move", "Trait aux Bruns", "Mueven Marrón")
    }

    // MARK: - Game Mode, Difficulty, Piece Color & Clock Selection Overlay

    private var modeSetupOverlay: some View {
        ZStack {
            Color.black.opacity(0.68)
                .ignoresSafeArea()

            VStack(spacing: Spacing.md) {
                VStack(spacing: 4) {
                    Text("CHESS")
                        .font(CheerUpFont.title)
                        .foregroundStyle(CheerUpColors.lightGrey)

                    Text(
                        selectedGameMode == .vsAI
                            ? LanguageManager.shared.tr("Choose Mode & AI Difficulty", "Choisissez le mode et le niveau", "Elige el modo y la dificultad")
                            : LanguageManager.shared.tr("Local Two-Player Match", "Match local à 2 joueurs", "Partida local de 2 jugadores")
                    )
                        .font(CheerUpFont.callout)
                        .foregroundStyle(CheerUpColors.mutedSilver)
                }

                // Game Mode Selector: Play vs AI vs 2 Players (Same Device)
                HStack(spacing: 8) {
                    ForEach(ChessGameMode.allCases) { mode in
                        let isSelected = selectedGameMode == mode
                        Button(action: {
                            HapticsManager.shared.selection()
                            AudioManager.shared.play(.tap)
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                selectedGameMode = mode
                            }
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: mode == .vsAI ? "cpu" : "person.2.fill")
                                    .font(.system(size: 13, weight: .bold))
                                Text(mode.localizedTitle)
                                    .font(.system(size: 13.5, weight: .black, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .foregroundStyle(isSelected ? CheerUpColors.deepNavy : CheerUpColors.lightGrey)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isSelected ? CheerUpColors.lightGrey : CheerUpColors.deepNavy.opacity(0.7))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(
                                        isSelected ? CheerUpColors.lightGrey : CheerUpColors.blueGrey.opacity(0.6),
                                        lineWidth: 1.5
                                    )
                            )
                        }
                    }
                }

                if selectedGameMode == .vsAI {
                    // Difficulty Cards: Easy / Medium / Hard (Grandmaster)
                    VStack(spacing: 7) {
                        ForEach(ChessDifficulty.allCases) { level in
                            let isSelected = selectedDifficulty == level
                            Button(action: {
                                HapticsManager.shared.selection()
                                AudioManager.shared.play(.tap)
                                selectedDifficulty = level
                            }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(difficultyTitle(level))
                                            .font(.system(size: 15.5, weight: .black, design: .rounded))
                                            .foregroundStyle(isSelected ? CheerUpColors.deepNavy : CheerUpColors.lightGrey)
                                        Text(difficultySubtitle(level))
                                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                            .foregroundStyle(isSelected ? CheerUpColors.deepNavy.opacity(0.78) : CheerUpColors.mutedSilver)
                                    }
                                    Spacer()
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 19, weight: .bold))
                                        .foregroundStyle(isSelected ? CheerUpColors.deepNavy : CheerUpColors.mutedSilver.opacity(0.5))
                                }
                                .padding(.horizontal, 13)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .fill(isSelected ? CheerUpColors.lightGrey : CheerUpColors.deepNavy.opacity(0.7))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .stroke(isSelected ? CheerUpColors.lightGrey : CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1.5)
                                )
                            }
                        }
                    }

                    // Piece Color Selector: Cream (.light) vs Brown (.dark)
                    VStack(spacing: 6) {
                        Text(LanguageManager.shared.tr("YOUR PIECES", "VOS PIÈCES", "TUS PIEZAS"))
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .tracking(1.4)
                            .foregroundStyle(CheerUpColors.mutedSilver)

                        HStack(spacing: 8) {
                            ForEach([PieceColor.light, PieceColor.dark], id: \.self) { pieceColor in
                                let isSelected = selectedPlayerColor == pieceColor
                                let isCream = pieceColor == .light
                                Button(action: {
                                    HapticsManager.shared.selection()
                                    selectedPlayerColor = pieceColor
                                }) {
                                    HStack(spacing: 6) {
                                        Image(uiImage: ChessSpriteAssets.pieceImage(kind: .king, color: pieceColor))
                                            .interpolation(.none)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 20, height: 30)

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(
                                                isCream
                                                    ? LanguageManager.shared.tr("Cream", "Crème", "Crema")
                                                    : LanguageManager.shared.tr("Brown", "Brun", "Marrón")
                                            )
                                            .font(.system(size: 14, weight: .black, design: .rounded))
                                            .foregroundStyle(isSelected ? CheerUpColors.deepNavy : CheerUpColors.lightGrey)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)

                                            Text(
                                                isCream
                                                    ? LanguageManager.shared.tr("Moves 1st", "Joue 1er", "Sale 1.º")
                                                    : LanguageManager.shared.tr("Moves 2nd", "Joue 2e", "Sale 2.º")
                                            )
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .foregroundStyle(isSelected ? CheerUpColors.deepNavy.opacity(0.78) : CheerUpColors.mutedSilver)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                        }

                                        Spacer(minLength: 2)

                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundStyle(isSelected ? CheerUpColors.deepNavy : CheerUpColors.mutedSilver.opacity(0.5))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .frame(maxWidth: .infinity)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(isSelected ? CheerUpColors.lightGrey : CheerUpColors.deepNavy.opacity(0.7))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(
                                                isSelected ? CheerUpColors.lightGrey : CheerUpColors.blueGrey.opacity(0.6),
                                                lineWidth: 1.5
                                            )
                                    )
                                }
                            }
                        }
                    }
                } else {
                    // Local 2-Player Info Card
                    HStack(spacing: 14) {
                        VStack(spacing: 4) {
                            Image(uiImage: ChessSpriteAssets.pieceImage(kind: .king, color: .light))
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 28, height: 42)
                            Text(LanguageManager.shared.tr("Player 1 • Cream", "Joueur 1 • Crème", "Jugador 1 • Crema"))
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(CheerUpColors.lightGrey)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)

                        Text("VS")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .foregroundStyle(CheerUpColors.mutedSilver)

                        VStack(spacing: 4) {
                            Image(uiImage: ChessSpriteAssets.pieceImage(kind: .king, color: .dark))
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 28, height: 42)
                            Text(LanguageManager.shared.tr("Player 2 • Brown", "Joueur 2 • Brun", "Jugador 2 • Marrón"))
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(CheerUpColors.lightGrey)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(CheerUpColors.deepNavy.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1.2)
                    )
                }

                // Optional Quick Clock Selector
                VStack(spacing: 6) {
                    Text(LanguageManager.shared.tr("TIME CONTROL", "CADENCE", "RELOJ"))
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(1.4)
                        .foregroundStyle(CheerUpColors.mutedSilver)

                    HStack(spacing: 8) {
                        ForEach(ChessTimeControl.allCases) { control in
                            let isSelected = selectedTimeControl == control
                            Button(action: {
                                HapticsManager.shared.selection()
                                selectedTimeControl = control
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: control == .untimed ? "infinity" : "timer")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(control.shortTitle)
                                        .font(.system(size: 12, weight: .black, design: .rounded))
                                }
                                .foregroundStyle(isSelected ? CheerUpColors.deepNavy : CheerUpColors.lightGrey)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(isSelected ? CheerUpColors.lightGrey : CheerUpColors.deepNavy.opacity(0.7))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1)
                                )
                            }
                        }
                    }
                }

                CheerUpPrimaryButton(
                    LanguageManager.shared.tr("Start Match", "Lancer la partie", "Empezar partida"),
                    icon: "play.fill",
                    action: {
                        viewModel.beginMatch(
                            mode: selectedGameMode,
                            difficulty: selectedDifficulty,
                            playerColor: selectedPlayerColor,
                            timeControl: selectedTimeControl
                        )
                    }
                )
            }
            .padding(Spacing.lg)
            .frame(maxWidth: 344)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(CheerUpColors.darkBlue)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(CheerUpColors.blueGrey.opacity(0.6), lineWidth: 1.5)
                    )
            )
            .popIn()
        }
    }

    private func difficultyTitle(_ level: ChessDifficulty) -> String {
        switch level {
        case .beginner:
            return LanguageManager.shared.tr("Easy", "Facile", "Fácil")
        case .intermediate:
            return LanguageManager.shared.tr("Medium", "Moyen", "Medio")
        case .advanced:
            return LanguageManager.shared.tr("Hard", "Difficile", "Difícil")
        }
    }

    private func difficultySubtitle(_ level: ChessDifficulty) -> String {
        switch level {
        case .beginner:
            return LanguageManager.shared.tr("Relaxed pace for casual play", "Rythme détendu pour s'amuser", "Ritmo relajado para disfrutar")
        case .intermediate:
            return LanguageManager.shared.tr("Smart tactics, fewer blunders, solid play", "Tactique futée, jeu solide et stratégique", "Táctica inteligente y desarrollo sólido")
        case .advanced:
            return LanguageManager.shared.tr("Grandmaster proficiency", "Niveau Grand Maître", "Nivel Gran Maestro")
        }
    }

    // MARK: - Pause Overlay

    private var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: Spacing.xl) {
                Text(LanguageManager.shared.tr("PAUSED", "PAUSE", "PAUSA"))
                    .font(CheerUpFont.title)
                    .foregroundStyle(CheerUpColors.lightGrey)

                VStack(spacing: Spacing.md) {
                    CheerUpPrimaryButton(
                        LanguageManager.shared.tr("Resume", "Reprendre", "Continuar"),
                        icon: "play.fill",
                        action: {
                            HapticsManager.shared.selection()
                            viewModel.resumeGame()
                        }
                    )

                    CheerUpSecondaryButton(
                        LanguageManager.shared.tr("Arcade", "Arcade", "Arcade"),
                        icon: "square.grid.2x2.fill",
                        action: {
                            HapticsManager.shared.selection()
                            viewModel.cleanupOnExit()
                            onExit()
                        }
                    )
                }
            }
            .padding(Spacing.xxl)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(CheerUpColors.darkBlue)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(CheerUpColors.blueGrey.opacity(0.5), lineWidth: 1)
                    )
            )
            .popIn()
        }
    }

    // MARK: - Pawn Promotion Overlay

    private func promotionOverlay(_ promo: PendingPromotion) -> some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Text(LanguageManager.shared.tr("CHOOSE PROMOTION", "PROMOTION DU PION", "ELIGE PROMOCIÓN"))
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(Color(hex: 0xF3DDB0))

                HStack(spacing: 12) {
                    ForEach(promo.options, id: \.self) { move in
                        if let kind = move.promotion {
                            Button(action: {
                                viewModel.selectPromotion(move)
                            }) {
                                VStack(spacing: 6) {
                                    Image(uiImage: ChessSpriteAssets.pieceImage(kind: kind, color: promo.color))
                                        .interpolation(.none)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 44, height: 54)
                                    Text(promotionName(kind))
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(Color(hex: 0xF3DDB0))
                                }
                                .padding(10)
                                .background(Color(hex: 0x45291B))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color(hex: 0xF3DDB0), lineWidth: 1.5)
                                )
                            }
                        }
                    }
                }
            }
            .padding(20)
            .background(CheerUpColors.darkBlue)
            .clipShape(RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .stroke(Color(hex: 0xF3DDB0).opacity(0.75), lineWidth: 1.5)
            )
            .shadow(color: .black.opacity(0.5), radius: 18)
            .popIn()
        }
    }

    private func promotionName(_ kind: PieceKind) -> String {
        switch kind {
        case .queen:  return LanguageManager.shared.tr("Queen", "Dame", "Dama")
        case .rook:   return LanguageManager.shared.tr("Rook", "Tour", "Torre")
        case .bishop: return LanguageManager.shared.tr("Bishop", "Fou", "Alfil")
        case .knight: return LanguageManager.shared.tr("Knight", "Cavalier", "Caballo")
        default:      return ""
        }
    }

    // MARK: - Checkmate / Stalemate / Draw / Timeout Result Modal

    private var gameOverOverlay: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: Spacing.lg) {
                Text("CHESS")
                    .font(CheerUpFont.title2)
                    .foregroundStyle(CheerUpColors.lightGrey)

                VStack(spacing: Spacing.xs) {
                    Text(outcomeHeadline)
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundStyle(outcomeColor)
                        .multilineTextAlignment(.center)

                    Text(outcomeDetail)
                        .font(CheerUpFont.callout)
                        .foregroundStyle(CheerUpColors.mutedSilver)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    if viewModel.gameMode == .vsAI {
                        VStack(spacing: 2) {
                            Text(LanguageManager.shared.tr("BEST", "RECORD", "RÉCORD"))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(CheerUpColors.mutedSilver)
                            Text("\(viewModel.gamesWon)")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundStyle(viewModel.status.winner == viewModel.humanColor ? Color(hex: 0xF3DDB0) : CheerUpColors.lightGrey)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(CheerUpColors.deepNavy.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else {
                        VStack(spacing: 2) {
                            Text(LanguageManager.shared.tr("MODE", "MODE", "MODO"))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(CheerUpColors.mutedSilver)
                            Text("2P")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0xF3DDB0))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(CheerUpColors.deepNavy.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    VStack(spacing: 2) {
                        Text(LanguageManager.shared.tr("MOVES", "COUPS", "JUGADAS"))
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(CheerUpColors.mutedSilver)
                        Text("\(viewModel.fullMoveNumber)")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundStyle(CheerUpColors.lightGrey)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(CheerUpColors.deepNavy.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                VStack(spacing: Spacing.md) {
                    CheerUpPrimaryButton(
                        LanguageManager.shared.tr("Play Again", "Rejouer", "Jugar otra vez"),
                        icon: "arrow.clockwise",
                        action: {
                            HapticsManager.shared.selection()
                            selectedGameMode = viewModel.gameMode
                            selectedDifficulty = viewModel.difficulty
                            selectedPlayerColor = viewModel.humanColor
                            selectedTimeControl = viewModel.timeControl
                            viewModel.openModeSetup()
                        }
                    )

                    CheerUpSecondaryButton(
                        LanguageManager.shared.tr("Arcade", "Arcade", "Arcade"),
                        icon: "square.grid.2x2.fill",
                        action: {
                            HapticsManager.shared.selection()
                            viewModel.cleanupOnExit()
                            onExit()
                        }
                    )
                }
            }
            .padding(Spacing.xxl)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                    .fill(CheerUpColors.darkBlue)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                            .stroke(CheerUpColors.blueGrey.opacity(0.5), lineWidth: 1)
                    )
            )
            .popIn()
        }
    }

    private var outcomeHeadline: String {
        switch viewModel.status {
        case .checkmate(let w):
            if viewModel.gameMode == .twoPlayer {
                return w == .light
                    ? LanguageManager.shared.tr("CREAM WINS!", "VICTOIRE CRÈME !", "¡GANA CREMA!")
                    : LanguageManager.shared.tr("BROWN WINS!", "VICTOIRE BRUN !", "¡GANA MARRÓN!")
            }
            return w == viewModel.humanColor
                ? LanguageManager.shared.tr("VICTORY!", "VICTOIRE !", "¡VICTORIA!")
                : LanguageManager.shared.tr("CHECKMATE", "ÉCHEC ET MAT", "JAQUE MATE")
        case .timeout(let w):
            if viewModel.gameMode == .twoPlayer {
                return w == .light
                    ? LanguageManager.shared.tr("CREAM WINS!", "VICTOIRE CRÈME !", "¡GANA CREMA!")
                    : LanguageManager.shared.tr("BROWN WINS!", "VICTOIRE BRUN !", "¡GANA MARRÓN!")
            }
            return w == viewModel.humanColor
                ? LanguageManager.shared.tr("TIME WIN!", "VICTOIRE AU TEMPS !", "¡VICTORIA POR TIEMPO!")
                : LanguageManager.shared.tr("TIME OUT", "TEMPS ÉCOULÉ", "TIEMPO AGOTADO")
        case .stalemate:
            return LanguageManager.shared.tr("STALEMATE", "PAT", "AHOGADO")
        case .drawFiftyMove, .drawThreefoldRepetition, .drawInsufficientMaterial:
            return LanguageManager.shared.tr("DRAW", "MATCH NUL", "TABLAS")
        default:
            return ""
        }
    }

    private var outcomeDetail: String {
        switch viewModel.status {
        case .checkmate(let w):
            if viewModel.gameMode == .twoPlayer {
                return w == .light
                    ? LanguageManager.shared.tr("Cream delivered checkmate!", "Les Crèmes ont fait échec et mat !", "¡Crema dio jaque mate!")
                    : LanguageManager.shared.tr("Brown delivered checkmate!", "Les Bruns ont fait échec et mat !", "¡Marrón dio jaque mate!")
            }
            return w == viewModel.humanColor
                ? LanguageManager.shared.tr("You checkmated the AI!", "Vous avez maté l'IA !", "¡Diste jaque mate a la IA!")
                : LanguageManager.shared.tr("The AI checkmated your King.", "L'IA a maté votre Roi.", "La IA dio jaque mate a tu Rey.")
        case .timeout(let w):
            if viewModel.gameMode == .twoPlayer {
                return w == .light
                    ? LanguageManager.shared.tr("Brown's clock reached 0:00.", "L'horloge des Bruns a atteint 0:00.", "El reloj de Marrón llegó a 0:00.")
                    : LanguageManager.shared.tr("Cream's clock reached 0:00.", "L'horloge des Crèmes a atteint 0:00.", "El reloj de Crema llegó a 0:00.")
            }
            return w == viewModel.humanColor
                ? LanguageManager.shared.tr("Opponent ran out of time.", "Le temps de l'adversaire est écoulé.", "El rival se quedó sin tiempo.")
                : LanguageManager.shared.tr("Your clock reached 0:00.", "Votre horloge a atteint 0:00.", "Tu reloj llegó a 0:00.")
        case .stalemate:
            return LanguageManager.shared.tr("No legal moves remaining.", "Aucun coup légal restant.", "Sin jugadas legales posibles.")
        case .drawFiftyMove:
            return LanguageManager.shared.tr("50 moves without capture or pawn push.", "50 coups sans prise ni avancée de pion.", "50 jugadas sin captura ni avance de peón.")
        case .drawThreefoldRepetition:
            return LanguageManager.shared.tr("Same position repeated three times.", "Position répétée trois fois.", "Misma posición repetida tres veces.")
        case .drawInsufficientMaterial:
            return LanguageManager.shared.tr("Neither side has enough material to mate.", "Matériel insuffisant pour mater.", "Material insuficiente para dar mate.")
        default:
            return ""
        }
    }

    private var outcomeColor: Color {
        if let w = viewModel.status.winner {
            if viewModel.gameMode == .twoPlayer {
                return Color(hex: 0xF3DDB0)
            }
            return w == viewModel.humanColor ? Color(hex: 0xF3DDB0) : CheerUpColors.Tap.red
        }
        return CheerUpColors.lightGrey
    }
}
