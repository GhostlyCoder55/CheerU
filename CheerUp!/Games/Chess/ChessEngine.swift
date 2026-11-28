import Foundation

// MARK: - Immutable Value-Type Board State & FIDE Rules Engine

struct ChessBoardState: Sendable {
    private(set) var squares: [ChessPiece?]
    private(set) var turn: PieceColor
    private(set) var castlingRights: CastlingRights
    private(set) var enPassantTarget: ChessSquare?
    private(set) var halfMoveClock: Int
    private(set) var fullMoveNumber: Int
    private(set) var capturedByLight: [PieceKind]
    private(set) var capturedByDark: [PieceKind]
    private(set) var lastMove: ChessMove?
    private(set) var status: ChessGameStatus
    private(set) var positionCounts: [String: Int]

    init() {
        self.squares = Array(repeating: nil, count: 64)
        self.turn = .light
        self.castlingRights = .all
        self.enPassantTarget = nil
        self.halfMoveClock = 0
        self.fullMoveNumber = 1
        self.capturedByLight = []
        self.capturedByDark = []
        self.lastMove = nil
        self.status = .playing
        self.positionCounts = [:]
        setupStandardBoard()
        let key = repetitionKey()
        self.positionCounts[key] = 1
        refreshStatus()
    }

    /// Initializes a board state from a standard FEN string (handy for tests & scenarios).
    init?(fen: String) {
        let parts = fen.split(separator: " ").map(String.init)
        guard parts.count >= 4 else { return nil }

        var board: [ChessPiece?] = Array(repeating: nil, count: 64)
        let ranks = parts[0].split(separator: "/")
        guard ranks.count == 8 else { return nil }

        for (fenRowIdx, rankStr) in ranks.enumerated() {
            let rank = 7 - fenRowIdx
            var file = 0
            for ch in rankStr {
                if let emptyCount = Int(String(ch)) {
                    file += emptyCount
                } else {
                    guard file < 8 else { return nil }
                    let color: PieceColor = ch.isUppercase ? .light : .dark
                    let kind: PieceKind?
                    switch ch.lowercased() {
                    case "p": kind = .pawn
                    case "n": kind = .knight
                    case "b": kind = .bishop
                    case "r": kind = .rook
                    case "q": kind = .queen
                    case "k": kind = .king
                    default:  kind = nil
                    }
                    guard let pieceKind = kind else { return nil }
                    let hasMoved = !(pieceKind == .pawn && ((color == .light && rank == 1) || (color == .dark && rank == 6)))
                    board[rank * 8 + file] = ChessPiece(kind: pieceKind, color: color, hasMoved: hasMoved)
                    file += 1
                }
            }
            guard file == 8 else { return nil }
        }

        let sideToMove: PieceColor = parts[1] == "b" ? .dark : .light
        let castleStr = parts[2]
        var rights = CastlingRights.none
        if castleStr.contains("K") { rights.whiteKingside = true }
        if castleStr.contains("Q") { rights.whiteQueenside = true }
        if castleStr.contains("k") { rights.blackKingside = true }
        if castleStr.contains("q") { rights.blackQueenside = true }

        // Synchronize unmoved flags on home-rank kings & rooks matching FEN rights
        func clearHasMovedIfAt(_ sq: ChessSquare, kind: PieceKind, color: PieceColor) {
            let idx = sq.rank * 8 + sq.file
            if var p = board[idx], p.kind == kind, p.color == color {
                p.hasMoved = false
                board[idx] = p
            }
        }
        if rights.whiteKingside || rights.whiteQueenside {
            clearHasMovedIfAt(ChessSquare(file: 4, rank: 0), kind: .king, color: .light)
        }
        if rights.whiteKingside { clearHasMovedIfAt(ChessSquare(file: 7, rank: 0), kind: .rook, color: .light) }
        if rights.whiteQueenside { clearHasMovedIfAt(ChessSquare(file: 0, rank: 0), kind: .rook, color: .light) }
        if rights.blackKingside || rights.blackQueenside {
            clearHasMovedIfAt(ChessSquare(file: 4, rank: 7), kind: .king, color: .dark)
        }
        if rights.blackKingside { clearHasMovedIfAt(ChessSquare(file: 7, rank: 7), kind: .rook, color: .dark) }
        if rights.blackQueenside { clearHasMovedIfAt(ChessSquare(file: 0, rank: 7), kind: .rook, color: .dark) }

        let epSquare: ChessSquare? = parts[3] == "-" ? nil : ChessSquare(algebraic: parts[3])
        let half = parts.count > 4 ? (Int(parts[4]) ?? 0) : 0
        let full = parts.count > 5 ? max(1, Int(parts[5]) ?? 1) : 1

        self.squares = board
        self.turn = sideToMove
        self.castlingRights = rights
        self.enPassantTarget = epSquare
        self.halfMoveClock = half
        self.fullMoveNumber = full
        self.capturedByLight = []
        self.capturedByDark = []
        self.lastMove = nil
        self.status = .playing
        self.positionCounts = [:]
        let key = repetitionKey()
        self.positionCounts[key] = 1
        refreshStatus()
    }

    private mutating func setupStandardBoard() {
        squares = Array(repeating: nil, count: 64)
        let backRank: [PieceKind] = [.rook, .knight, .bishop, .queen, .king, .bishop, .knight, .rook]

        for file in 0..<8 {
            setPiece(ChessPiece(kind: backRank[file], color: .light), at: ChessSquare(file: file, rank: 0))
            setPiece(ChessPiece(kind: .pawn, color: .light), at: ChessSquare(file: file, rank: 1))
            setPiece(ChessPiece(kind: .pawn, color: .dark), at: ChessSquare(file: file, rank: 6))
            setPiece(ChessPiece(kind: backRank[file], color: .dark), at: ChessSquare(file: file, rank: 7))
        }
    }

    // MARK: - Square Access

    func piece(at square: ChessSquare) -> ChessPiece? {
        guard square.isValid else { return nil }
        return squares[square.rank * 8 + square.file]
    }

    private mutating func setPiece(_ piece: ChessPiece?, at square: ChessSquare) {
        guard square.isValid else { return }
        squares[square.rank * 8 + square.file] = piece
    }

    func kingSquare(for color: PieceColor) -> ChessSquare? {
        for idx in 0..<64 {
            if let p = squares[idx], p.kind == .king && p.color == color {
                return ChessSquare(file: idx % 8, rank: idx / 8)
            }
        }
        return nil
    }

    // MARK: - Attack & Check Detection

    func isKingInCheck(for color: PieceColor) -> Bool {
        guard let kingSq = kingSquare(for: color) else { return false }
        return isSquareAttacked(kingSq, by: color.opponent)
    }

    func isSquareAttacked(_ square: ChessSquare, by attacker: PieceColor) -> Bool {
        // 1. Pawn attacks
        let pawnRank = square.rank + (attacker == .light ? -1 : 1)
        if (0..<8).contains(pawnRank) {
            for df in [-1, 1] {
                let pf = square.file + df
                if (0..<8).contains(pf), let p = piece(at: ChessSquare(file: pf, rank: pawnRank)),
                   p.color == attacker, p.kind == .pawn {
                    return true
                }
            }
        }

        // 2. Knight attacks
        let knightDeltas = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]
        for (df, dr) in knightDeltas {
            if let sq = square.offset(files: df, ranks: dr),
               let p = piece(at: sq), p.color == attacker, p.kind == .knight {
                return true
            }
        }

        // 3. King attacks
        for df in -1...1 {
            for dr in -1...1 where !(df == 0 && dr == 0) {
                if let sq = square.offset(files: df, ranks: dr),
                   let p = piece(at: sq), p.color == attacker, p.kind == .king {
                    return true
                }
            }
        }

        // 4. Orthogonal rays (Rook / Queen)
        let orthoDirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
        for (df, dr) in orthoDirs {
            var cur = square.offset(files: df, ranks: dr)
            while let sq = cur {
                if let p = piece(at: sq) {
                    if p.color == attacker && (p.kind == .rook || p.kind == .queen) {
                        return true
                    }
                    break
                }
                cur = sq.offset(files: df, ranks: dr)
            }
        }

        // 5. Diagonal rays (Bishop / Queen)
        let diagDirs = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
        for (df, dr) in diagDirs {
            var cur = square.offset(files: df, ranks: dr)
            while let sq = cur {
                if let p = piece(at: sq) {
                    if p.color == attacker && (p.kind == .bishop || p.kind == .queen) {
                        return true
                    }
                    break
                }
                cur = sq.offset(files: df, ranks: dr)
            }
        }

        return false
    }

    // MARK: - Legal Move Generation

    func legalMoves(for color: PieceColor? = nil) -> [ChessMove] {
        let mover = color ?? turn
        guard !status.isTerminal else { return [] }
        var pseudo: [ChessMove] = []
        pseudo.reserveCapacity(40)

        for idx in 0..<64 {
            guard let piece = squares[idx], piece.color == mover else { continue }
            let sq = ChessSquare(file: idx % 8, rank: idx / 8)
            appendPseudoLegalMoves(from: sq, piece: piece, into: &pseudo)
        }

        return pseudo.filter { move in
            var copy = self
            copy.applyUnchecked(move)
            return !copy.isKingInCheck(for: mover)
        }
    }

    func legalMoves(from square: ChessSquare) -> [ChessMove] {
        guard !status.isTerminal,
              let piece = piece(at: square),
              piece.color == turn else {
            return []
        }
        var pseudo: [ChessMove] = []
        appendPseudoLegalMoves(from: square, piece: piece, into: &pseudo)
        return pseudo.filter { move in
            var copy = self
            copy.applyUnchecked(move)
            return !copy.isKingInCheck(for: turn)
        }
    }

    private func appendPseudoLegalMoves(from sq: ChessSquare, piece: ChessPiece, into out: inout [ChessMove]) {
        switch piece.kind {
        case .pawn:
            let dir = piece.color == .light ? 1 : -1
            let startRank = piece.color == .light ? 1 : 6
            let promoRank = piece.color == .light ? 7 : 0

            // Single push
            if let oneAhead = sq.offset(files: 0, ranks: dir), self.piece(at: oneAhead) == nil {
                if oneAhead.rank == promoRank {
                    for kind in PieceKind.promotableKinds {
                        out.append(ChessMove(
                            from: sq, to: oneAhead, movedPiece: piece,
                            capturedPiece: nil, capturedSquare: nil, promotion: kind,
                            isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                        ))
                    }
                } else {
                    out.append(ChessMove(
                        from: sq, to: oneAhead, movedPiece: piece,
                        capturedPiece: nil, capturedSquare: nil, promotion: nil,
                        isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                    ))

                    // Double push from home rank
                    if sq.rank == startRank,
                       let twoAhead = sq.offset(files: 0, ranks: dir * 2),
                       self.piece(at: twoAhead) == nil {
                        out.append(ChessMove(
                            from: sq, to: twoAhead, movedPiece: piece,
                            capturedPiece: nil, capturedSquare: nil, promotion: nil,
                            isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                        ))
                    }
                }
            }

            // Diagonal captures & en passant
            for df in [-1, 1] {
                guard let targetSq = sq.offset(files: df, ranks: dir) else { continue }
                if let victim = self.piece(at: targetSq), victim.color != piece.color {
                    if targetSq.rank == promoRank {
                        for kind in PieceKind.promotableKinds {
                            out.append(ChessMove(
                                from: sq, to: targetSq, movedPiece: piece,
                                capturedPiece: victim, capturedSquare: targetSq, promotion: kind,
                                isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                            ))
                        }
                    } else {
                        out.append(ChessMove(
                            from: sq, to: targetSq, movedPiece: piece,
                            capturedPiece: victim, capturedSquare: targetSq, promotion: nil,
                            isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                        ))
                    }
                } else if let ep = enPassantTarget, ep == targetSq {
                    let capturedSq = ChessSquare(file: targetSq.file, rank: sq.rank)
                    if let epVictim = self.piece(at: capturedSq),
                       epVictim.color != piece.color,
                       epVictim.kind == .pawn {
                        out.append(ChessMove(
                            from: sq, to: targetSq, movedPiece: piece,
                            capturedPiece: epVictim, capturedSquare: capturedSq, promotion: nil,
                            isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: true
                        ))
                    }
                }
            }

        case .knight:
            let deltas = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]
            for (df, dr) in deltas {
                guard let dst = sq.offset(files: df, ranks: dr) else { continue }
                if let occupant = self.piece(at: dst) {
                    if occupant.color != piece.color {
                        out.append(ChessMove(
                            from: sq, to: dst, movedPiece: piece,
                            capturedPiece: occupant, capturedSquare: dst, promotion: nil,
                            isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                        ))
                    }
                } else {
                    out.append(ChessMove(
                        from: sq, to: dst, movedPiece: piece,
                        capturedPiece: nil, capturedSquare: nil, promotion: nil,
                        isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                    ))
                }
            }

        case .bishop:
            appendSlidingMoves(from: sq, piece: piece, directions: [(1, 1), (1, -1), (-1, 1), (-1, -1)], into: &out)

        case .rook:
            appendSlidingMoves(from: sq, piece: piece, directions: [(1, 0), (-1, 0), (0, 1), (0, -1)], into: &out)

        case .queen:
            appendSlidingMoves(
                from: sq,
                piece: piece,
                directions: [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)],
                into: &out
            )

        case .king:
            for df in -1...1 {
                for dr in -1...1 where !(df == 0 && dr == 0) {
                    guard let dst = sq.offset(files: df, ranks: dr) else { continue }
                    if let occupant = self.piece(at: dst) {
                        if occupant.color != piece.color {
                            out.append(ChessMove(
                                from: sq, to: dst, movedPiece: piece,
                                capturedPiece: occupant, capturedSquare: dst, promotion: nil,
                                isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                            ))
                        }
                    } else {
                        out.append(ChessMove(
                            from: sq, to: dst, movedPiece: piece,
                            capturedPiece: nil, capturedSquare: nil, promotion: nil,
                            isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                        ))
                    }
                }
            }
            appendCastlingMoves(from: sq, king: piece, into: &out)
        }
    }

    private func appendSlidingMoves(
        from sq: ChessSquare,
        piece: ChessPiece,
        directions: [(Int, Int)],
        into out: inout [ChessMove]
    ) {
        for (df, dr) in directions {
            var cur = sq.offset(files: df, ranks: dr)
            while let dst = cur {
                if let occupant = self.piece(at: dst) {
                    if occupant.color != piece.color {
                        out.append(ChessMove(
                            from: sq, to: dst, movedPiece: piece,
                            capturedPiece: occupant, capturedSquare: dst, promotion: nil,
                            isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                        ))
                    }
                    break
                } else {
                    out.append(ChessMove(
                        from: sq, to: dst, movedPiece: piece,
                        capturedPiece: nil, capturedSquare: nil, promotion: nil,
                        isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: false
                    ))
                }
                cur = dst.offset(files: df, ranks: dr)
            }
        }
    }

    private func appendCastlingMoves(from sq: ChessSquare, king: ChessPiece, into out: inout [ChessMove]) {
        let homeRank = king.color == .light ? 0 : 7
        guard sq.file == 4, sq.rank == homeRank, !king.hasMoved else { return }
        let enemy = king.color.opponent
        guard !isSquareAttacked(sq, by: enemy) else { return }

        let canKingside = king.color == .light ? castlingRights.whiteKingside : castlingRights.blackKingside
        if canKingside {
            let fSq = ChessSquare(file: 5, rank: homeRank)
            let gSq = ChessSquare(file: 6, rank: homeRank)
            let rookSq = ChessSquare(file: 7, rank: homeRank)
            if self.piece(at: fSq) == nil,
               self.piece(at: gSq) == nil,
               let rook = self.piece(at: rookSq),
               rook.kind == .rook && rook.color == king.color && !rook.hasMoved,
               !isSquareAttacked(fSq, by: enemy),
               !isSquareAttacked(gSq, by: enemy) {
                out.append(ChessMove(
                    from: sq, to: gSq, movedPiece: king,
                    capturedPiece: nil, capturedSquare: nil, promotion: nil,
                    isCastlingKingside: true, isCastlingQueenside: false, isEnPassant: false
                ))
            }
        }

        let canQueenside = king.color == .light ? castlingRights.whiteQueenside : castlingRights.blackQueenside
        if canQueenside {
            let dSq = ChessSquare(file: 3, rank: homeRank)
            let cSq = ChessSquare(file: 2, rank: homeRank)
            let bSq = ChessSquare(file: 1, rank: homeRank)
            let rookSq = ChessSquare(file: 0, rank: homeRank)
            if self.piece(at: dSq) == nil,
               self.piece(at: cSq) == nil,
               self.piece(at: bSq) == nil,
               let rook = self.piece(at: rookSq),
               rook.kind == .rook && rook.color == king.color && !rook.hasMoved,
               !isSquareAttacked(dSq, by: enemy),
               !isSquareAttacked(cSq, by: enemy) {
                out.append(ChessMove(
                    from: sq, to: cSq, movedPiece: king,
                    capturedPiece: nil, capturedSquare: nil, promotion: nil,
                    isCastlingKingside: false, isCastlingQueenside: true, isEnPassant: false
                ))
            }
        }
    }

    // MARK: - Move Execution

    @discardableResult
    mutating func makeMove(_ move: ChessMove) -> Bool {
        let validMoves = legalMoves(from: move.from)
        guard let legal = validMoves.first(where: { $0 == move }) else {
            return false
        }
        applyMoveAndUpdateState(legal)
        return true
    }

    /// Fast unchecked move used during legal filtering & AI search (leaves `status` unrefreshed when searching).
    fileprivate mutating func applyUnchecked(_ move: ChessMove) {
        setPiece(nil, at: move.from)

        if move.isEnPassant, let capSq = move.capturedSquare {
            setPiece(nil, at: capSq)
        }

        var updatedPiece = move.movedPiece
        updatedPiece.hasMoved = true
        if let promo = move.promotion {
            updatedPiece.kind = promo
        }
        setPiece(updatedPiece, at: move.to)

        // Move rook cleanly when castling
        if move.isCastlingKingside {
            let rank = move.from.rank
            if var rook = piece(at: ChessSquare(file: 7, rank: rank)) {
                rook.hasMoved = true
                setPiece(nil, at: ChessSquare(file: 7, rank: rank))
                setPiece(rook, at: ChessSquare(file: 5, rank: rank))
            }
        } else if move.isCastlingQueenside {
            let rank = move.from.rank
            if var rook = piece(at: ChessSquare(file: 0, rank: rank)) {
                rook.hasMoved = true
                setPiece(nil, at: ChessSquare(file: 0, rank: rank))
                setPiece(rook, at: ChessSquare(file: 3, rank: rank))
            }
        }

        // Update castling rights on king/rook departure or corner rook capture
        revokeCastlingRights(for: move)

        // Update en passant square on 2-rank pawn push
        if move.movedPiece.kind == .pawn && abs(move.to.rank - move.from.rank) == 2 {
            let skippedRank = (move.from.rank + move.to.rank) / 2
            enPassantTarget = ChessSquare(file: move.from.file, rank: skippedRank)
        } else {
            enPassantTarget = nil
        }

        turn = turn.opponent
    }

    private mutating func applyMoveAndUpdateState(_ move: ChessMove) {
        applyUnchecked(move)

        if let cap = move.capturedPiece {
            if move.movedPiece.color == .light {
                capturedByLight.append(cap.kind)
            } else {
                capturedByDark.append(cap.kind)
            }
        }

        if move.movedPiece.kind == .pawn || move.isCapture {
            halfMoveClock = 0
        } else {
            halfMoveClock += 1
        }

        if move.movedPiece.color == .dark {
            fullMoveNumber += 1
        }

        lastMove = move
        let key = repetitionKey()
        positionCounts[key, default: 0] += 1
        refreshStatus()
    }

    private mutating func revokeCastlingRights(for move: ChessMove) {
        if move.movedPiece.kind == .king {
            if move.movedPiece.color == .light {
                castlingRights.whiteKingside = false
                castlingRights.whiteQueenside = false
            } else {
                castlingRights.blackKingside = false
                castlingRights.blackQueenside = false
            }
        }
        func checkCorner(_ sq: ChessSquare) {
            if sq == ChessSquare(file: 0, rank: 0) { castlingRights.whiteQueenside = false }
            if sq == ChessSquare(file: 7, rank: 0) { castlingRights.whiteKingside = false }
            if sq == ChessSquare(file: 0, rank: 7) { castlingRights.blackQueenside = false }
            if sq == ChessSquare(file: 7, rank: 7) { castlingRights.blackKingside = false }
        }
        checkCorner(move.from)
        checkCorner(move.to)
    }

    // MARK: - Status & Draw Conditions

    mutating func forceTimeout(winner: PieceColor) {
        status = .timeout(winner: winner)
    }

    private mutating func refreshStatus() {
        // Compute legal moves before marking terminal so `legalMoves()` executes cleanly
        status = .playing
        let nextMoves = legalMoves(for: turn)
        let inCheck = isKingInCheck(for: turn)

        if nextMoves.isEmpty {
            status = inCheck ? .checkmate(winner: turn.opponent) : .stalemate
            return
        }

        if isInsufficientMaterial() {
            status = .drawInsufficientMaterial
            return
        }

        let key = repetitionKey()
        if (positionCounts[key] ?? 0) >= 3 {
            status = .drawThreefoldRepetition
            return
        }

        if halfMoveClock >= 100 {
            status = .drawFiftyMove
            return
        }

        status = inCheck ? .check(turn) : .playing
    }

    func isInsufficientMaterial() -> Bool {
        var lightMinors: [(PieceKind, ChessSquare)] = []
        var darkMinors: [(PieceKind, ChessSquare)] = []

        for idx in 0..<64 {
            guard let piece = squares[idx] else { continue }
            switch piece.kind {
            case .pawn, .rook, .queen:
                return false
            case .king:
                continue
            case .bishop, .knight:
                let sq = ChessSquare(file: idx % 8, rank: idx / 8)
                if piece.color == .light {
                    lightMinors.append((piece.kind, sq))
                } else {
                    darkMinors.append((piece.kind, sq))
                }
            }
        }

        let totalMinors = lightMinors.count + darkMinors.count
        // K vs K, K+minor vs K
        if totalMinors <= 1 { return true }

        // K+B vs K+B on same-colored squares cannot checkmate
        if lightMinors.count == 1, darkMinors.count == 1,
           lightMinors[0].0 == .bishop, darkMinors[0].0 == .bishop {
            return lightMinors[0].1.isLightSquare == darkMinors[0].1.isLightSquare
        }

        return false
    }

    func repetitionKey() -> String {
        var out = ""
        for rank in stride(from: 7, through: 0, by: -1) {
            var empty = 0
            for file in 0..<8 {
                if let p = squares[rank * 8 + file] {
                    if empty > 0 {
                        out.append(String(empty))
                        empty = 0
                    }
                    out.append(p.fenCharacter)
                } else {
                    empty += 1
                }
            }
            if empty > 0 { out.append(String(empty)) }
            if rank > 0 { out.append("/") }
        }
        out.append(" \(turn == .light ? "w" : "b") \(castlingRights.fenString)")

        // Only record en passant target if an enemy pawn can legally capture it
        if let ep = enPassantTarget, hasLegalEnPassantCapture(at: ep) {
            out.append(" \(ep.algebraic)")
        } else {
            out.append(" -")
        }
        return out
    }

    private func hasLegalEnPassantCapture(at ep: ChessSquare) -> Bool {
        let pawnRank = turn == .light ? ep.rank - 1 : ep.rank + 1
        guard (0..<8).contains(pawnRank) else { return false }
        for df in [-1, 1] {
            let pf = ep.file + df
            guard (0..<8).contains(pf) else { continue }
            let fromSq = ChessSquare(file: pf, rank: pawnRank)
            if let p = piece(at: fromSq), p.color == turn, p.kind == .pawn {
                let capturedSq = ChessSquare(file: ep.file, rank: pawnRank)
                let victim = piece(at: capturedSq)
                let move = ChessMove(
                    from: fromSq, to: ep, movedPiece: p,
                    capturedPiece: victim, capturedSquare: capturedSq, promotion: nil,
                    isCastlingKingside: false, isCastlingQueenside: false, isEnPassant: true
                )
                var copy = self
                copy.applyUnchecked(move)
                if !copy.isKingInCheck(for: turn) {
                    return true
                }
            }
        }
        return false
    }
}

// MARK: - Stateful Session Engine (Supports Exact Undo & Restart)

struct ChessSnapshot {
    let boardState: ChessBoardState
    let whiteTimeRemaining: TimeInterval
    let blackTimeRemaining: TimeInterval
}

@MainActor
final class ChessSessionEngine {
    private(set) var state: ChessBoardState
    private(set) var difficulty: ChessDifficulty
    private(set) var timeControl: ChessTimeControl
    private(set) var whiteTimeRemaining: TimeInterval
    private(set) var blackTimeRemaining: TimeInterval
    private(set) var moveHistory: [ChessMove] = []
    private var undoStack: [ChessSnapshot] = []

    var canUndo: Bool {
        !undoStack.isEmpty
    }

    /// Returns whether undo is available for the active game mode and human color.
    /// In AI mode when playing Brown (`.dark`), requires at least 2 plies (AI opening + human move)
    /// so undo never strips away the AI's opening move before the human has played.
    func canUndo(mode: ChessGameMode, humanColor: PieceColor = .light) -> Bool {
        switch mode {
        case .twoPlayer:
            return !undoStack.isEmpty
        case .vsAI:
            if humanColor == .light {
                return !undoStack.isEmpty
            } else {
                return undoStack.count >= 2
            }
        }
    }

    init(difficulty: ChessDifficulty = .intermediate, timeControl: ChessTimeControl = .untimed) {
        self.difficulty = difficulty
        self.timeControl = timeControl
        let initialSecs = timeControl.initialSeconds ?? 0
        self.whiteTimeRemaining = initialSecs
        self.blackTimeRemaining = initialSecs
        self.state = ChessBoardState()
    }

    func reset(difficulty: ChessDifficulty? = nil, timeControl: ChessTimeControl? = nil) {
        if let difficulty { self.difficulty = difficulty }
        if let timeControl { self.timeControl = timeControl }
        let initialSecs = self.timeControl.initialSeconds ?? 0
        self.whiteTimeRemaining = initialSecs
        self.blackTimeRemaining = initialSecs
        self.state = ChessBoardState()
        self.moveHistory.removeAll()
        self.undoStack.removeAll()
    }

    func updateDifficulty(_ difficulty: ChessDifficulty) {
        self.difficulty = difficulty
    }

    @discardableResult
    func performMove(_ move: ChessMove) -> Bool {
        let snapshot = ChessSnapshot(
            boardState: state,
            whiteTimeRemaining: whiteTimeRemaining,
            blackTimeRemaining: blackTimeRemaining
        )
        guard state.makeMove(move) else { return false }
        undoStack.append(snapshot)
        moveHistory.append(move)
        return true
    }

    /// Undoes one single half-move (ply), restoring exact board state, clocks, and castling/EP rights.
    @discardableResult
    func undoSinglePly() -> Bool {
        guard let last = undoStack.popLast() else { return false }
        state = last.boardState
        whiteTimeRemaining = last.whiteTimeRemaining
        blackTimeRemaining = last.blackTimeRemaining
        _ = moveHistory.popLast()
        return true
    }

    /// Undoes back to the human player's turn so Undo reverses both the player's move and the AI's reply
    /// (or just the player's move if the AI has not replied yet). Supports playing as either Cream or Brown.
    @discardableResult
    func undoToPlayerTurn(humanColor: PieceColor = .light) -> Int {
        guard canUndo(mode: .vsAI, humanColor: humanColor) else { return 0 }
        var pliesUndone = 0
        if undoSinglePly() {
            pliesUndone += 1
        }
        while state.turn != humanColor, undoSinglePly() {
            pliesUndone += 1
        }
        return pliesUndone
    }

    /// Undoes according to game mode: 1 ply in two-player mode, or back to the human player's turn in AI mode.
    @discardableResult
    func undo(mode: ChessGameMode, humanColor: PieceColor = .light) -> Int {
        switch mode {
        case .twoPlayer:
            return undoSinglePly() ? 1 : 0
        case .vsAI:
            return undoToPlayerTurn(humanColor: humanColor)
        }
    }

    /// Advances active clock; returns winner color if a flag falls.
    @discardableResult
    func tickClock(elapsed: TimeInterval) -> PieceColor? {
        guard timeControl.initialSeconds != nil, !state.status.isTerminal, elapsed > 0 else {
            return nil
        }
        if state.turn == .light {
            whiteTimeRemaining = max(0, whiteTimeRemaining - elapsed)
            if whiteTimeRemaining <= 0 {
                state.forceTimeout(winner: .dark)
                return .dark
            }
        } else {
            blackTimeRemaining = max(0, blackTimeRemaining - elapsed)
            if blackTimeRemaining <= 0 {
                state.forceTimeout(winner: .light)
                return .light
            }
        }
        return nil
    }
}

// MARK: - Grandmaster Chess AI
// High-performance compact integer board (FastBoard) with Zobrist hashing,
// Opening Book, Iterative Deepening, Aspiration Windows, PVS Alpha-Beta,
// Transposition Table, Null-Move Pruning, Check Extensions, Late Move Reductions,
// Killer/History Heuristics, Quiescence Search with Delta Pruning, and PeSTO
// Tapered Midgame/Endgame Positional Evaluation.

enum ChessAI {
    private static let mateScore = 100_000
    private static let mateThreshold = 90_000
    private static let maxPly = 64

    // MARK: - Public Entry Point

    static func bestMove(for state: ChessBoardState, difficulty: ChessDifficulty) -> ChessMove? {
        let color = state.turn
        let legal = state.legalMoves(for: color)
        guard !legal.isEmpty else { return nil }
        if legal.count == 1 { return legal[0] }

        var board = FastBoard(from: state)

        switch difficulty {
        case .beginner:
            return chooseBeginnerMove(board: &board, legalMoves: legal)

        case .intermediate:
            // Play sound book openings in the early opening (first 3 full moves)
            if state.fullMoveNumber <= 3, let bookPacked = OpeningBook.probe(hash: board.hash, preferTop: false),
               let matched = matchLegalMove(bookPacked, in: legal) {
                return matched
            }
            let packed = Searcher.search(
                board: &board,
                maxDepth: 4,
                timeLimitSeconds: 0.28,
                maxNodes: 140_000,
                ttSizePower: 14, // 16,384 entries
                enableNullMove: false,
                topPoolSize: 2,
                poolThresholdCp: 24,
                gameRepetitionCounts: state.positionCounts,
                rootBoardState: state
            )
            return matchLegalMove(packed, in: legal) ?? legal[0]

        case .advanced:
            // Full Grandmaster curated opening repertoire
            if let bookPacked = OpeningBook.probe(hash: board.hash, preferTop: true),
               let matched = matchLegalMove(bookPacked, in: legal) {
                return matched
            }
            let packed = Searcher.search(
                board: &board,
                maxDepth: 10,
                timeLimitSeconds: 1.15,
                maxNodes: 1_200_000,
                ttSizePower: 16, // 65,536 entries
                enableNullMove: true,
                topPoolSize: 1,
                poolThresholdCp: 0,
                gameRepetitionCounts: state.positionCounts,
                rootBoardState: state
            )
            return matchLegalMove(packed, in: legal) ?? legal[0]
        }
    }

    private static func matchLegalMove(_ packed: Int32, in legalMoves: [ChessMove]) -> ChessMove? {
        guard packed != 0 else { return nil }
        let fromIdx = Int(packed & 0x3F)
        let toIdx = Int((packed >> 6) & 0x3F)
        let promoCode = Int((packed >> 12) & 0x7)
        let fromSq = ChessSquare(file: fromIdx & 7, rank: fromIdx >> 3)
        let toSq = ChessSquare(file: toIdx & 7, rank: toIdx >> 3)
        let promoKind: PieceKind?
        switch promoCode {
        case 2: promoKind = .knight
        case 3: promoKind = .bishop
        case 4: promoKind = .rook
        case 5: promoKind = .queen
        default: promoKind = nil
        }
        return legalMoves.first { $0.from == fromSq && $0.to == toSq && $0.promotion == promoKind }
    }

    // MARK: - Beginner (Easy) Move Selection

    private static func chooseBeginnerMove(board: inout FastBoard, legalMoves: [ChessMove]) -> ChessMove? {
        var pseudo = [Int32]()
        pseudo.reserveCapacity(48)
        board.generatePseudoLegalMoves(capturesOnly: false, into: &pseudo)

        var scored: [(move: Int32, score: Int)] = []
        scored.reserveCapacity(pseudo.count)

        let moverSide = board.side
        for m in pseudo {
            let undo = board.makeMove(m)
            if board.isKingAttacked(side: moverSide) {
                board.unmakeMove(m, undo)
                continue
            }
            // Spot obvious mate-in-1 cleanly so Easy still finishes won games
            if !board.hasAnyLegalMove() && board.isKingAttacked(side: board.side) {
                board.unmakeMove(m, undo)
                if let matched = matchLegalMove(m, in: legalMoves) {
                    return matched
                }
            }
            let evalScore = -Evaluator.evaluate(&board)
            board.unmakeMove(m, undo)
            let jitter = Int.random(in: -95...95)
            scored.append((m, evalScore + jitter))
        }

        scored.sort { $0.score > $1.score }
        let poolCount = min(3, scored.count)
        guard poolCount > 0 else { return legalMoves.randomElement() }
        let chosen = scored[Int.random(in: 0..<poolCount)].move
        return matchLegalMove(chosen, in: legalMoves) ?? legalMoves.randomElement()
    }

    // MARK: - Zobrist Hashing Keys (Deterministic SplitMix64)

    private enum Zobrist {
        static let pieceKeys: [UInt64] = {
            var seed: UInt64 = 0x9E3779B97F4A7C15
            var arr = [UInt64](repeating: 0, count: 13 * 64)
            for i in 0..<arr.count {
                arr[i] = next(&seed)
            }
            return arr
        }()

        static let castlingKeys: [UInt64] = {
            var seed: UInt64 = 0xBF58476D1CE4E5B9
            return (0..<16).map { _ in next(&seed) }
        }()

        static let epFileKeys: [UInt64] = {
            var seed: UInt64 = 0x94D049BB133111EB
            return (0..<9).map { _ in next(&seed) }
        }()

        static let sideKey: UInt64 = {
            var seed: UInt64 = 0xD1B54A32D192ED03
            return next(&seed)
        }()

        @inline(__always)
        private static func next(_ state: inout UInt64) -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }

        @inline(__always)
        static func pieceKey(_ piece: Int8, sq: Int) -> UInt64 {
            pieceKeys[(Int(piece) + 6) * 64 + sq]
        }
    }

    // MARK: - Packed Move Helpers

    // Move bit layout:
    // 0..5:   from (0..63)
    // 6..11:  to (0..63)
    // 12..14: promo (0=none, 2=N, 3=B, 4=R, 5=Q)
    // 15..17: flag (0=normal, 1=enPassant, 2=castleKS, 3=castleQS, 4=doublePush)
    // 18..20: capturedAbs (0..6)
    // 21..23: movedAbs (1..6)
    private static let flagNormal: Int32 = 0
    private static let flagEP: Int32 = 1
    private static let flagCastleKS: Int32 = 2
    private static let flagCastleQS: Int32 = 3
    private static let flagDoublePush: Int32 = 4

    @inline(__always)
    private static func packMove(
        from: Int,
        to: Int,
        promo: Int = 0,
        flag: Int32 = 0,
        capturedAbs: Int = 0,
        movedAbs: Int
    ) -> Int32 {
        Int32(from)
            | (Int32(to) << 6)
            | (Int32(promo) << 12)
            | (flag << 15)
            | (Int32(capturedAbs) << 18)
            | (Int32(movedAbs) << 21)
    }

    @inline(__always) private static func moveFrom(_ m: Int32) -> Int { Int(m & 0x3F) }
    @inline(__always) private static func moveTo(_ m: Int32) -> Int { Int((m >> 6) & 0x3F) }
    @inline(__always) private static func movePromo(_ m: Int32) -> Int { Int((m >> 12) & 0x7) }
    @inline(__always) private static func moveFlag(_ m: Int32) -> Int32 { (m >> 15) & 0x7 }
    @inline(__always) private static func moveCapturedAbs(_ m: Int32) -> Int { Int((m >> 18) & 0x7) }
    @inline(__always) private static func moveMovedAbs(_ m: Int32) -> Int { Int((m >> 21) & 0x7) }

    // MARK: - Fast Compact Integer Board (Zero-Allocation Make/Unmake)

    private struct FastUndo {
        let captured: Int8
        let castling: UInt8
        let epSquare: Int8
        let halfMoveClock: Int16
        let hash: UInt64
    }

    private struct FastBoard {
        // 0=empty; Light: 1=P,2=N,3=B,4=R,5=Q,6=K; Dark: -1..-6
        var sq: [Int8]
        var side: Int8 // +1 = light, -1 = dark
        var castling: UInt8 // bit0=WK, bit1=WQ, bit2=BK, bit3=BQ
        var epSquare: Int8 // -1 or 0..63
        var halfMoveClock: Int16
        var whiteKingSq: Int
        var blackKingSq: Int
        var hash: UInt64

        static let castlingMask: [UInt8] = {
            var m = [UInt8](repeating: 15, count: 64)
            m[0] = 13  // a1 -> clear WQ (bit 1)
            m[4] = 12  // e1 -> clear WK & WQ
            m[7] = 14  // h1 -> clear WK (bit 0)
            m[56] = 7  // a8 -> clear BQ (bit 3)
            m[60] = 3  // e8 -> clear BK & BQ
            m[63] = 11 // h8 -> clear BK (bit 2)
            return m
        }()

        static let knightSteps: [(Int, Int)] = [(-2,-1),(-2,1),(-1,-2),(-1,2),(1,-2),(1,2),(2,-1),(2,1)]
        static let kingSteps: [(Int, Int)] = [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]
        static let orthoDirs: [(Int, Int)] = [(1,0),(-1,0),(0,1),(0,-1)]
        static let diagDirs: [(Int, Int)] = [(1,1),(1,-1),(-1,1),(-1,-1)]

        init() {
            self.sq = [Int8](repeating: 0, count: 64)
            let back: [Int8] = [4, 2, 3, 5, 6, 3, 2, 4]
            for f in 0..<8 {
                sq[f] = back[f]
                sq[8 + f] = 1
                sq[48 + f] = -1
                sq[56 + f] = -back[f]
            }
            self.side = 1
            self.castling = 15
            self.epSquare = -1
            self.halfMoveClock = 0
            self.whiteKingSq = 4
            self.blackKingSq = 60
            self.hash = 0
            self.hash = computeHash()
        }

        init(from state: ChessBoardState) {
            self.sq = [Int8](repeating: 0, count: 64)
            var wk = 4
            var bk = 60
            for idx in 0..<64 {
                if let p = state.squares[idx] {
                    let absVal: Int8
                    switch p.kind {
                    case .pawn:   absVal = 1
                    case .knight: absVal = 2
                    case .bishop: absVal = 3
                    case .rook:   absVal = 4
                    case .queen:  absVal = 5
                    case .king:   absVal = 6
                    }
                    let signed: Int8 = p.color == .light ? absVal : -absVal
                    sq[idx] = signed
                    if signed == 6 { wk = idx }
                    else if signed == -6 { bk = idx }
                }
            }
            self.side = state.turn == .light ? 1 : -1
            var c: UInt8 = 0
            if state.castlingRights.whiteKingside { c |= 1 }
            if state.castlingRights.whiteQueenside { c |= 2 }
            if state.castlingRights.blackKingside { c |= 4 }
            if state.castlingRights.blackQueenside { c |= 8 }
            self.castling = c
            if let ep = state.enPassantTarget {
                self.epSquare = Int8(ep.rank * 8 + ep.file)
            } else {
                self.epSquare = -1
            }
            self.halfMoveClock = Int16(min(30000, state.halfMoveClock))
            self.whiteKingSq = wk
            self.blackKingSq = bk
            self.hash = 0
            self.hash = computeHash()
        }

        func computeHash() -> UInt64 {
            var h: UInt64 = 0
            for idx in 0..<64 {
                let p = sq[idx]
                if p != 0 {
                    h ^= Zobrist.pieceKey(p, sq: idx)
                }
            }
            h ^= Zobrist.castlingKeys[Int(castling)]
            h ^= Zobrist.epFileKeys[epSquare >= 0 ? Int(epSquare & 7) : 8]
            if side < 0 { h ^= Zobrist.sideKey }
            return h
        }

        mutating func makeMove(_ m: Int32) -> FastUndo {
            let from = ChessAI.moveFrom(m)
            let to = ChessAI.moveTo(m)
            let promo = ChessAI.movePromo(m)
            let flag = ChessAI.moveFlag(m)

            let moved = sq[from]
            let captured = sq[to]
            let undo = FastUndo(
                captured: captured,
                castling: castling,
                epSquare: epSquare,
                halfMoveClock: halfMoveClock,
                hash: hash
            )

            // Update hash: remove old ep & castling
            hash ^= Zobrist.castlingKeys[Int(castling)]
            hash ^= Zobrist.epFileKeys[epSquare >= 0 ? Int(epSquare & 7) : 8]

            // Remove moved piece from origin
            hash ^= Zobrist.pieceKey(moved, sq: from)
            sq[from] = 0

            // Remove captured piece if normal capture
            if captured != 0 {
                hash ^= Zobrist.pieceKey(captured, sq: to)
            }

            // En passant capture
            if flag == ChessAI.flagEP {
                let capSq = side > 0 ? (to - 8) : (to + 8)
                let epVictim = sq[capSq]
                hash ^= Zobrist.pieceKey(epVictim, sq: capSq)
                sq[capSq] = 0
            }

            // Place moved (or promoted) piece at destination
            let placed: Int8 = promo > 0 ? (side > 0 ? Int8(promo) : -Int8(promo)) : moved
            sq[to] = placed
            hash ^= Zobrist.pieceKey(placed, sq: to)

            // Track king positions
            if moved == 6 { whiteKingSq = to }
            else if moved == -6 { blackKingSq = to }

            // Castling rook shift
            if flag == ChessAI.flagCastleKS {
                let rFrom = side > 0 ? 7 : 63
                let rTo = side > 0 ? 5 : 61
                let rook = sq[rFrom]
                hash ^= Zobrist.pieceKey(rook, sq: rFrom)
                hash ^= Zobrist.pieceKey(rook, sq: rTo)
                sq[rFrom] = 0
                sq[rTo] = rook
            } else if flag == ChessAI.flagCastleQS {
                let rFrom = side > 0 ? 0 : 56
                let rTo = side > 0 ? 3 : 59
                let rook = sq[rFrom]
                hash ^= Zobrist.pieceKey(rook, sq: rFrom)
                hash ^= Zobrist.pieceKey(rook, sq: rTo)
                sq[rFrom] = 0
                sq[rTo] = rook
            }

            // Update castling rights
            castling &= FastBoard.castlingMask[from] & FastBoard.castlingMask[to]
            hash ^= Zobrist.castlingKeys[Int(castling)]

            // Update en passant target
            if flag == ChessAI.flagDoublePush {
                epSquare = Int8((from + to) >> 1)
            } else {
                epSquare = -1
            }
            hash ^= Zobrist.epFileKeys[epSquare >= 0 ? Int(epSquare & 7) : 8]

            // Half-move clock
            if abs(Int(moved)) == 1 || captured != 0 || flag == ChessAI.flagEP {
                halfMoveClock = 0
            } else {
                halfMoveClock += 1
            }

            // Flip side to move
            side = -side
            hash ^= Zobrist.sideKey
            return undo
        }

        mutating func unmakeMove(_ m: Int32, _ undo: FastUndo) {
            side = -side
            let from = ChessAI.moveFrom(m)
            let to = ChessAI.moveTo(m)
            let promo = ChessAI.movePromo(m)
            let flag = ChessAI.moveFlag(m)

            let moved: Int8 = promo > 0 ? (side > 0 ? 1 : -1) : sq[to]
            sq[from] = moved
            sq[to] = undo.captured

            if moved == 6 { whiteKingSq = from }
            else if moved == -6 { blackKingSq = from }

            if flag == ChessAI.flagEP {
                let capSq = side > 0 ? (to - 8) : (to + 8)
                sq[capSq] = side > 0 ? -1 : 1
            } else if flag == ChessAI.flagCastleKS {
                let rFrom = side > 0 ? 7 : 63
                let rTo = side > 0 ? 5 : 61
                sq[rFrom] = sq[rTo]
                sq[rTo] = 0
            } else if flag == ChessAI.flagCastleQS {
                let rFrom = side > 0 ? 0 : 56
                let rTo = side > 0 ? 3 : 59
                sq[rFrom] = sq[rTo]
                sq[rTo] = 0
            }

            castling = undo.castling
            epSquare = undo.epSquare
            halfMoveClock = undo.halfMoveClock
            hash = undo.hash
        }

        mutating func makeNullMove() -> (ep: Int8, hash: UInt64) {
            let oldEP = epSquare
            let oldHash = hash
            hash ^= Zobrist.epFileKeys[epSquare >= 0 ? Int(epSquare & 7) : 8]
            epSquare = -1
            hash ^= Zobrist.epFileKeys[8]
            side = -side
            hash ^= Zobrist.sideKey
            return (oldEP, oldHash)
        }

        mutating func unmakeNullMove(_ saved: (ep: Int8, hash: UInt64)) {
            side = -side
            epSquare = saved.ep
            hash = saved.hash
        }

        @inline(__always)
        func isKingAttacked(side targetSide: Int8) -> Bool {
            let kSq = targetSide > 0 ? whiteKingSq : blackKingSq
            return isSquareAttacked(kSq, bySide: -targetSide)
        }

        func isSquareAttacked(_ targetSq: Int, bySide attacker: Int8) -> Bool {
            let tf = targetSq & 7
            let tr = targetSq >> 3

            // 1. Pawn attacks
            let pawnRank = tr - Int(attacker)
            if pawnRank >= 0 && pawnRank < 8 {
                let enemyPawn: Int8 = attacker
                if tf > 0 && sq[pawnRank * 8 + tf - 1] == enemyPawn { return true }
                if tf < 7 && sq[pawnRank * 8 + tf + 1] == enemyPawn { return true }
            }

            // 2. Knight attacks
            let enemyKnight: Int8 = attacker * 2
            for (df, dr) in FastBoard.knightSteps {
                let f = tf + df
                let r = tr + dr
                if f >= 0 && f < 8 && r >= 0 && r < 8 && sq[r * 8 + f] == enemyKnight {
                    return true
                }
            }

            // 3. King attacks
            let enemyKing: Int8 = attacker * 6
            let oppKingSq = attacker > 0 ? whiteKingSq : blackKingSq
            if abs((oppKingSq & 7) - tf) <= 1 && abs((oppKingSq >> 3) - tr) <= 1 && sq[oppKingSq] == enemyKing {
                return true
            }

            // 4. Orthogonal rays (Rook / Queen)
            let enemyRook: Int8 = attacker * 4
            let enemyQueen: Int8 = attacker * 5
            for (df, dr) in FastBoard.orthoDirs {
                var f = tf + df
                var r = tr + dr
                while f >= 0 && f < 8 && r >= 0 && r < 8 {
                    let p = sq[r * 8 + f]
                    if p != 0 {
                        if p == enemyRook || p == enemyQueen { return true }
                        break
                    }
                    f += df
                    r += dr
                }
            }

            // 5. Diagonal rays (Bishop / Queen)
            let enemyBishop: Int8 = attacker * 3
            for (df, dr) in FastBoard.diagDirs {
                var f = tf + df
                var r = tr + dr
                while f >= 0 && f < 8 && r >= 0 && r < 8 {
                    let p = sq[r * 8 + f]
                    if p != 0 {
                        if p == enemyBishop || p == enemyQueen { return true }
                        break
                    }
                    f += df
                    r += dr
                }
            }

            return false
        }

        func hasNonPawnMaterial(for targetSide: Int8) -> Bool {
            for i in 0..<64 {
                let p = sq[i]
                if (targetSide > 0 && p >= 2 && p <= 5) || (targetSide < 0 && p <= -2 && p >= -5) {
                    return true
                }
            }
            return false
        }

        func isInsufficientMaterial() -> Bool {
            var minorCount = 0
            var lightBishopColor = -1
            var darkBishopColor = -1
            for i in 0..<64 {
                let p = sq[i]
                if p == 0 { continue }
                let a = abs(Int(p))
                if a == 1 || a == 4 || a == 5 { return false }
                if a == 2 {
                    minorCount += 1
                    if minorCount > 1 { return false }
                } else if a == 3 {
                    minorCount += 1
                    let sqColor = ((i & 7) + (i >> 3)) & 1
                    if p > 0 { lightBishopColor = sqColor } else { darkBishopColor = sqColor }
                }
            }
            if minorCount <= 1 { return true }
            if minorCount == 2 && lightBishopColor >= 0 && darkBishopColor >= 0 {
                return lightBishopColor == darkBishopColor
            }
            return false
        }

        mutating func hasAnyLegalMove() -> Bool {
            var buf = [Int32]()
            buf.reserveCapacity(40)
            generatePseudoLegalMoves(capturesOnly: false, into: &buf)
            let mover = side
            for m in buf {
                let u = makeMove(m)
                let ok = !isKingAttacked(side: mover)
                unmakeMove(m, u)
                if ok { return true }
            }
            return false
        }

        func generatePseudoLegalMoves(capturesOnly: Bool, into out: inout [Int32]) {
            let s = side
            let isWhite = s > 0
            let dir = isWhite ? 8 : -8
            let startRank = isWhite ? 1 : 6
            let promoRank = isWhite ? 7 : 0
            let ep = Int(epSquare)

            for idx in 0..<64 {
                let p = sq[idx]
                if p == 0 || (isWhite ? p < 0 : p > 0) { continue }
                let absP = Int(isWhite ? p : -p)
                let f = idx & 7
                let r = idx >> 3

                switch absP {
                case 1: // Pawn
                    let one = idx + dir
                    let oneRank = one >> 3
                    if !capturesOnly && sq[one] == 0 {
                        if oneRank == promoRank {
                            out.append(ChessAI.packMove(from: idx, to: one, promo: 5, movedAbs: 1))
                            out.append(ChessAI.packMove(from: idx, to: one, promo: 2, movedAbs: 1))
                            out.append(ChessAI.packMove(from: idx, to: one, promo: 4, movedAbs: 1))
                            out.append(ChessAI.packMove(from: idx, to: one, promo: 3, movedAbs: 1))
                        } else {
                            out.append(ChessAI.packMove(from: idx, to: one, movedAbs: 1))
                            if r == startRank {
                                let two = one + dir
                                if sq[two] == 0 {
                                    out.append(ChessAI.packMove(from: idx, to: two, flag: ChessAI.flagDoublePush, movedAbs: 1))
                                }
                            }
                        }
                    } else if capturesOnly && oneRank == promoRank && sq[one] == 0 {
                        out.append(ChessAI.packMove(from: idx, to: one, promo: 5, movedAbs: 1))
                        out.append(ChessAI.packMove(from: idx, to: one, promo: 2, movedAbs: 1))
                    }

                    // Diagonal captures & en passant
                    for df in [-1, 1] {
                        let nf = f + df
                        if nf < 0 || nf >= 8 { continue }
                        let dst = one + df
                        let target = sq[dst]
                        if target != 0 && (isWhite ? target < 0 : target > 0) {
                            let capAbs = Int(target > 0 ? target : -target)
                            if (dst >> 3) == promoRank {
                                out.append(ChessAI.packMove(from: idx, to: dst, promo: 5, capturedAbs: capAbs, movedAbs: 1))
                                out.append(ChessAI.packMove(from: idx, to: dst, promo: 2, capturedAbs: capAbs, movedAbs: 1))
                                out.append(ChessAI.packMove(from: idx, to: dst, promo: 4, capturedAbs: capAbs, movedAbs: 1))
                                out.append(ChessAI.packMove(from: idx, to: dst, promo: 3, capturedAbs: capAbs, movedAbs: 1))
                            } else {
                                out.append(ChessAI.packMove(from: idx, to: dst, capturedAbs: capAbs, movedAbs: 1))
                            }
                        } else if dst == ep {
                            out.append(ChessAI.packMove(from: idx, to: dst, flag: ChessAI.flagEP, capturedAbs: 1, movedAbs: 1))
                        }
                    }

                case 2: // Knight
                    for (df, dr) in FastBoard.knightSteps {
                        let nf = f + df
                        let nr = r + dr
                        if nf < 0 || nf >= 8 || nr < 0 || nr >= 8 { continue }
                        let dst = nr * 8 + nf
                        let target = sq[dst]
                        if target == 0 {
                            if !capturesOnly {
                                out.append(ChessAI.packMove(from: idx, to: dst, movedAbs: 2))
                            }
                        } else if isWhite ? target < 0 : target > 0 {
                            let capAbs = Int(target > 0 ? target : -target)
                            out.append(ChessAI.packMove(from: idx, to: dst, capturedAbs: capAbs, movedAbs: 2))
                        }
                    }

                case 3: // Bishop
                    appendSlides(from: idx, f: f, r: r, pieceAbs: 3, dirs: FastBoard.diagDirs, isWhite: isWhite, capturesOnly: capturesOnly, into: &out)

                case 4: // Rook
                    appendSlides(from: idx, f: f, r: r, pieceAbs: 4, dirs: FastBoard.orthoDirs, isWhite: isWhite, capturesOnly: capturesOnly, into: &out)

                case 5: // Queen
                    appendSlides(from: idx, f: f, r: r, pieceAbs: 5, dirs: FastBoard.orthoDirs, isWhite: isWhite, capturesOnly: capturesOnly, into: &out)
                    appendSlides(from: idx, f: f, r: r, pieceAbs: 5, dirs: FastBoard.diagDirs, isWhite: isWhite, capturesOnly: capturesOnly, into: &out)

                case 6: // King
                    for (df, dr) in FastBoard.kingSteps {
                        let nf = f + df
                        let nr = r + dr
                        if nf < 0 || nf >= 8 || nr < 0 || nr >= 8 { continue }
                        let dst = nr * 8 + nf
                        let target = sq[dst]
                        if target == 0 {
                            if !capturesOnly {
                                out.append(ChessAI.packMove(from: idx, to: dst, movedAbs: 6))
                            }
                        } else if isWhite ? target < 0 : target > 0 {
                            let capAbs = Int(target > 0 ? target : -target)
                            out.append(ChessAI.packMove(from: idx, to: dst, capturedAbs: capAbs, movedAbs: 6))
                        }
                    }
                    if !capturesOnly {
                        if isWhite && idx == 4 {
                            if (castling & 1) != 0 && sq[5] == 0 && sq[6] == 0 && sq[7] == 4
                                && !isSquareAttacked(4, bySide: -1)
                                && !isSquareAttacked(5, bySide: -1)
                                && !isSquareAttacked(6, bySide: -1) {
                                out.append(ChessAI.packMove(from: 4, to: 6, flag: ChessAI.flagCastleKS, movedAbs: 6))
                            }
                            if (castling & 2) != 0 && sq[3] == 0 && sq[2] == 0 && sq[1] == 0 && sq[0] == 4
                                && !isSquareAttacked(4, bySide: -1)
                                && !isSquareAttacked(3, bySide: -1)
                                && !isSquareAttacked(2, bySide: -1) {
                                out.append(ChessAI.packMove(from: 4, to: 2, flag: ChessAI.flagCastleQS, movedAbs: 6))
                            }
                        } else if !isWhite && idx == 60 {
                            if (castling & 4) != 0 && sq[61] == 0 && sq[62] == 0 && sq[63] == -4
                                && !isSquareAttacked(60, bySide: 1)
                                && !isSquareAttacked(61, bySide: 1)
                                && !isSquareAttacked(62, bySide: 1) {
                                out.append(ChessAI.packMove(from: 60, to: 62, flag: ChessAI.flagCastleKS, movedAbs: 6))
                            }
                            if (castling & 8) != 0 && sq[59] == 0 && sq[58] == 0 && sq[57] == 0 && sq[56] == -4
                                && !isSquareAttacked(60, bySide: 1)
                                && !isSquareAttacked(59, bySide: 1)
                                && !isSquareAttacked(58, bySide: 1) {
                                out.append(ChessAI.packMove(from: 60, to: 58, flag: ChessAI.flagCastleQS, movedAbs: 6))
                            }
                        }
                    }

                default:
                    break
                }
            }
        }

        @inline(__always)
        private func appendSlides(
            from idx: Int,
            f: Int,
            r: Int,
            pieceAbs: Int,
            dirs: [(Int, Int)],
            isWhite: Bool,
            capturesOnly: Bool,
            into out: inout [Int32]
        ) {
            for (df, dr) in dirs {
                var nf = f + df
                var nr = r + dr
                while nf >= 0 && nf < 8 && nr >= 0 && nr < 8 {
                    let dst = nr * 8 + nf
                    let target = sq[dst]
                    if target == 0 {
                        if !capturesOnly {
                            out.append(ChessAI.packMove(from: idx, to: dst, movedAbs: pieceAbs))
                        }
                    } else {
                        if isWhite ? target < 0 : target > 0 {
                            let capAbs = Int(target > 0 ? target : -target)
                            out.append(ChessAI.packMove(from: idx, to: dst, capturedAbs: capAbs, movedAbs: pieceAbs))
                        }
                        break
                    }
                    nf += df
                    nr += dr
                }
            }
        }
    }

    // MARK: - Curated Grandmaster Opening Book

    private enum OpeningBook {
        // Strong master-level opening lines (UCI coordinates) covering both White & Black responses
        private static let lines: [[String]] = [
            // Ruy Lopez (Spanish)
            ["e2e4","e7e5","g1f3","b8c6","f1b5","a7a6","b5a4","g8f6","e1g1","f8e7","f1e1","b7b5","a4b3","d7d6","c2c3","e8g8"],
            ["e2e4","e7e5","g1f3","b8c6","f1b5","g8f6","e1g1","f6e4","d2d4","f8e7","d1e2","e4d6"],
            // Italian Game (Giuoco Piano & Two Knights)
            ["e2e4","e7e5","g1f3","b8c6","f1c4","f8c5","c2c3","g8f6","d2d3","d7d6","e1g1","e8g8"],
            ["e2e4","e7e5","g1f3","b8c6","f1c4","g8f6","d2d3","f8c5","c2c3","d7d6","e1g1","e8g8"],
            // Scotch Game
            ["e2e4","e7e5","g1f3","b8c6","d2d4","e5d4","f3d4","g8f6","b1c3","f8b4"],
            // Sicilian Defense (Najdorf, Classical, Sveshnikov, Rossolimo)
            ["e2e4","c7c5","g1f3","d7d6","d2d4","c5d4","f3d4","g8f6","b1c3","a7a6","f1e2","e7e5","d4b3","f8e7"],
            ["e2e4","c7c5","g1f3","b8c6","d2d4","c5d4","f3d4","g8f6","b1c3","e7e5","d4b5","d7d6"],
            ["e2e4","c7c5","g1f3","b8c6","f1b5","g7g6","e1g1","f8g7","f1e1","g8f6"],
            ["e2e4","c7c5","g1f3","e7e6","d2d4","c5d4","f3d4","b8c6","b1c3","d8c7"],
            // French Defense
            ["e2e4","e7e6","d2d4","d7d5","b1c3","g8f6","e4e5","f6d7","f2f4","c7c5","g1f3","b8c6"],
            ["e2e4","e7e6","d2d4","d7d5","b1d2","g8f6","e4e5","f6d7","f1d3","c7c5","c2c3","b8c6"],
            // Caro-Kann Defense
            ["e2e4","c7c6","d2d4","d7d5","b1c3","d5e4","c3e4","c8f5","e4g3","f5g6","h2h4","h7h6","g1f3","b8d7"],
            ["e2e4","c7c6","d2d4","d7d5","e4e5","c8f5","g1f3","e7e6","f1e2","c6c5"],
            // Queen's Gambit Declined & Slav
            ["d2d4","d7d5","c2c4","e7e6","b1c3","g8f6","c1g5","f8e7","e2e3","e8g8","g1f3","h7h6"],
            ["d2d4","d7d5","c2c4","c7c6","g1f3","g8f6","b1c3","d5c4","a2a4","c8f5","e2e3","e7e6"],
            // Queen's Gambit Accepted
            ["d2d4","d7d5","c2c4","d5c4","g1f3","g8f6","e2e3","e7e6","f1c4","c7c5","e1g1","a7a6"],
            // Nimzo-Indian & Queen's Indian
            ["d2d4","g8f6","c2c4","e7e6","b1c3","f8b4","e2e3","e8g8","f1d3","d7d5","g1f3","c7c5"],
            ["d2d4","g8f6","c2c4","e7e6","g1f3","b7b6","g2g3","c8b7","f1g2","f8e7","e1g1","e8g8"],
            // King's Indian Defense
            ["d2d4","g8f6","c2c4","g7g6","b1c3","f8g7","e2e4","d7d6","g1f3","e8g8","f1e2","e7e5","e1g1","b8c6"],
            // Grunfeld Defense
            ["d2d4","g8f6","c2c4","g7g6","b1c3","d7d5","c4d5","f6d5","e2e4","d5c3","b2c3","f8g7"],
            // London System (for both sides)
            ["d2d4","d7d5","c1f4","g8f6","e2e3","c7c5","c2c3","b8c6","b1d2","e7e6","g1f3","f8d6"],
            // English Opening
            ["c2c4","e7e5","b1c3","g8f6","g1f3","b8c6","g2g3","f8b4","f1g2","e8g8","e1g1","e5e4"],
            ["c2c4","c7c5","g1f3","g8f6","b1c3","b8c6","d2d4","c5d4","f3d4","e7e6"],
            // Reti Opening
            ["g1f3","d7d5","g2g3","g8f6","f1g2","c7c6","e1g1","c8f5","d2d3","e7e6"],
            // Scholar's Mate refutation (punishes premature Qh5 / Bc4 immediately)
            ["e2e4","e7e5","d1h5","b8c6","f1c4","g7g6","h5f3","g8f6"],
            ["e2e4","e7e5","f1c4","g8f6","d1h5","f6h5"]
        ]

        private static let table: [UInt64: [Int32]] = {
            var map: [UInt64: [Int32]] = [:]
            for line in lines {
                var board = FastBoard()
                for uci in line {
                    guard let packed = findUCIMove(uci, on: &board) else { break }
                    map[board.hash, default: []].append(packed)
                    _ = board.makeMove(packed)
                }
            }
            return map
        }()

        private static func findUCIMove(_ uci: String, on board: inout FastBoard) -> Int32? {
            let chars = Array(uci)
            guard chars.count >= 4,
                  let f1 = chars[0].asciiValue, let r1 = chars[1].asciiValue,
                  let f2 = chars[2].asciiValue, let r2 = chars[3].asciiValue else { return nil }
            let from = Int(r1 - 49) * 8 + Int(f1 - 97)
            let to = Int(r2 - 49) * 8 + Int(f2 - 97)
            var buf = [Int32]()
            buf.reserveCapacity(40)
            board.generatePseudoLegalMoves(capturesOnly: false, into: &buf)
            return buf.first { ChessAI.moveFrom($0) == from && ChessAI.moveTo($0) == to && ChessAI.movePromo($0) == 0 }
        }

        static func probe(hash: UInt64, preferTop: Bool) -> Int32? {
            guard let candidates = table[hash], !candidates.isEmpty else { return nil }
            if preferTop {
                // Slight bias toward most frequent mainline moves while keeping variety
                return candidates.randomElement()
            }
            let unique = Array(Set(candidates))
            return unique.randomElement()
        }
    }

    // MARK: - Transposition Table

    private struct TTEntry {
        var key: UInt64 = 0
        var bestMove: Int32 = 0
        var score: Int32 = 0
        var depth: Int8 = -1
        var flag: UInt8 = 0 // 0=empty, 1=exact, 2=lower, 3=upper
    }

    // MARK: - Alpha-Beta PVS Searcher with Iterative Deepening

    private final class Searcher {
        private var tt: [TTEntry]
        private let ttMask: Int
        private var killers: [Int32] // 2 killers per ply
        private var history: [Int32] // [2 * 64 * 64]
        private var pathHashes: [UInt64] = []
        private var gameHistoryHashes: [UInt64: Int] = [:]

        private var nodes: Int = 0
        private let maxNodes: Int
        private let deadline: TimeInterval
        private var aborted: Bool = false
        private let enableNullMove: Bool

        private init(
            ttSizePower: Int,
            maxNodes: Int,
            timeLimitSeconds: TimeInterval,
            enableNullMove: Bool,
            gameRepetitionCounts: [String: Int],
            rootBoard: FastBoard,
            rootBoardState: ChessBoardState
        ) {
            let size = 1 << ttSizePower
            self.tt = [TTEntry](repeating: TTEntry(), count: size)
            self.ttMask = size - 1
            self.killers = [Int32](repeating: 0, count: ChessAI.maxPly * 2)
            self.history = [Int32](repeating: 0, count: 2 * 64 * 64)
            self.maxNodes = maxNodes
            self.deadline = ProcessInfo.processInfo.systemUptime + timeLimitSeconds
            self.enableNullMove = enableNullMove
            self.pathHashes.reserveCapacity(ChessAI.maxPly + 4)
            // Seed current root hash if this exact position occurred earlier in the game
            let rootCount = gameRepetitionCounts[rootBoardState.repetitionKey()] ?? 1
            if rootCount >= 2 {
                self.gameHistoryHashes[rootBoard.hash] = rootCount - 1
            }
        }

        static func search(
            board: inout FastBoard,
            maxDepth: Int,
            timeLimitSeconds: TimeInterval,
            maxNodes: Int,
            ttSizePower: Int,
            enableNullMove: Bool,
            topPoolSize: Int,
            poolThresholdCp: Int,
            gameRepetitionCounts: [String: Int],
            rootBoardState: ChessBoardState
        ) -> Int32 {
            let searcher = Searcher(
                ttSizePower: ttSizePower,
                maxNodes: maxNodes,
                timeLimitSeconds: timeLimitSeconds,
                enableNullMove: enableNullMove,
                gameRepetitionCounts: gameRepetitionCounts,
                rootBoard: board,
                rootBoardState: rootBoardState
            )
            return searcher.iterativeDeepening(
                board: &board,
                maxDepth: maxDepth,
                topPoolSize: topPoolSize,
                poolThresholdCp: poolThresholdCp
            )
        }

        private func iterativeDeepening(
            board: inout FastBoard,
            maxDepth: Int,
            topPoolSize: Int,
            poolThresholdCp: Int
        ) -> Int32 {
            var rootMoves = [Int32]()
            rootMoves.reserveCapacity(48)
            board.generatePseudoLegalMoves(capturesOnly: false, into: &rootMoves)

            let mover = board.side
            var legalRoot: [Int32] = []
            legalRoot.reserveCapacity(rootMoves.count)
            for m in rootMoves {
                let u = board.makeMove(m)
                if !board.isKingAttacked(side: mover) {
                    legalRoot.append(m)
                }
                board.unmakeMove(m, u)
            }
            guard !legalRoot.isEmpty else { return 0 }
            if legalRoot.count == 1 { return legalRoot[0] }

            var bestMove: Int32 = legalRoot[0]
            var prevScore = 0
            var rootScores: [(move: Int32, score: Int)] = []

            pathHashes.append(board.hash)

            for depth in 1...maxDepth {
                if depth > 1 && shouldStop() { break }

                var alpha = -ChessAI.mateScore - 500
                var beta = ChessAI.mateScore + 500
                var delta = 45

                if depth >= 4 && abs(prevScore) < ChessAI.mateThreshold {
                    alpha = prevScore - delta
                    beta = prevScore + delta
                }

                var iterBestMove = bestMove
                var iterBestScore = -ChessAI.mateScore - 500
                var iterScores: [(move: Int32, score: Int)] = []

                // Aspiration loop
                while true {
                    iterScores.removeAll(keepingCapacity: true)
                    var ordered = legalRoot
                    sortMoves(&ordered, ttMove: bestMove, ply: 0, sideIdx: board.side > 0 ? 0 : 1)

                    var localAlpha = alpha
                    iterBestScore = -ChessAI.mateScore - 500
                    iterBestMove = ordered[0]

                    for (idx, m) in ordered.enumerated() {
                        let u = board.makeMove(m)
                        pathHashes.append(board.hash)

                        let score: Int
                        let isExactCandidate: Bool
                        if idx == 0 {
                            score = -pvs(&board, depth: depth - 1, ply: 1, alpha: -beta, beta: -localAlpha, allowNull: enableNullMove)
                            isExactCandidate = true
                        } else if topPoolSize > 1 && poolThresholdCp > 0 {
                            // When building a multi-move candidate pool (Medium), use a threshold window so
                            // fail-low moves strictly worse than (localAlpha - poolThresholdCp) are never mistaken for equal.
                            let poolFloor = max(alpha, localAlpha - poolThresholdCp)
                            var s = -pvs(&board, depth: depth - 1, ply: 1, alpha: -poolFloor - 1, beta: -poolFloor, allowNull: enableNullMove)
                            if s > poolFloor && !aborted {
                                s = -pvs(&board, depth: depth - 1, ply: 1, alpha: -beta, beta: -poolFloor, allowNull: enableNullMove)
                                isExactCandidate = true
                            } else {
                                isExactCandidate = false
                            }
                            score = s
                        } else {
                            // Zero-window scout search (Hard)
                            var s = -pvs(&board, depth: depth - 1, ply: 1, alpha: -localAlpha - 1, beta: -localAlpha, allowNull: enableNullMove)
                            if s > localAlpha && s < beta && !aborted {
                                s = -pvs(&board, depth: depth - 1, ply: 1, alpha: -beta, beta: -localAlpha, allowNull: enableNullMove)
                                isExactCandidate = true
                            } else {
                                isExactCandidate = false
                            }
                            score = s
                        }

                        pathHashes.removeLast()
                        board.unmakeMove(m, u)

                        if aborted { break }
                        if isExactCandidate {
                            iterScores.append((m, score))
                        }
                        if score > iterBestScore {
                            iterBestScore = score
                            iterBestMove = m
                        }
                        if score > localAlpha {
                            localAlpha = score
                        }
                        if localAlpha >= beta {
                            break
                        }
                    }

                    if aborted { break }

                    // Re-search with widened window on aspiration fail-low / fail-high
                    if iterBestScore <= alpha {
                        alpha = max(-ChessAI.mateScore - 500, alpha - delta)
                        delta *= 2
                    } else if iterBestScore >= beta {
                        beta = min(ChessAI.mateScore + 500, beta + delta)
                        delta *= 2
                    } else {
                        break
                    }
                }

                if !aborted {
                    bestMove = iterBestMove
                    prevScore = iterBestScore
                    rootScores = iterScores

                    // Store root PV in TT
                    storeTT(key: board.hash, bestMove: bestMove, score: prevScore, depth: depth, flag: 1, ply: 0)

                    // Stop early if forced checkmate is already proven
                    if abs(prevScore) >= ChessAI.mateThreshold {
                        break
                    }
                } else {
                    break
                }
            }

            if topPoolSize > 1, !rootScores.isEmpty, abs(prevScore) < ChessAI.mateThreshold {
                rootScores.sort { $0.score > $1.score }
                let bestSc = rootScores[0].score
                let pool = rootScores.prefix(topPoolSize).filter { bestSc - $0.score <= poolThresholdCp }
                if let picked = pool.randomElement() {
                    return picked.move
                }
            }
            return bestMove
        }

        private func pvs(
            _ board: inout FastBoard,
            depth initialDepth: Int,
            ply: Int,
            alpha initialAlpha: Int,
            beta: Int,
            allowNull: Bool
        ) -> Int {
            nodes += 1
            if (nodes & 2047) == 0 && shouldStop() {
                aborted = true
                return 0
            }

            if ply >= ChessAI.maxPly - 1 {
                return Evaluator.evaluate(&board)
            }

            // Draw detection (50-move rule, insufficient material, repetition)
            if board.halfMoveClock >= 100 || board.isInsufficientMaterial() || isRepetition(board.hash) {
                return 0
            }

            let inCheck = board.isKingAttacked(side: board.side)
            var depth = initialDepth
            // Check extension: never drop into quiescence while in check
            if inCheck && ply < ChessAI.maxPly - 4 {
                depth += 1
            }

            if depth <= 0 {
                return quiescence(&board, alpha: initialAlpha, beta: beta, ply: ply, qDepth: 8)
            }

            var alpha = initialAlpha
            let isPV = (beta - alpha) > 1

            // Mate distance pruning
            let mateBound = ChessAI.mateScore - ply
            if alpha < -mateBound { alpha = -mateBound }
            if beta > mateBound - 1 {
                if alpha >= mateBound - 1 { return mateBound - 1 }
            }

            // Transposition Table probe
            var ttMove: Int32 = 0
            let ttIdx = Int(board.hash & UInt64(ttMask))
            let entry = tt[ttIdx]
            if entry.flag != 0 && entry.key == board.hash {
                ttMove = entry.bestMove
                if !isPV && Int(entry.depth) >= depth {
                    let ttScore = decodeTTScore(Int(entry.score), ply: ply)
                    if entry.flag == 1 { return ttScore }
                    if entry.flag == 2 && ttScore >= beta { return ttScore }
                    if entry.flag == 3 && ttScore <= alpha { return ttScore }
                }
            }

            // Null-Move Pruning (skip in PV, in check, or pure pawn endgames)
            if allowNull && !isPV && !inCheck && depth >= 3 && board.hasNonPawnMaterial(for: board.side) {
                let reduction = depth >= 6 ? 3 : 2
                let saved = board.makeNullMove()
                let nullScore = -pvs(&board, depth: depth - 1 - reduction, ply: ply + 1, alpha: -beta, beta: -beta + 1, allowNull: false)
                board.unmakeNullMove(saved)
                if aborted { return 0 }
                if nullScore >= beta && abs(nullScore) < ChessAI.mateThreshold {
                    return beta
                }
            }

            // Reverse Futility Pruning (Static Null Move) at shallow depths
            if !isPV && !inCheck && depth <= 2 && abs(beta) < ChessAI.mateThreshold {
                let staticEval = Evaluator.evaluate(&board)
                let margin = depth == 1 ? 150 : 320
                if staticEval - margin >= beta {
                    return staticEval - margin
                }
            }

            var moves = [Int32]()
            moves.reserveCapacity(44)
            board.generatePseudoLegalMoves(capturesOnly: false, into: &moves)
            let sideIdx = board.side > 0 ? 0 : 1
            sortMoves(&moves, ttMove: ttMove, ply: ply, sideIdx: sideIdx)

            let mover = board.side
            var bestMove: Int32 = 0
            var bestScore = -ChessAI.mateScore - 500
            var legalCount = 0
            let origAlpha = alpha

            for m in moves {
                let u = board.makeMove(m)
                if board.isKingAttacked(side: mover) {
                    board.unmakeMove(m, u)
                    continue
                }
                legalCount += 1
                pathHashes.append(board.hash)

                let isCapture = ChessAI.moveCapturedAbs(m) != 0
                let isPromo = ChessAI.movePromo(m) != 0
                let givesCheck = board.isKingAttacked(side: board.side)

                var score: Int
                if legalCount == 1 {
                    score = -pvs(&board, depth: depth - 1, ply: ply + 1, alpha: -beta, beta: -alpha, allowNull: enableNullMove)
                } else {
                    // Late Move Reductions (LMR) for quiet late moves
                    var reduction = 0
                    if depth >= 3 && legalCount >= 4 && !inCheck && !givesCheck && !isCapture && !isPromo {
                        reduction = legalCount >= 10 ? 2 : 1
                        if isPV { reduction = max(0, reduction - 1) }
                    }

                    score = -pvs(&board, depth: depth - 1 - reduction, ply: ply + 1, alpha: -alpha - 1, beta: -alpha, allowNull: enableNullMove)
                    if reduction > 0 && score > alpha && !aborted {
                        score = -pvs(&board, depth: depth - 1, ply: ply + 1, alpha: -alpha - 1, beta: -alpha, allowNull: enableNullMove)
                    }
                    if score > alpha && score < beta && !aborted {
                        score = -pvs(&board, depth: depth - 1, ply: ply + 1, alpha: -beta, beta: -alpha, allowNull: enableNullMove)
                    }
                }

                pathHashes.removeLast()
                board.unmakeMove(m, u)

                if aborted { return 0 }

                if score > bestScore {
                    bestScore = score
                    bestMove = m
                }
                if score > alpha {
                    alpha = score
                }
                if alpha >= beta {
                    // Update killer & history heuristics on quiet beta cutoff
                    if !isCapture && !isPromo {
                        let kIdx = ply * 2
                        if killers[kIdx] != m {
                            killers[kIdx + 1] = killers[kIdx]
                            killers[kIdx] = m
                        }
                        let hIdx = sideIdx * 4096 + ChessAI.moveFrom(m) * 64 + ChessAI.moveTo(m)
                        let bonus = Int32(depth * depth)
                        history[hIdx] = min(100_000, history[hIdx] + bonus)
                    }
                    break
                }
            }

            if legalCount == 0 {
                return inCheck ? -(ChessAI.mateScore - ply) : 0
            }

            let flag: UInt8
            if bestScore <= origAlpha { flag = 3 } // upper bound
            else if bestScore >= beta { flag = 2 } // lower bound
            else { flag = 1 }                      // exact

            storeTT(key: board.hash, bestMove: bestMove, score: bestScore, depth: depth, flag: flag, ply: ply)
            return bestScore
        }

        private func quiescence(
            _ board: inout FastBoard,
            alpha initialAlpha: Int,
            beta: Int,
            ply: Int,
            qDepth: Int
        ) -> Int {
            nodes += 1
            if (nodes & 2047) == 0 && shouldStop() {
                aborted = true
                return 0
            }

            let standPat = Evaluator.evaluate(&board)
            if qDepth <= 0 || ply >= ChessAI.maxPly - 1 {
                return standPat
            }
            if standPat >= beta { return beta }

            var alpha = initialAlpha
            if standPat > alpha { alpha = standPat }

            // Delta pruning: if even capturing a queen can't improve alpha, stop early
            if standPat + 1050 < alpha {
                return alpha
            }

            var captures = [Int32]()
            captures.reserveCapacity(24)
            board.generatePseudoLegalMoves(capturesOnly: true, into: &captures)
            sortCaptures(&captures)

            let mover = board.side
            for m in captures {
                // Per-move delta pruning on non-promotions
                let capAbs = ChessAI.moveCapturedAbs(m)
                let promo = ChessAI.movePromo(m)
                if promo == 0 && standPat + Evaluator.mgPieceValue[capAbs] + 180 < alpha {
                    continue
                }

                let u = board.makeMove(m)
                if board.isKingAttacked(side: mover) {
                    board.unmakeMove(m, u)
                    continue
                }

                let score = -quiescence(&board, alpha: -beta, beta: -alpha, ply: ply + 1, qDepth: qDepth - 1)
                board.unmakeMove(m, u)

                if aborted { return 0 }
                if score >= beta { return beta }
                if score > alpha { alpha = score }
            }
            return alpha
        }

        @inline(__always)
        private func shouldStop() -> Bool {
            if nodes >= maxNodes { return true }
            return ProcessInfo.processInfo.systemUptime >= deadline
        }

        @inline(__always)
        private func isRepetition(_ hash: UInt64) -> Bool {
            var count = gameHistoryHashes[hash] ?? 0
            // Compare against prior positions in current search path (excluding current leaf)
            let limit = pathHashes.count - 1
            if limit > 0 {
                for i in stride(from: limit - 1, through: 0, by: -1) {
                    if pathHashes[i] == hash {
                        count += 1
                        if count >= 1 { return true }
                    }
                }
            }
            return count >= 2
        }

        @inline(__always)
        private func storeTT(key: UInt64, bestMove: Int32, score: Int, depth: Int, flag: UInt8, ply: Int) {
            let idx = Int(key & UInt64(ttMask))
            let existing = tt[idx]
            if existing.flag == 0 || existing.key != key || Int(existing.depth) <= depth || flag == 1 {
                let encoded = encodeTTScore(score, ply: ply)
                tt[idx] = TTEntry(
                    key: key,
                    bestMove: bestMove,
                    score: Int32(encoded),
                    depth: Int8(min(127, max(0, depth))),
                    flag: flag
                )
            }
        }

        @inline(__always)
        private func encodeTTScore(_ score: Int, ply: Int) -> Int {
            if score > ChessAI.mateThreshold { return score + ply }
            if score < -ChessAI.mateThreshold { return score - ply }
            return score
        }

        @inline(__always)
        private func decodeTTScore(_ score: Int, ply: Int) -> Int {
            if score > ChessAI.mateThreshold { return score - ply }
            if score < -ChessAI.mateThreshold { return score + ply }
            return score
        }

        private func sortMoves(_ moves: inout [Int32], ttMove: Int32, ply: Int, sideIdx: Int) {
            let k1 = ply < ChessAI.maxPly ? killers[ply * 2] : 0
            let k2 = ply < ChessAI.maxPly ? killers[ply * 2 + 1] : 0
            let sideOffset = sideIdx * 4096

            moves.sort { a, b in
                moveOrderScore(a, ttMove: ttMove, k1: k1, k2: k2, sideOffset: sideOffset)
                    > moveOrderScore(b, ttMove: ttMove, k1: k1, k2: k2, sideOffset: sideOffset)
            }
        }

        @inline(__always)
        private func moveOrderScore(_ m: Int32, ttMove: Int32, k1: Int32, k2: Int32, sideOffset: Int) -> Int {
            if m == ttMove { return 10_000_000 }
            let cap = ChessAI.moveCapturedAbs(m)
            let promo = ChessAI.movePromo(m)
            if cap != 0 {
                let moved = ChessAI.moveMovedAbs(m)
                // MVV-LVA: prioritize high-value victims taken by low-value attackers
                let mvvLva = cap * 100 - moved * 10
                return (cap >= moved ? 5_000_000 : 1_500_000) + mvvLva
            }
            if promo != 0 {
                return 4_000_000 + promo * 100
            }
            if m == k1 { return 3_000_000 }
            if m == k2 { return 2_900_000 }
            let flag = ChessAI.moveFlag(m)
            var score = Int(history[sideOffset + ChessAI.moveFrom(m) * 64 + ChessAI.moveTo(m)])
            if flag == ChessAI.flagCastleKS || flag == ChessAI.flagCastleQS {
                score += 5_000
            }
            return score
        }

        private func sortCaptures(_ moves: inout [Int32]) {
            moves.sort { a, b in
                let sa = ChessAI.moveCapturedAbs(a) * 100 - ChessAI.moveMovedAbs(a) * 10 + ChessAI.movePromo(a) * 80
                let sb = ChessAI.moveCapturedAbs(b) * 100 - ChessAI.moveMovedAbs(b) * 10 + ChessAI.movePromo(b) * 80
                return sa > sb
            }
        }
    }

    // MARK: - PeSTO Tapered Midgame / Endgame Positional Evaluator

    private enum Evaluator {
        // Index 0..6: none, P, N, B, R, Q, K
        static let mgPieceValue: [Int] = [0, 82, 337, 365, 477, 1025, 0]
        static let egPieceValue: [Int] = [0, 94, 281, 297, 512, 936, 0]
        static let phaseWeights: [Int] = [0, 0, 1, 1, 2, 4, 0]

        static let passedPawnMG: [Int] = [0, 5, 10, 20, 36, 62, 105, 0]
        static let passedPawnEG: [Int] = [0, 12, 22, 40, 72, 125, 195, 0]

        static func evaluate(_ board: inout FastBoard) -> Int {
            var mgScore = 0
            var egScore = 0
            var phase = 0

            var whiteBishops = 0
            var blackBishops = 0
            var whiteMaterial = 0
            var blackMaterial = 0

            // Track pawns per file (8 files) and highest/lowest pawn ranks for fast pawn structure
            var wpCount = (0, 0, 0, 0, 0, 0, 0, 0)
            var bpCount = (0, 0, 0, 0, 0, 0, 0, 0)
            var wpMaxRank = (0, 0, 0, 0, 0, 0, 0, 0)
            var bpMinRank = (7, 7, 7, 7, 7, 7, 7, 7)

            // Pass 1: Material, PeSTO PSTs, Phase, and Pawn File Maps
            for idx in 0..<64 {
                let p = board.sq[idx]
                if p == 0 { continue }
                let f = idx & 7
                let r = idx >> 3

                if p > 0 {
                    let kind = Int(p)
                    let pstIdx = (7 - r) * 8 + f
                    mgScore += mgPieceValue[kind] + mgPST(kind, pstIdx)
                    egScore += egPieceValue[kind] + egPST(kind, pstIdx)
                    phase += phaseWeights[kind]
                    whiteMaterial += egPieceValue[kind]
                    if kind == 3 { whiteBishops += 1 }
                    else if kind == 1 {
                        incTuple(&wpCount, f)
                        maxTuple(&wpMaxRank, f, r)
                    }
                } else {
                    let kind = Int(-p)
                    let pstIdx = r * 8 + f
                    mgScore -= mgPieceValue[kind] + mgPST(kind, pstIdx)
                    egScore -= egPieceValue[kind] + egPST(kind, pstIdx)
                    phase += phaseWeights[kind]
                    blackMaterial += egPieceValue[kind]
                    if kind == 3 { blackBishops += 1 }
                    else if kind == 1 {
                        incTuple(&bpCount, f)
                        minTuple(&bpMinRank, f, r)
                    }
                }
            }

            // Bishop pair bonus
            if whiteBishops >= 2 { mgScore += 32; egScore += 48 }
            if blackBishops >= 2 { mgScore -= 32; egScore -= 48 }

            // Pass 2: Pawn Structure, Rooks on Open Files/7th Rank, Knight Outposts, Mobility
            let wkF = board.whiteKingSq & 7
            let wkR = board.whiteKingSq >> 3
            let bkF = board.blackKingSq & 7
            let bkR = board.blackKingSq >> 3

            for idx in 0..<64 {
                let p = board.sq[idx]
                if p == 0 { continue }
                let f = idx & 7
                let r = idx >> 3

                if p == 1 { // White Pawn
                    let sameFile = getTuple(wpCount, f)
                    if sameFile > 1 { mgScore -= 12; egScore -= 18 }
                    let leftF = f > 0 ? getTuple(wpCount, f - 1) : 0
                    let rightF = f < 7 ? getTuple(wpCount, f + 1) : 0
                    if leftF == 0 && rightF == 0 { mgScore -= 14; egScore -= 18 }

                    // Passed pawn check
                    var passed = getTuple(bpCount, f) == 0 || getTuple(bpMinRank, f) <= r
                    if passed && f > 0 { passed = getTuple(bpCount, f - 1) == 0 || getTuple(bpMinRank, f - 1) <= r }
                    if passed && f < 7 { passed = getTuple(bpCount, f + 1) == 0 || getTuple(bpMinRank, f + 1) <= r }
                    if passed {
                        mgScore += passedPawnMG[r]
                        egScore += passedPawnEG[r]
                        // Protected passed pawn
                        if r > 1 && ((f > 0 && board.sq[(r - 1) * 8 + f - 1] == 1) || (f < 7 && board.sq[(r - 1) * 8 + f + 1] == 1)) {
                            mgScore += 10; egScore += 18
                        }
                        // Endgame king proximity to passed pawn
                        if r >= 4 {
                            let enemyDist = max(abs(bkF - f), abs(bkR - (r + 1)))
                            let ownDist = max(abs(wkF - f), abs(wkR - (r + 1)))
                            egScore += enemyDist * 6 - ownDist * 3
                        }
                    }
                } else if p == -1 { // Black Pawn
                    let sameFile = getTuple(bpCount, f)
                    if sameFile > 1 { mgScore += 12; egScore += 18 }
                    let leftF = f > 0 ? getTuple(bpCount, f - 1) : 0
                    let rightF = f < 7 ? getTuple(bpCount, f + 1) : 0
                    if leftF == 0 && rightF == 0 { mgScore += 14; egScore += 18 }

                    let relRank = 7 - r
                    var passed = getTuple(wpCount, f) == 0 || getTuple(wpMaxRank, f) >= r
                    if passed && f > 0 { passed = getTuple(wpCount, f - 1) == 0 || getTuple(wpMaxRank, f - 1) >= r }
                    if passed && f < 7 { passed = getTuple(wpCount, f + 1) == 0 || getTuple(wpMaxRank, f + 1) >= r }
                    if passed {
                        mgScore -= passedPawnMG[relRank]
                        egScore -= passedPawnEG[relRank]
                        if r < 6 && ((f > 0 && board.sq[(r + 1) * 8 + f - 1] == -1) || (f < 7 && board.sq[(r + 1) * 8 + f + 1] == -1)) {
                            mgScore -= 10; egScore -= 18
                        }
                        if relRank >= 4 {
                            let enemyDist = max(abs(wkF - f), abs(wkR - (r - 1)))
                            let ownDist = max(abs(bkF - f), abs(bkR - (r - 1)))
                            egScore -= enemyDist * 6 - ownDist * 3
                        }
                    }
                } else if p == 2 { // White Knight outpost & mobility
                    if r >= 3 && r <= 5 && ((f > 0 && board.sq[(r - 1) * 8 + f - 1] == 1) || (f < 7 && board.sq[(r - 1) * 8 + f + 1] == 1)) {
                        mgScore += 18; egScore += 12
                    }
                    let mob = knightMobility(board, f: f, r: r, isWhite: true)
                    mgScore += (mob - 4) * 4; egScore += (mob - 4) * 3
                } else if p == -2 { // Black Knight
                    if r >= 2 && r <= 4 && ((f > 0 && board.sq[(r + 1) * 8 + f - 1] == -1) || (f < 7 && board.sq[(r + 1) * 8 + f + 1] == -1)) {
                        mgScore -= 18; egScore -= 12
                    }
                    let mob = knightMobility(board, f: f, r: r, isWhite: false)
                    mgScore -= (mob - 4) * 4; egScore -= (mob - 4) * 3
                } else if p == 3 { // White Bishop mobility
                    let mob = slideMobility(board, f: f, r: r, dirs: FastBoard.diagDirs, isWhite: true)
                    mgScore += (mob - 6) * 4; egScore += (mob - 6) * 4
                } else if p == -3 { // Black Bishop mobility
                    let mob = slideMobility(board, f: f, r: r, dirs: FastBoard.diagDirs, isWhite: false)
                    mgScore -= (mob - 6) * 4; egScore -= (mob - 6) * 4
                } else if p == 4 { // White Rook
                    let ownP = getTuple(wpCount, f)
                    let enemyP = getTuple(bpCount, f)
                    if ownP == 0 {
                        if enemyP == 0 { mgScore += 24; egScore += 14 }
                        else { mgScore += 12; egScore += 8 }
                    }
                    if r == 6 { mgScore += 22; egScore += 34 }
                    let mob = slideMobility(board, f: f, r: r, dirs: FastBoard.orthoDirs, isWhite: true)
                    mgScore += (mob - 7) * 2; egScore += (mob - 7) * 3
                } else if p == -4 { // Black Rook
                    let ownP = getTuple(bpCount, f)
                    let enemyP = getTuple(wpCount, f)
                    if ownP == 0 {
                        if enemyP == 0 { mgScore -= 24; egScore -= 14 }
                        else { mgScore -= 12; egScore -= 8 }
                    }
                    if r == 1 { mgScore -= 22; egScore -= 34 }
                    let mob = slideMobility(board, f: f, r: r, dirs: FastBoard.orthoDirs, isWhite: false)
                    mgScore -= (mob - 7) * 2; egScore -= (mob - 7) * 3
                }
            }

            // King safety pawn shield in midgame
            mgScore += kingShieldBonus(board, kingF: wkF, kingR: wkR, isWhite: true)
            mgScore -= kingShieldBonus(board, kingF: bkF, kingR: bkR, isWhite: false)

            // Mop-up endgame evaluation when one side is clearly winning in low material
            let clampedPhase = min(24, phase)
            if clampedPhase <= 6 {
                if whiteMaterial >= blackMaterial + 300 {
                    let bkEdge = max(3 - bkF, bkF - 4) + max(3 - bkR, bkR - 4)
                    let kingDist = abs(wkF - bkF) + abs(wkR - bkR)
                    egScore += bkEdge * 14 + (14 - kingDist) * 6
                } else if blackMaterial >= whiteMaterial + 300 {
                    let wkEdge = max(3 - wkF, wkF - 4) + max(3 - wkR, wkR - 4)
                    let kingDist = abs(wkF - bkF) + abs(wkR - bkR)
                    egScore -= wkEdge * 14 + (14 - kingDist) * 6
                }
            }

            // Tapered blend between Midgame and Endgame
            let total = (mgScore * clampedPhase + egScore * (24 - clampedPhase)) / 24
            let tempo = 12
            return (board.side > 0 ? total : -total) + tempo
        }

        private static func kingShieldBonus(_ board: FastBoard, kingF: Int, kingR: Int, isWhite: Bool) -> Int {
            var bonus = 0
            if isWhite && kingR <= 1 && (kingF <= 2 || kingF >= 5) {
                let fMin = max(0, kingF - 1)
                let fMax = min(7, kingF + 1)
                for f in fMin...fMax {
                    if board.sq[8 + f] == 1 { bonus += 16 }
                    else if board.sq[16 + f] == 1 { bonus += 8 }
                    else { bonus -= 16 }
                }
            } else if !isWhite && kingR >= 6 && (kingF <= 2 || kingF >= 5) {
                let fMin = max(0, kingF - 1)
                let fMax = min(7, kingF + 1)
                for f in fMin...fMax {
                    if board.sq[48 + f] == -1 { bonus += 16 }
                    else if board.sq[40 + f] == -1 { bonus += 8 }
                    else { bonus -= 16 }
                }
            }
            return bonus
        }

        @inline(__always)
        private static func knightMobility(_ board: FastBoard, f: Int, r: Int, isWhite: Bool) -> Int {
            var count = 0
            for (df, dr) in FastBoard.knightSteps {
                let nf = f + df
                let nr = r + dr
                if nf >= 0 && nf < 8 && nr >= 0 && nr < 8 {
                    let t = board.sq[nr * 8 + nf]
                    if t == 0 || (isWhite ? t < 0 : t > 0) { count += 1 }
                }
            }
            return count
        }

        @inline(__always)
        private static func slideMobility(_ board: FastBoard, f: Int, r: Int, dirs: [(Int, Int)], isWhite: Bool) -> Int {
            var count = 0
            for (df, dr) in dirs {
                var nf = f + df
                var nr = r + dr
                while nf >= 0 && nf < 8 && nr >= 0 && nr < 8 {
                    let t = board.sq[nr * 8 + nf]
                    if t == 0 {
                        count += 1
                    } else {
                        if isWhite ? t < 0 : t > 0 { count += 1 }
                        break
                    }
                    nf += df
                    nr += dr
                }
            }
            return count
        }

        // Stack-allocated 8-int tuple helpers (zero heap allocations in evaluation hot loop)
        @inline(__always) private static func getTuple(_ t: (Int,Int,Int,Int,Int,Int,Int,Int), _ i: Int) -> Int {
            switch i { case 0: return t.0; case 1: return t.1; case 2: return t.2; case 3: return t.3; case 4: return t.4; case 5: return t.5; case 6: return t.6; default: return t.7 }
        }
        @inline(__always) private static func incTuple(_ t: inout (Int,Int,Int,Int,Int,Int,Int,Int), _ i: Int) {
            switch i { case 0: t.0 += 1; case 1: t.1 += 1; case 2: t.2 += 1; case 3: t.3 += 1; case 4: t.4 += 1; case 5: t.5 += 1; case 6: t.6 += 1; default: t.7 += 1 }
        }
        @inline(__always) private static func maxTuple(_ t: inout (Int,Int,Int,Int,Int,Int,Int,Int), _ i: Int, _ v: Int) {
            switch i { case 0: if v > t.0 { t.0 = v }; case 1: if v > t.1 { t.1 = v }; case 2: if v > t.2 { t.2 = v }; case 3: if v > t.3 { t.3 = v }; case 4: if v > t.4 { t.4 = v }; case 5: if v > t.5 { t.5 = v }; case 6: if v > t.6 { t.6 = v }; default: if v > t.7 { t.7 = v } }
        }
        @inline(__always) private static func minTuple(_ t: inout (Int,Int,Int,Int,Int,Int,Int,Int), _ i: Int, _ v: Int) {
            switch i { case 0: if v < t.0 { t.0 = v }; case 1: if v < t.1 { t.1 = v }; case 2: if v < t.2 { t.2 = v }; case 3: if v < t.3 { t.3 = v }; case 4: if v < t.4 { t.4 = v }; case 5: if v < t.5 { t.5 = v }; case 6: if v < t.6 { t.6 = v }; default: if v < t.7 { t.7 = v } }
        }

        // MARK: - PeSTO Midgame & Endgame Piece-Square Tables (Rank 8 -> Rank 1 from White's view)

        @inline(__always)
        private static func mgPST(_ kind: Int, _ idx: Int) -> Int {
            switch kind {
            case 1: return mgPawn[idx]
            case 2: return mgKnight[idx]
            case 3: return mgBishop[idx]
            case 4: return mgRook[idx]
            case 5: return mgQueen[idx]
            case 6: return mgKing[idx]
            default: return 0
            }
        }

        @inline(__always)
        private static func egPST(_ kind: Int, _ idx: Int) -> Int {
            switch kind {
            case 1: return egPawn[idx]
            case 2: return egKnight[idx]
            case 3: return egBishop[idx]
            case 4: return egRook[idx]
            case 5: return egQueen[idx]
            case 6: return egKing[idx]
            default: return 0
            }
        }

        private static let mgPawn: [Int] = [
              0,   0,   0,   0,   0,   0,   0,   0,
             98, 134,  61,  95,  68, 126,  34, -11,
             -6,   7,  26,  31,  65,  56,  25, -20,
            -14,  13,   6,  21,  23,  12,  17, -23,
            -27,  -2,  -5,  12,  17,   6,  10, -25,
            -26,  -4,  -4, -10,   3,   3,  33, -12,
            -35,  -1, -20, -23, -15,  24,  38, -22,
              0,   0,   0,   0,   0,   0,   0,   0
        ]

        private static let egPawn: [Int] = [
              0,   0,   0,   0,   0,   0,   0,   0,
            178, 173, 158, 134, 147, 132, 165, 187,
             94, 100,  85,  67,  56,  53,  82,  84,
             32,  24,  13,   5,  -2,   4,  17,  17,
             13,   9,  -3,  -7,  -7,  -8,   3,  -1,
              4,   7,  -6,   1,   0,  -5,  -1,  -8,
             13,   8,   8,  10,  13,   0,   2,  -7,
              0,   0,   0,   0,   0,   0,   0,   0
        ]

        private static let mgKnight: [Int] = [
           -167, -89, -34, -49,  61, -97, -15,-107,
            -73, -41,  72,  36,  23,  62,   7, -17,
            -47,  60,  37,  65,  84, 129,  73,  44,
             -9,  17,  19,  53,  37,  69,  18,  22,
            -13,   4,  16,  13,  28,  19,  21,  -8,
            -23,  -9,  12,  10,  19,  17,  25, -16,
            -29, -53, -12,  -3,  -1,  18, -14, -19,
           -105, -21, -58, -33, -17, -28, -19, -23
        ]

        private static let egKnight: [Int] = [
            -58, -38, -13, -28, -31, -27, -63, -99,
            -25,  -8, -25,  -2,  -9, -25, -24, -52,
            -24, -20,  10,   9,  -1,  -9, -19, -41,
            -17,   3,  22,  22,  22,  11,   8, -18,
            -18,  -6,  16,  25,  16,  17,   4, -18,
            -23,  -3,  -1,  15,  10,  -3, -20, -22,
            -42, -20, -10,  -5,  -2, -20, -23, -44,
            -29, -51, -23, -15, -22, -18, -50, -64
        ]

        private static let mgBishop: [Int] = [
            -29,   4, -82, -37, -25, -42,   7,  -8,
            -26,  16, -18, -13,  30,  59,  18, -47,
            -16,  37,  43,  40,  35,  50,  37,  -2,
             -4,   5,  19,  50,  37,  37,   7,  -2,
             -6,  13,  13,  26,  34,  12,  10,   4,
              0,  15,  15,  15,  14,  27,  18,  10,
              4,  15,  16,   0,   7,  21,  33,   1,
            -33,  -3, -14, -21, -13, -12, -39, -21
        ]

        private static let egBishop: [Int] = [
            -14, -21, -11,  -8,  -7,  -9, -17, -24,
             -8,  -4,   7, -12,  -3, -13,  -4, -14,
              2,  -8,   0,  -1,  -2,   6,   0,   4,
             -3,   9,  12,   9,  14,  10,   3,   2,
             -6,   3,  13,  19,   7,  10,  -3,  -9,
            -12,  -3,   8,  10,  13,   3,  -7, -15,
            -14, -18,  -7,  -1,   4,  -9, -15, -27,
            -23,  -9, -23,  -5,  -9, -16,  -5, -17
        ]

        private static let mgRook: [Int] = [
             32,  42,  32,  51,  63,   9,  31,  43,
             27,  32,  58,  62,  80,  67,  26,  44,
             -5,  19,  26,  36,  17,  45,  61,  16,
            -24, -11,   7,  26,  24,  35,  -8, -20,
            -36, -26, -12,  -1,   9,  -7,   6, -23,
            -45, -25, -16, -17,   3,   0,  -5, -33,
            -44, -16, -20,  -9,  -1,  11,  -6, -71,
            -19, -13,   1,  17,  16,   7, -37, -26
        ]

        private static let egRook: [Int] = [
             13,  10,  18,  15,  12,  12,   8,   5,
             11,  13,  13,  11,  -3,   3,   8,   3,
              7,   7,   7,   5,   4,  -3,  -5,  -3,
              4,   3,  13,   1,   2,   1,  -1,   2,
              3,   5,   8,   4,  -5,  -6,  -8, -11,
             -4,   0,  -5,  -1,  -7, -12,  -8, -16,
             -6,  -6,   0,   2,  -9,  -9, -11,  -3,
             -9,   2,   3,  -1,  -5, -13,   4, -20
        ]

        private static let mgQueen: [Int] = [
            -28,   0,  29,  12,  59,  44,  43,  45,
            -24, -39,  -5,   1, -16,  57,  28,  54,
            -13, -17,   7,   8,  29,  56,  47,  57,
            -27, -27, -16, -16,  -1,  17,  -2,   1,
             -9, -26,  -9, -10,  -2,  -4,   3,  -3,
            -14,   2, -11,  -2,  -5,   2,  14,   5,
            -35,  -8,  11,   2,   8,  15,  -3,   1,
             -1, -18,  -9,  10, -15, -25, -31, -50
        ]

        private static let egQueen: [Int] = [
             -9,  22,  22,  27,  27,  19,  10,  20,
            -17,  20,  32,  41,  58,  25,  30,   0,
            -20,   6,   9,  49,  47,  35,  19,   9,
              3,  22,  24,  45,  57,  40,  57,  36,
            -18,  28,  19,  47,  31,  34,  39,  23,
            -16, -27,  15,   6,   9,  17,  10,   5,
            -22, -23, -30, -16, -16, -23, -36, -32,
            -33, -28, -22, -43,  -5, -32, -20, -41
        ]

        private static let mgKing: [Int] = [
            -65,  23,  16, -15, -56, -34,   2,  13,
             29,  -1, -20,  -7,  -8,  -4, -38, -29,
             -9,  24,   2, -16, -20,   6,  22, -22,
            -17, -20, -12, -27, -30, -25, -14, -36,
            -49,  -1, -27, -39, -46, -44, -33, -51,
            -14, -14, -22, -46, -44, -30, -15, -27,
              1,   7,  -8, -64, -43, -16,   9,   8,
            -15,  36,  12, -54,   8, -28,  24,  14
        ]

        private static let egKing: [Int] = [
            -74, -35, -18, -18, -11,  15,   4, -17,
            -12,  17,  14,  17,  17,  38,  23,  11,
             10,  17,  23,  15,  20,  45,  44,  13,
             -8,  22,  24,  27,  26,  33,  26,   3,
            -18,  -4,  21,  24,  27,  23,   9, -11,
            -19,  -3,  11,  21,  23,  16,   7,  -9,
            -27, -11,   4,  13,  14,   4,  -5, -17,
            -53, -34, -21, -11, -28, -14, -24, -43
        ]
    }
}
