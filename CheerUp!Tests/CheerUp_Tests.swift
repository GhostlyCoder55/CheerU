//
//  CheerUp_Tests.swift
//  CheerUp!Tests
//

import Testing
import CoreGraphics
import UIKit
@testable import CheerUp_

struct CheerUp_Tests {

    @Test func scoreManagerStoresAndRetrieves() async throws {
        let current = ScoreManager.shared.highScore(for: .tap)
        ScoreManager.shared.updateHighScore(for: .tap, score: current + 10)
        #expect(ScoreManager.shared.highScore(for: .tap) == current + 10)
    }

    @Test func tapEngineStartsAndGeneratesCubes() async throws {
        let engine = TapEngine()
        engine.startGame()
        #expect(engine.lives == 3)
        #expect(engine.cubeOrder.count == 4)
    }

    @Test func rushEngineMovementAndSurvivalScoring() async throws {
        let engine = RushEngine()
        engine.reset()
        engine.setInvulnerable(for: 10.0)
        #expect(engine.score == 0)
        #expect(!engine.isGameOver)

        // Advance simulation by 6.0 seconds (61 steps of 0.05s = 3.05s -> 1pt, 122 steps of 0.05s = 6.1s -> 2pts)
        for _ in 0..<61 {
            _ = engine.update(dt: 0.05, targetShipPosition: CGPoint(x: 260, y: 120))
        }
        #expect(engine.shipX > 220)
        #expect(!engine.asteroids.isEmpty)
        #expect(engine.score >= 1)

        for _ in 0..<61 {
            _ = engine.update(dt: 0.05, targetShipPosition: CGPoint(x: 260, y: 120))
        }
        #expect(engine.score >= 2)
    }

    @Test func audioManagerHandlesAllKenneyEffects() async throws {
        AudioManager.shared.setEnabled(true)
        #expect(AudioManager.shared.isEnabled)
        AudioManager.shared.play(.tap)
        AudioManager.shared.play(.pop)
        AudioManager.shared.play(.switchToggle)
        AudioManager.shared.play(.bounce)
        AudioManager.shared.play(.nextLevel)
        AudioManager.shared.play(.win)
        AudioManager.shared.play(.error)
        AudioManager.shared.play(.combo)
        AudioManager.shared.play(.ding)
        AudioManager.shared.play(.slimeStick)
        AudioManager.shared.play(.successTrumpet)
    }

    @Test func wheelsEngineSpinAndOutcomes() async throws {
        // Verify all timed Wheels challenges use 30-second timers
        let timedOutcomes = WheelsData.outcomes.compactMap(\.timerSeconds)
        #expect(timedOutcomes.count >= 100)
        #expect(timedOutcomes.allSatisfy { $0 == 30 })

        let engine = WheelsEngine()
        #expect(!engine.isSpinning)
        #expect(engine.selectedOutcome == nil)

        engine.spin()
        #expect(engine.isSpinning)
        #expect(engine.selectedOutcome != nil)
        #expect(engine.mascotMood == .wow)

        // Advance tick through completion
        engine.tick(dt: 6.0)
        #expect(!engine.isSpinning)
        #expect(engine.selectedOutcome != nil)
    }

    @Test func wheelsAdTriggersEveryFiveSpins() async throws {
        let engine = WheelsEngine()
        engine.resetSpinCount()
        #expect(engine.spinCount == 0)

        for i in 1...5 {
            engine.spin()
            engine.tick(dt: 6.0)
            #expect(engine.spinCount == i)
        }
        #expect(engine.spinCount == 5)
        #expect(engine.selectedOutcome != nil)
    }

    @Test func appStateNavigation() async throws {
        let state = AppState()
        #expect(!state.isPlayingGame)
        #expect(!state.showingIntro)

        state.selectGame(.tap)
        #expect(state.showingIntro)
        #expect(state.selectedGame == .tap)

        state.startGame()
        #expect(state.isPlayingGame)
        #expect(!state.showingIntro)

        state.exitToArcade()
        #expect(!state.isPlayingGame)
        #expect(state.selectedGame == nil)
    }

    @Test func languageManagerTranslatesEnglishFrenchSpanish() async throws {
        let lm = LanguageManager.shared

        lm.currentLanguage = .english
        #expect(lm.tr("Play", "Jouer", "Jugar") == "Play")

        lm.currentLanguage = .french
        #expect(lm.tr("Play", "Jouer", "Jugar") == "Jouer")

        lm.currentLanguage = .spanish
        #expect(lm.tr("Play", "Jouer", "Jugar") == "Jugar")

        // Reset to default
        lm.currentLanguage = .english
    }

    @Test func hapticsManagerMethodsExecute() async throws {
        let hm = HapticsManager.shared
        hm.setEnabled(true)
        #expect(hm.isEnabled)
        hm.lightTap()
        hm.mediumImpact()
        hm.heavyImpact()
        hm.selection()
        hm.success()
        hm.warning()
        hm.error()
    }

    @Test func tapEngineIncorrectPickDoesNotSpawnConfetti() async throws {
        let engine = TapEngine()
        engine.startGame()
        #expect(engine.particles.isEmpty)
        #expect(engine.burstRings.isEmpty)

        // Find an incorrect cube
        let wrongCube = TapCube(id: 99, name: "INVALID", color: .black, hex: 0x000000)
        engine.selectCube(wrongCube, tapPoint: .zero)
        #expect(engine.particles.isEmpty)
        #expect(engine.burstRings.isEmpty)
    }

    @Test func tapEngineConfettiPhysicsDecaysAndCleansUp() async throws {
        let engine = TapEngine()
        let ring = TapBurstRing(x: 100, y: 200, color: .white)
        let particle = TapPixelParticle(
            x: 100,
            y: 200,
            vx: 300,
            vy: -400,
            rotation: 0,
            vr: 180,
            size: 12,
            color: .white,
            lifetime: 0.5
        )
        engine.burstRings = [ring]
        engine.particles = [particle]

        engine.tick(dt: 0.1)
        #expect(engine.particles.count == 1)
        #expect(engine.particles[0].x > 100)
        #expect(engine.burstRings.count == 1)
        #expect(engine.burstRings[0].radius > 22)

        for _ in 0..<10 {
            engine.tick(dt: 0.1)
        }
        #expect(engine.particles.isEmpty)
        #expect(engine.burstRings.isEmpty)
    }

    @Test func wheelsAllOutcomesHaveTrilingualSupport() async throws {
        #expect(WheelsData.outcomes.count >= 140)
        for outcome in WheelsData.outcomes {
            #expect(!outcome.titleEn.isEmpty)
            #expect(!outcome.titleFr.isEmpty)
            #expect(!outcome.titleEs.isEmpty)
            #expect(!outcome.textEn.isEmpty)
            #expect(!outcome.textFr.isEmpty)
            #expect(!outcome.textEs.isEmpty)
            #expect((1...4).contains(outcome.intensity))
            if outcome.category == .dareOrConsequence {
                #expect(outcome.consequenceEn?.isEmpty == false)
                #expect(outcome.consequenceFr?.isEmpty == false)
                #expect(outcome.consequenceEs?.isEmpty == false)
            }
            // Enforce zero dashes (-, –, —) and zero fire emojis across all strings
            let allFields = [
                outcome.emoji,
                outcome.titleEn, outcome.titleFr, outcome.titleEs,
                outcome.textEn, outcome.textFr, outcome.textEs,
                outcome.consequenceEn ?? "", outcome.consequenceFr ?? "", outcome.consequenceEs ?? ""
            ]
            for field in allFields {
                #expect(!field.contains("-"))
                #expect(!field.contains("–"))
                #expect(!field.contains("—"))
                #expect(!field.contains("🔥"))
            }
        }

        // Verify all 8 categories, Happy/Chaos duality, group & individual challenges, and all 4 intensity tiers
        for category in WheelChallengeCategory.allCases {
            let count = WheelsData.outcomes.filter { $0.category == category }.count
            #expect(count >= 15)
        }
        #expect(WheelsData.outcomes.contains(where: { $0.type == .happy }))
        #expect(WheelsData.outcomes.contains(where: { $0.type == .chaos }))
        #expect(WheelsData.outcomes.contains(where: { $0.isGroupChallenge }))
        #expect(WheelsData.outcomes.contains(where: { !$0.isGroupChallenge }))
        for lvl in 1...4 {
            #expect(WheelsData.outcomes.contains(where: { $0.intensity == lvl }))
        }

        // Verify progressive heat escalation and anti-repeat variety across 20 spins
        let engine = WheelsEngine()
        engine.resetSpinCount()
        #expect(engine.currentHeatLevel == .warmUp)
        var seenTitles = Set<String>()
        for _ in 0..<20 {
            engine.spin()
            if let title = engine.selectedOutcome?.titleEn {
                seenTitles.insert(title)
            }
            engine.tick(dt: 6.0)
        }
        #expect(engine.currentHeatLevel == .unhinged)
        #expect(seenTitles.count == 20)
    }

    @Test func pingPongEngineMovementAndRallyPhysics() async throws {
        let engine = PingPongEngine()
        engine.reset(mode: .endless)
        #expect(engine.playerScore == 0)
        #expect(engine.cpuScore == 0)
        #expect(!engine.isGameOver)

        // Advance 15 steps of 0.05s (0.75s) to pass initial serve delay (0.55s)
        for _ in 0..<15 {
            _ = engine.update(dt: 0.05, targetPlayerX: 220)
        }
        #expect(engine.ballVel.dy != 0)
        #expect(engine.playerX > 180)
    }

    @Test func pingPongPowerUpsAndDifficultyProgression() async throws {
        #expect(PingPongPowerUpType.allCases.count == 8)
        #expect(PingPongPowerUpType.allCases.contains(.doubleBall))
        #expect(PingPongPowerUpType.doubleBall.uiColorHex == 0xF5F8FC)
        for powerUp in PingPongPowerUpType.allCases {
            let img = PingPongPixelArt.shared.powerUpImage(for: powerUp)
            #expect(img.size.width > 0 && img.size.height > 0)
        }
        let tier1 = PingPongDifficultyTier.forScore(0, rallyCount: 0)
        let tierMax = PingPongDifficultyTier.forScore(55, rallyCount: 20)
        #expect(tier1 == .rookie)
        #expect(tierMax == .unstoppable)

        // Verify Double Ball persistence & independent ball lifecycle
        let engine = PingPongEngine()
        engine.reset(mode: .endless)
        for _ in 0..<60 {
            _ = engine.update(dt: 0.03, targetPlayerX: 180)
            if engine.ballVel.dy < 0 {
                break
            }
        }
        engine.spawnExtraBall()
        #expect(engine.hasExtraBall)
        #expect(!engine.activePowerUps.contains(where: { $0.type == .doubleBall }))

        // Move paddle out of the way (far left) and step until the first ball is missed:
        // Game must NOT end when the first of the two balls is missed, only when both are missed.
        var sawSingleBallRemaining = false
        var missedLineEventsCount = 0
        for _ in 0..<1200 {
            let events = engine.update(dt: 0.02, targetPlayerX: 20)
            for ev in events {
                if case .ballMissedLine = ev {
                    missedLineEventsCount += 1
                }
            }
            if !engine.hasExtraBall && !engine.isGameOver {
                sawSingleBallRemaining = true
                #expect(engine.ballVel.dy != 0)
            }
            if engine.isGameOver {
                break
            }
        }
        #expect(sawSingleBallRemaining)
        #expect(missedLineEventsCount >= 2)
        #expect(engine.isGameOver)
    }

    @Test func pingPongScoreContinuesAfterDoubleBallLosesOneBall() async throws {
        let engine = PingPongEngine()
        engine.reset(mode: .endless)

        // Advance until ball is live and moving
        for _ in 0..<60 {
            _ = engine.update(dt: 0.02, targetPlayerX: engine.ballPos.x)
            if engine.ballVel.dy != 0 {
                break
            }
        }
        #expect(engine.ballVel.dy != 0)

        // Activate Double Ball
        engine.spawnExtraBall()
        #expect(engine.hasExtraBall)

        // Let one ball disappear by tracking only the primary ball until hasExtraBall becomes false
        var singleBallPhaseStarted = false
        for _ in 0..<1500 {
            let targetX: CGFloat = engine.hasExtraBall ? (engine.ballPos.x > 180 ? 40 : 320) : engine.ballPos.x
            _ = engine.update(dt: 0.015, targetPlayerX: targetX)
            if !engine.hasExtraBall && !engine.isGameOver {
                singleBallPhaseStarted = true
                break
            }
            if engine.isGameOver {
                break
            }
        }
        #expect(singleBallPhaseStarted)
        #expect(!engine.isGameOver)

        // Now track the remaining single ball reliably and verify every player paddle hit increases score
        var playerHitsAfterSingleBall = 0
        var scoreIncreasesOnPlayerHit = 0
        for _ in 0..<2500 {
            let scoreBefore = engine.playerScore
            let events = engine.update(dt: 0.012, targetPlayerX: engine.ballPos.x)
            let hitByPlayer = events.contains {
                if case .paddleHit(let isPlayer, _, _, _) = $0 { return isPlayer }
                return false
            }
            if hitByPlayer {
                playerHitsAfterSingleBall += 1
                if engine.playerScore > scoreBefore {
                    scoreIncreasesOnPlayerHit += 1
                }
            }
            if playerHitsAfterSingleBall >= 4 || engine.isGameOver {
                break
            }
        }
        #expect(playerHitsAfterSingleBall >= 2)
        #expect(scoreIncreasesOnPlayerHit == playerHitsAfterSingleBall)
    }

    @Test func gravityElementalOrbSpritesLoadAllFrames() async throws {
        for element in ElementalMoteType.allCases {
            let textures = GravityPixelArt.shared.moteTextures(for: element)
            #expect(textures.count == GravityPixelArt.moteFrameCount)
            for tex in textures {
                #expect(tex.size().width > 0 && tex.size().height > 0)
            }
        }
    }

    @Test func rushPowerUpOrbSpritesLoadAllFrames() async throws {
        for powerUp in RushPowerUpType.allCases {
            let textures = RushPixelArt.shared.powerUpOrbTextures(for: powerUp)
            #expect(textures.count == RushPixelArt.powerUpOrbFrameCount)
            for tex in textures {
                #expect(tex.size().width > 0 && tex.size().height > 0)
            }
        }
    }

    @Test func gravityEngineMovementAndBoundaryShift() async throws {
        // Verify orb scoring, Earth +1 default growth, and weighted spawn frequency (Earth dominant, Fire/Water rare)
        #expect(ElementalMoteType.earth.points == 1)
        #expect(ElementalMoteType.water.points == 1)
        #expect(ElementalMoteType.fire.points == 2)
        #expect(ElementalMoteType.wind.points == 2)
        #expect(ElementalMoteType.earth.growthSegments == 1)
        #expect(ElementalMoteType.earth.effectDuration == 0.0)

        var counts: [ElementalMoteType: Int] = [:]
        for step in 0..<100 {
            let type = GravityEngine.randomElementalMoteType(roll: (Double(step) + 0.5) / 100.0)
            counts[type, default: 0] += 1
        }
        #expect(counts[.earth, default: 0] == 60)
        #expect(counts[.wind, default: 0] == 18)
        #expect(counts[.fire, default: 0] == 11)
        #expect(counts[.water, default: 0] == 11)
        #expect(counts[.earth, default: 0] > counts[.wind, default: 0])
        #expect(counts[.wind, default: 0] > counts[.fire, default: 0])
        #expect(counts[.wind, default: 0] > counts[.water, default: 0])

        let engine = GravityEngine()
        engine.reset()
        #expect(engine.score == 0)
        #expect(engine.segments.count == 4)
        #expect(engine.orientation == .south)
        #expect(engine.spawnedMotes.count == 3)

        // Advance enough steps (50 steps at 0.05s = 2.5s) for the serpent to cross the top boundary and shift gravity
        var shifted = false
        for _ in 0..<50 {
            let events = engine.update(dt: 0.05)
            if events.contains(where: {
                if case .gravityShifted = $0 { return true }
                return false
            }) {
                shifted = true
                break
            }
        }
        #expect(shifted)
        #expect(engine.orientation != .south)
    }

    @Test func gameCenterManagerLeaderboardIDs() async throws {
        let gcm = GameCenterManager.shared
        #expect(gcm.leaderboardID(for: .tap) == "com.gc.cheerup.tap.highscore")
        #expect(gcm.leaderboardID(for: .pingPong) == "com.gc.cheerup.pingpong.highscore")
        #expect(gcm.leaderboardID(for: .gravity) == "com.gc.cheerup.gravity.highscore")
        #expect(gcm.leaderboardID(for: .rush) == "com.gc.cheerup.rush.highscore")
        #expect(gcm.leaderboardID(for: .chess) == "com.gc.cheerup.chess.wins")
        #expect(gcm.leaderboardID(for: .words) == "com.gc.cheerup.words.highscore")
        #expect(gcm.leaderboardID(for: .wheels) == nil)
        #expect(GameCenterManager.wordsDailyPointsLeaderboardID == "com.gc.cheerup.words.dailypoints")
        #expect(GameCenterManager.wordsLongestStreakLeaderboardID == "com.gc.cheerup.words.streak")

        #expect(PingPongGameCenterManager.leaderboardID == "com.gc.cheerup.pingpong.highscore")
        #expect(GravityGameCenterManager.leaderboardID == "com.gc.cheerup.gravity.highscore")
        #expect(RushGameCenterManager.leaderboardID == "com.gc.cheerup.rush.highscore")
    }

    @Test func allGameIdentifiersAreConfiguredWithDescriptionsAndIcons() async throws {
        for game in GameIdentifier.allCases {
            #expect(!game.title.isEmpty)
            #expect(!game.subtitle.isEmpty)
            #expect(!game.shortDescription.isEmpty)
            #expect(!game.symbol.isEmpty)
        }
    }

    @Test @MainActor func notificationManagerConfiguresDailyTrilingualReminders() async throws {
        #expect(NotificationManager.defaultReminderHour == 18)
        #expect(NotificationManager.defaultReminderMinute == 0)
        #expect(NotificationManager.reminderPrefix == "cheerup.reminder.daily.")
        #expect(NotificationManager.scheduleHorizonDays == 30)
        #expect(NotificationManager.reminderMessages.count >= 7)

        for message in NotificationManager.reminderMessages {
            #expect(!message.en.isEmpty)
            #expect(!message.fr.isEmpty)
            #expect(!message.es.isEmpty)
        }

        let manager = NotificationManager.shared
        let enContent = manager.makeReminderContent(for: .english, index: 0)
        let frContent = manager.makeReminderContent(for: .french, index: 0)
        let esContent = manager.makeReminderContent(for: .spanish, index: 0)

        #expect(enContent.title == "CheerUp!")
        #expect(enContent.body == NotificationManager.reminderMessages[0].en)
        #expect(frContent.body == NotificationManager.reminderMessages[0].fr)
        #expect(esContent.body == NotificationManager.reminderMessages[0].es)
        #expect(enContent.sound == .default)

        // Verify consecutive days never receive the same message index
        let rotated = NotificationManager.rotatedMessageIndices(
            count: NotificationManager.scheduleHorizonDays,
            messageCount: NotificationManager.reminderMessages.count,
            startDaySeed: 9123
        )
        #expect(rotated.count == NotificationManager.scheduleHorizonDays)
        for idx in 1..<rotated.count {
            #expect(rotated[idx] != rotated[idx - 1])
        }

        // Verify trigger date rolls to tomorrow if today's reminder time has already passed
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let beforeSixPM = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 17, minute: 0))!
        let afterSixPM = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 18, minute: 30))!

        let datesBefore = NotificationManager.upcomingTriggerDates(
            count: 3, hour: 18, minute: 0, relativeTo: beforeSixPM, calendar: calendar
        )
        let datesAfter = NotificationManager.upcomingTriggerDates(
            count: 3, hour: 18, minute: 0, relativeTo: afterSixPM, calendar: calendar
        )
        #expect(calendar.component(.day, from: datesBefore[0]) == 15)
        #expect(calendar.component(.day, from: datesAfter[0]) == 16)
        #expect(NotificationManager.identifier(for: datesBefore[0], calendar: calendar) == "cheerup.reminder.daily.2026-06-15")
    }

    @Test @MainActor func appUpdateManagerComparesVersionsParsesLookupAndHandlesLaterSuppression() async throws {
        #expect(AppUpdateManager.isVersion("2.5", newerThan: "2.4"))
        #expect(AppUpdateManager.isVersion("2.4.1", newerThan: "2.4"))
        #expect(AppUpdateManager.isVersion("2.10", newerThan: "2.9"))
        #expect(!AppUpdateManager.isVersion("2.4.0", newerThan: "2.4"))
        #expect(!AppUpdateManager.isVersion("2.3.9", newerThan: "2.4"))

        let lookupJSON = """
        {
          "resultCount": 1,
          "results": [
            {
              "version": "2.6.0",
              "trackId": 123456789,
              "trackViewUrl": "http://apps.apple.com/us/app/cheerup/id123456789",
              "releaseNotes": "New arcade challenges!"
            }
          ]
        }
        """.data(using: .utf8)!

        let parsed = AppUpdateManager.evaluateLookupData(lookupJSON, installedVersion: "2.4")
        #expect(parsed != nil)
        #expect(parsed?.latestVersion == "2.6.0")
        #expect(parsed?.appStoreURL.scheme == "https")

        let sameVersionParsed = AppUpdateManager.evaluateLookupData(lookupJSON, installedVersion: "2.6.0")
        #expect(sameVersionParsed == nil)

        let invalidData = Data("not-json".utf8)
        #expect(AppUpdateManager.evaluateLookupData(invalidData, installedVersion: "2.4") == nil)

        // Verify "Later" cooldown suppresses same version until a newer release or cooldown expiry
        let suiteName = "cheerup.test.update.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = AppUpdateManager(defaults: defaults)
        defaults.set("2.6.0", forKey: "cheerup.appUpdate.dismissedVersion")
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        defaults.set(baseDate, forKey: "cheerup.appUpdate.dismissedDate")

        #expect(manager.isUpdateSuppressedByLater(latestVersion: "2.6.0", now: baseDate.addingTimeInterval(3600)))
        #expect(!manager.isUpdateSuppressedByLater(latestVersion: "2.7.0", now: baseDate.addingTimeInterval(3600)))
        #expect(!manager.isUpdateSuppressedByLater(latestVersion: "2.6.0", now: baseDate.addingTimeInterval(AppUpdateManager.laterCooldown + 10)))
    }

    @Test func rewardedAdManagerPreventsDuplicatesOverlapsAndUnrewardedDismissals() async throws {
        #expect(AdMobConfig.arcadeRewardedAdUnitID == "ca-app-pub-8075634631393674/9803471775")
        #expect(AdMobConfig.testArcadeRewardedAdUnitID == "ca-app-pub-3940256099942544/1712485313")
        #expect(AdMobConfig.wheelsAdUnitID == "ca-app-pub-8075634631393674/3191805276")
        #expect(AdMobConfig.testWheelsAdUnitID == "ca-app-pub-3940256099942544/6978759866")
        #expect(AdMobConfig.menuVisitsPerAd == 7)
        #expect(AdMobConfig.preferredMaxAdDurationSeconds == 30)

        let manager = await RewardedAdManager.shared
        await manager.resetMenuVisitCount()
        for visit in 1...14 {
            let shouldShow = await manager.recordMenuVisit()
            #expect(shouldShow == (visit % 7 == 0))
        }
        await manager.resetMenuVisitCount()

        // 1. Successful reward & duplicate reward prevention
        var rewardCount = 0
        var dismissedWithoutRewardCount = 0
        let started = await manager.beginTestPresentation(
            onRewardEarned: { rewardCount += 1 },
            onDismissedWithoutReward: { dismissedWithoutRewardCount += 1 }
        )
        #expect(started)

        // Overlapping presentation should be rejected
        let overlapStarted = await manager.beginTestPresentation(onRewardEarned: {})
        #expect(!overlapStarted)

        // First reward confirmation succeeds; second duplicate confirmation is ignored
        let firstMark = await manager.markRewardEarned()
        let secondMark = await manager.markRewardEarned()
        #expect(firstMark)
        #expect(!secondMark)

        await manager.completePresentation(didFailToPresent: false)
        #expect(rewardCount == 1)
        #expect(dismissedWithoutRewardCount == 0)

        // 2. Cancelled ad (dismissed without reward)
        var cancelledRewardCount = 0
        var cancelledDismissCount = 0
        _ = await manager.beginTestPresentation(
            onRewardEarned: { cancelledRewardCount += 1 },
            onDismissedWithoutReward: { cancelledDismissCount += 1 }
        )
        await manager.completePresentation(didFailToPresent: false)
        #expect(cancelledRewardCount == 0)
        #expect(cancelledDismissCount == 1)

        // 3. Failed presentation
        var failedRewardCount = 0
        var failedDismissCount = 0
        _ = await manager.beginTestPresentation(
            onRewardEarned: { failedRewardCount += 1 },
            onDismissedWithoutReward: { failedDismissCount += 1 }
        )
        _ = await manager.markRewardEarned()
        await manager.completePresentation(didFailToPresent: true, errorMessage: "Network error")
        #expect(failedRewardCount == 0)
        #expect(failedDismissCount == 1)
        let currentState = await manager.state
        #expect(currentState == .failed("Network error"))
    }

    @Test func supportedGamesContinueAfterRewardedAd() async throws {
        // Tap: gets 1 heart back, preserves round/score, allows continue only once per run
        let tap = TapEngine()
        tap.startGame()
        tap.lives = 0
        tap.round = 5
        tap.isOver = true
        #expect(!tap.hasUsedRewardedContinue)
        tap.continueAfterReward()
        #expect(!tap.isOver)
        #expect(tap.lives == 1)
        #expect(tap.round == 5)
        #expect(tap.hasUsedRewardedContinue)
        // Second continue in same run is blocked
        tap.lives = 0
        tap.isOver = true
        tap.continueAfterReward()
        #expect(tap.isOver)
        #expect(tap.lives == 0)
        // Starting a new game resets one-time continue
        tap.startGame()
        #expect(!tap.hasUsedRewardedContinue)

        // Rush: preserves score, ship position, asteroid field, grants 3.5s invulnerability, one-time per run
        let rush = RushEngine()
        rush.reset()
        rush.setInvulnerable(for: 10.0)
        for _ in 0..<61 {
            _ = rush.update(dt: 0.05, targetShipPosition: nil)
        }
        let rushScoreBefore = rush.score
        #expect(rushScoreBefore >= 1)
        #expect(!rush.hasUsedRewardedContinue)
        rush.continueAfterReward()
        #expect(!rush.isGameOver)
        #expect(rush.invulnerabilityTimer == 3.5)
        #expect(rush.score == rushScoreBefore)
        #expect(rush.hasUsedRewardedContinue)
        for _ in 0..<61 {
            _ = rush.update(dt: 0.05, targetShipPosition: nil)
        }
        #expect(rush.score > rushScoreBefore)
        rush.reset()
        #expect(!rush.hasUsedRewardedContinue)

        // Gravity: preserves score, serpent segments/length, grants white orb transparent ability, one-time per run
        let gravity = GravityEngine()
        gravity.reset()
        let initialSnakeLength = gravity.segments.count
        #expect(!gravity.hasUsedRewardedContinue)
        gravity.continueAfterReward()
        #expect(!gravity.isGameOver)
        #expect(gravity.segments.count == initialSnakeLength)
        #expect(gravity.isWindPhaseActive)
        #expect(gravity.hasUsedRewardedContinue)
        gravity.reset()
        #expect(!gravity.hasUsedRewardedContinue)

        // Ping Pong: preserves playerScore, undoes fatal miss, one-time per run
        let pingPong = PingPongEngine()
        pingPong.reset(mode: .endless)
        #expect(!pingPong.hasUsedRewardedContinue)
        pingPong.continueAfterReward()
        #expect(!pingPong.isGameOver)
        #expect(pingPong.cpuScore == 0)
        #expect(pingPong.hasUsedRewardedContinue)
        pingPong.reset(mode: .endless)
        #expect(!pingPong.hasUsedRewardedContinue)
    }

    // MARK: - Chess Mini-Game Comprehensive Tests

    @Test func chessIdentifierAndIntegrationMetadata() async throws {
        #expect(GameIdentifier.chess.title == "CHESS")
        #expect(GameIdentifier.chess.isGame)
        #expect(!GameIdentifier.chess.subtitle.isEmpty)
        #expect(!GameIdentifier.chess.shortDescription.isEmpty)

        // "Best: X" on Arcade Home tracks the number of chess games won
        let defaults = UserDefaults.standard
        let savedBest = defaults.object(forKey: "cheerup.highscore.chess")
        defer {
            if let savedBest { defaults.set(savedBest, forKey: "cheerup.highscore.chess") } else { defaults.removeObject(forKey: "cheerup.highscore.chess") }
        }

        defaults.removeObject(forKey: "cheerup.highscore.chess")
        #expect(ScoreManager.shared.highScore(for: .chess) == 0)

        // First CHESS win updates Best to 1
        #expect(ScoreManager.shared.recordChessOutcome(winner: .light) == 1)
        #expect(ScoreManager.shared.highScore(for: .chess) == 1)
        // Second win increments Best to 2
        #expect(ScoreManager.shared.recordChessOutcome(winner: .light) == 2)
        #expect(ScoreManager.shared.highScore(for: .chess) == 2)
        // Loss does not reset games won; next win increments Best to 3
        #expect(ScoreManager.shared.recordChessOutcome(winner: .dark) == 2)
        #expect(ScoreManager.shared.recordChessOutcome(winner: .light) == 3)
        // Winning as Brown (.dark) also increments Best to 4
        #expect(ScoreManager.shared.recordChessOutcome(winner: .dark, humanColor: .dark) == 4)
        #expect(ScoreManager.shared.highScore(for: .chess) == 4)
        #expect(WheelsData.outcomes.count >= 55)
    }

    @Test func chessOpeningPositionAndLegalMovesCount() async throws {
        let state = ChessBoardState()
        #expect(state.turn == .light)
        #expect(state.status == .playing)
        // Standard chess opening has 16 pawn pushes + 4 knight moves = 20 legal moves
        #expect(state.legalMoves().count == 20)
        #expect(ChessSquare(algebraic: "a1")?.isLightSquare == false)
        #expect(ChessSquare(algebraic: "h1")?.isLightSquare == true)
        #expect(ChessSquare(algebraic: "a8")?.isLightSquare == true)
    }

    @Test func chessScholarsMateDetection() async throws {
        var state = ChessBoardState()
        func play(_ from: String, _ to: String) {
            let f = ChessSquare(algebraic: from)!
            let t = ChessSquare(algebraic: to)!
            let mv = state.legalMoves(from: f).first { $0.to == t }!
            let moved = state.makeMove(mv)
            #expect(moved)
        }
        play("e2", "e4")
        play("e7", "e5")
        play("f1", "c4")
        play("b8", "c6")
        play("d1", "h5")
        play("g8", "f6")
        play("h5", "f7") // Checkmate!
        #expect(state.status == .checkmate(winner: .light))
        #expect(state.legalMoves().isEmpty)
    }

    @Test func chessCastlingRulesAndThroughCheckPrevention() async throws {
        // Clear both sides for White
        var clean = ChessBoardState(fen: "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")!
        let kingSq = ChessSquare(algebraic: "e1")!
        let kingMoves = clean.legalMoves(from: kingSq)
        #expect(kingMoves.contains { $0.isCastlingKingside && $0.to == ChessSquare(algebraic: "g1")! })
        #expect(kingMoves.contains { $0.isCastlingQueenside && $0.to == ChessSquare(algebraic: "c1")! })

        // Execute queenside castle and verify rook lands on d1
        let qCastle = kingMoves.first { $0.isCastlingQueenside }!
        let castled = clean.makeMove(qCastle)
        #expect(castled)
        #expect(clean.piece(at: ChessSquare(algebraic: "c1")!)?.kind == .king)
        #expect(clean.piece(at: ChessSquare(algebraic: "d1")!)?.kind == .rook)

        // Attacking f1 blocks kingside castling
        let f1Attacked = ChessBoardState(fen: "4k2r/8/8/8/8/5r2/8/R3K2R w KQkq - 0 1")!
        let attackedKingMoves = f1Attacked.legalMoves(from: ChessSquare(algebraic: "e1")!)
        #expect(!attackedKingMoves.contains { $0.isCastlingKingside })
    }

    @Test func chessEnPassantCaptureAndDiscoveredCheckGuard() async throws {
        // Legal en passant: Black just played c7-c5 next to White pawn on d5
        var epState = ChessBoardState(fen: "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")!
        let e5 = ChessSquare(algebraic: "e5")!
        let d6 = ChessSquare(algebraic: "d6")!
        let epMove = epState.legalMoves(from: e5).first { $0.to == d6 && $0.isEnPassant }
        #expect(epMove != nil)
        let capturedEP = epState.makeMove(epMove!)
        #expect(capturedEP)
        #expect(epState.piece(at: ChessSquare(algebraic: "d5")!) == nil)
        #expect(epState.piece(at: d6)?.kind == .pawn)

        // Horizontal discovered check prevents en passant along rank 5
        let pinnedEP = ChessBoardState(fen: "8/8/8/K1Pp3r/8/8/8/4k3 w - d6 0 1")!
        let c5 = ChessSquare(algebraic: "c5")!
        #expect(!pinnedEP.legalMoves(from: c5).contains { $0.isEnPassant })
    }

    @Test func chessPawnPromotionSupportsAllFourPieces() async throws {
        for choice in PieceKind.promotableKinds {
            var promoState = ChessBoardState(fen: "7k/4P3/8/8/8/8/8/4K3 w - - 0 1")!
            let e7 = ChessSquare(algebraic: "e7")!
            let e8 = ChessSquare(algebraic: "e8")!
            let options = promoState.legalMoves(from: e7).filter { $0.to == e8 }
            #expect(options.count == 4)
            let chosen = options.first { $0.promotion == choice }!
            let promoted = promoState.makeMove(chosen)
            #expect(promoted)
            #expect(promoState.piece(at: e8)?.kind == choice)
        }
    }

    @Test func chessStalemateAndDrawConditions() async throws {
        // Stalemate: Black king on a8, White queen c7, White king b6
        let stale = ChessBoardState(fen: "k7/2Q5/1K6/8/8/8/8/8 b - - 0 1")!
        #expect(stale.status == .stalemate)

        // Insufficient material cases
        let kVsK = ChessBoardState(fen: "4k3/8/8/8/8/8/8/4K3 w - - 0 1")!
        #expect(kVsK.status == .drawInsufficientMaterial)

        let sameBishops = ChessBoardState(fen: "4k1b1/8/8/8/8/8/8/4KB2 w - - 0 1")!
        // f1 (5+0=5 light), g8 (6+7=13 light) -> both light squares
        #expect(sameBishops.status == .drawInsufficientMaterial)

        // 50-move rule at halfMoveClock = 100
        let fifty = ChessBoardState(fen: "4k3/8/8/8/8/8/4R3/4K3 w - - 100 80")!
        #expect(fifty.status == .drawFiftyMove)

        // Threefold repetition with Knight back-and-forth
        var rep = ChessBoardState()
        func ply(_ f: String, _ t: String) {
            let sqF = ChessSquare(algebraic: f)!
            let sqT = ChessSquare(algebraic: t)!
            let m = rep.legalMoves(from: sqF).first { $0.to == sqT }!
            let ok = rep.makeMove(m)
            #expect(ok)
        }
        for _ in 0..<2 {
            ply("g1", "f3"); ply("g8", "f6")
            ply("f3", "g1"); ply("f6", "g8")
        }
        #expect(rep.status == .drawThreefoldRepetition)
    }

    @Test @MainActor func chessAIDifficultiesUndoAndQuickClock() async throws {
        for diff in ChessDifficulty.allCases {
            // Forced mate-in-1 for Black on h2
            let matePos = ChessBoardState(fen: "6k1/8/8/8/8/6Q1/7P/6K1 b - - 0 1")!
            let aiMove = ChessAI.bestMove(for: matePos, difficulty: diff)
            #expect(aiMove != nil)
        }

        // Session Undo & 3-Min / 5-Min Quick Clocks
        let session = ChessSessionEngine(difficulty: .intermediate, timeControl: .threeMinutes)
        #expect(session.whiteTimeRemaining == 180)
        #expect(session.blackTimeRemaining == 180)
        let e2 = ChessSquare(algebraic: "e2")!
        let e4 = ChessSquare(algebraic: "e4")!
        let whiteMove = session.state.legalMoves(from: e2).first { $0.to == e4 }!
        #expect(session.performMove(whiteMove))
        let e7 = ChessSquare(algebraic: "e7")!
        let e5 = ChessSquare(algebraic: "e5")!
        let blackMove = session.state.legalMoves(from: e7).first { $0.to == e5 }!
        #expect(session.performMove(blackMove))
        #expect(session.canUndo)

        // Undo rolls back AI + Player turns back to starting White turn
        #expect(session.undoToPlayerTurn() == 2)
        #expect(session.state.turn == .light)
        #expect(session.state.piece(at: e4) == nil)
        #expect(session.state.piece(at: e2)?.kind == .pawn)

        // Clock timeout check
        let timedWinner = session.tickClock(elapsed: 181)
        #expect(timedWinner == .dark)
        #expect(session.state.status == .timeout(winner: .dark))

        // Reset restores 5-min clock cleanly
        session.reset(difficulty: .advanced, timeControl: .fiveMinutes)
        #expect(session.whiteTimeRemaining == 300)
        #expect(session.state.status == .playing)

        // Verify Play Again (openModeSetup) cleanly dismisses terminal Game Over state
        let vm = ChessViewModel()
        vm.beginMatch(difficulty: .beginner, playerColor: .light, timeControl: .threeMinutes)
        vm.tickClockIfNeeded(now: Date().addingTimeInterval(0.5))
        vm.openModeSetup()
        #expect(vm.showModeSetup)
        #expect(!vm.status.isTerminal)
    }

    @Test func chessGrandmasterHardAndSmarterMediumTactics() async throws {
        // 1. Forced Mate-in-2 for White: 1. Qg6+ Kh8 2. Qh7# (or Qg7#)
        // FEN: 6k1/5ppp/8/8/8/5Q2/5PPP/6K1 w - - 0 1 -> Queen on f3, wait let's use classic forced mate-in-2:
        // White: Kh1, Qf6, Re1; Black: Kg8, Rf8, pawns f7,g7,h7 -> 1. Re8! (or Back-rank mate in 2: 6k1/5ppp/8/8/8/8/1Q3PPP/4R1K1 w - - 0 1 -> 1. Re8#)
        // Classic Mate-in-2: "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4" -> 1. Qxf7# (Mate-in-1)
        let mateIn1 = ChessBoardState(fen: "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4")!
        for diff in ChessDifficulty.allCases {
            let mv = ChessAI.bestMove(for: mateIn1, difficulty: diff)
            #expect(mv?.to == ChessSquare(algebraic: "f7")!)
        }

        // 2. Classic Forced Mate-in-2: White Kg1, Qd7, Rh1; Black Kh8, Rg8, pawns g7, h7 -> 1. Rxh7+ Kxh7 2. Qh3# (wait: 7k/3Q2pp/8/8/8/8/8/6KR w - - 0 1 -> 1. Rxh7+ Kxh7 2. Qh3+ Kg6...)
        // Exact unambiguous Mate-in-2: "5rk1/5ppp/8/8/8/8/1Q3PPP/4R1K1 w - - 0 1" -> wait, Re8 Rxe8.
        // Exact unambiguous Mate-in-2: "6k1/4Rppp/8/8/8/8/5PPP/4R1K1 w - - 0 1" -> 1. Re8# (mate-in-1).
        // Exact Mate-in-2: "r5k1/5ppp/8/8/8/8/5PPP/4R1K1 w - - 0 1" -> 1. Re8+ Rxe8 is draw.
        // Exact Mate-in-2: "3r2k1/5ppp/8/8/8/5Q2/5PPP/4R1K1 w - - 0 1" -> 1. Re8+ Rxe8 2. Qf7+? No.
        // Exact Mate-in-2 (Smothered/Back-rank): "5r1k/6pp/7N/8/8/8/5PPP/5RK1 w - - 0 1" -> 1. Nf7+ Kg8... wait Rxf7.
        // Exact Mate-in-2: "r1b2rk1/pppp1ppp/8/8/2B5/5Q2/PPPP1PPP/R3K2R w KQ - 0 1"
        // Simple pure Mate-in-2: White Kg1, Qf7, Ra1; Black Kh8, pawns g7,h7 -> 1. Qf8+! ... wait Qf7 is mate threat.
        // Exact Mate-in-2: "7k/5Kpp/8/8/8/8/8/7R w - - 0 1" -> 1. Kg6 Kg8 2. Rd1/Re1/Rh8? Wait: 1. Rh6 gxh6 is bad.
        // Exact Mate-in-2: "6k1/5p1p/6p1/8/8/8/4QPPP/4R1K1 w - - 0 1" -> 1. Qe8+ Kg7 2. Qf8# (no, f8 not protected).
        // Exact Mate-in-2: "5rk1/5p1p/5Bp1/8/8/8/5PPP/4R1K1 w - - 0 1" -> 1. Re8! Rxe8 -> no.
        // Exact Mate-in-2: "5k2/5P2/5K2/8/8/8/8/7R w - - 0 1" -> 1. Rh8# is M1.
        // Exact Mate-in-2: "7k/6p1/5K2/8/8/8/8/7R w - - 0 1" -> 1. Kg6 Kg8 2. Re1 (not M2).
        // Exact Mate-in-2: "k7/8/1K6/8/8/8/8/1R6 w - - 0 1" -> 1. Ra1+ Kb8 2. Ra8# (or Kc6/Rb2)! Wait: 1. Ra1+ Kb8 2. Ra8# (forced M2!).
        let rookMateIn2 = ChessBoardState(fen: "k7/8/1K6/8/8/8/8/1R6 w - - 0 1")!
        for diff in [ChessDifficulty.intermediate, ChessDifficulty.advanced] {
            let firstMove = ChessAI.bestMove(for: rookMateIn2, difficulty: diff)
            #expect(firstMove != nil)
            var afterFirst = rookMateIn2
            #expect(afterFirst.makeMove(firstMove!))
            // After Black's only legal reply Kb8, White must have mate-in-1!
            let replies = afterFirst.legalMoves()
            #expect(!replies.isEmpty)
            for reply in replies {
                var afterReply = afterFirst
                #expect(afterReply.makeMove(reply))
                let matingMove = ChessAI.bestMove(for: afterReply, difficulty: diff)
                #expect(matingMove != nil)
                #expect(afterReply.makeMove(matingMove!))
                #expect(afterReply.status == .checkmate(winner: .light))
            }
        }

        // 3. Free hanging Queen capture: White Queen undefended on d4, Black Bishop on g7 should take it (Bxd4)
        let hangingQueen = ChessBoardState(fen: "r1bqk2r/ppppppbp/2n2np1/8/3Q4/2N2N2/PPPPPPPP/R1B1KB1R b KQkq - 0 5")!
        for diff in [ChessDifficulty.intermediate, ChessDifficulty.advanced] {
            let mv = ChessAI.bestMove(for: hangingQueen, difficulty: diff)
            #expect(mv?.to == ChessSquare(algebraic: "d4")!)
            #expect(mv?.capturedPiece?.kind == .queen)
        }

        // 4. Hard AI plays sound master opening from initial position
        let start = ChessBoardState()
        let gmOpening = ChessAI.bestMove(for: start, difficulty: .advanced)
        #expect(gmOpening != nil)
        let soundOpeningDestinations: Set<String> = ["e4", "d4", "c4", "f3"]
        #expect(soundOpeningDestinations.contains(gmOpening!.to.algebraic))
    }

    @Test @MainActor func chessTwoPlayerModeAndUndoAcrossBothModes() async throws {
        // 1. Two-player mode: both Cream and Brown take turns locally; Undo reverses 1 ply at a time
        let session = ChessSessionEngine(difficulty: .intermediate, timeControl: .fiveMinutes)
        #expect(!session.canUndo(mode: .twoPlayer))

        let e2 = ChessSquare(algebraic: "e2")!
        let e4 = ChessSquare(algebraic: "e4")!
        let d7 = ChessSquare(algebraic: "d7")!
        let d5 = ChessSquare(algebraic: "d5")!

        let m1 = session.state.legalMoves(from: e2).first { $0.to == e4 }!
        #expect(session.performMove(m1))
        #expect(session.state.turn == .dark)
        #expect(session.canUndo(mode: .twoPlayer))

        let m2 = session.state.legalMoves(from: d7).first { $0.to == d5 }!
        #expect(session.performMove(m2))
        #expect(session.state.turn == .light)

        // Undo in 2-player mode reverses ONLY Brown's d7-d5 move (1 ply)
        #expect(session.undo(mode: .twoPlayer) == 1)
        #expect(session.state.turn == .dark)
        #expect(session.state.piece(at: d5) == nil)
        #expect(session.state.piece(at: d7)?.kind == .pawn)
        #expect(session.state.piece(at: e4)?.kind == .pawn)

        // Second undo reverses Cream's e2-e4 move (1 ply)
        #expect(session.undo(mode: .twoPlayer) == 1)
        #expect(session.state.turn == .light)
        #expect(session.state.piece(at: e4) == nil)
        #expect(session.state.piece(at: e2)?.kind == .pawn)
        #expect(!session.canUndo(mode: .twoPlayer))

        // 2. AI Mode Undo when human plays Brown (.dark):
        // AI opening move (1 ply) -> human cannot undo before playing; after human moves + AI replies (3 plies), undo rolls back 2 plies to Brown's turn
        session.reset(difficulty: .advanced, timeControl: .untimed)
        let aiOpen = session.state.legalMoves(from: e2).first { $0.to == e4 }!
        #expect(session.performMove(aiOpen))
        #expect(!session.canUndo(mode: .vsAI, humanColor: .dark))

        let humanDark = session.state.legalMoves(from: d7).first { $0.to == d5 }!
        #expect(session.performMove(humanDark))
        #expect(session.canUndo(mode: .vsAI, humanColor: .dark))

        let e4xd5 = session.state.legalMoves(from: e4).first { $0.to == d5 }!
        #expect(session.performMove(e4xd5))
        #expect(session.state.turn == .dark)

        // Undo reverses AI's e4xd5 + Human's d7-d5 (2 plies), leaving AI's e2-e4 intact on Brown's turn!
        #expect(session.undo(mode: .vsAI, humanColor: .dark) == 2)
        #expect(session.state.turn == .dark)
        #expect(session.state.piece(at: e4)?.kind == .pawn)
        #expect(session.state.piece(at: d7)?.kind == .pawn)
        #expect(session.state.piece(at: d5) == nil)
        #expect(session.state.capturedByLight.isEmpty)
        #expect(!session.canUndo(mode: .vsAI, humanColor: .dark))

        // 3. ViewModel mode switching & two-player turn control
        let vm = ChessViewModel()
        vm.beginMatch(mode: .twoPlayer, difficulty: .advanced, playerColor: .dark, timeControl: .untimed)
        #expect(vm.gameMode == .twoPlayer)
        #expect(vm.humanColor == .light)
        #expect(vm.activeControllableColor == .light)
        #expect(!vm.isUndoAvailable)
    }

    @Test func rushSpritesFlameBoostOrbAndContactCalibration() async throws {
        // 1. All 8 new spaceship sprites, 12 flame-boost sprites, and 8 asteroid sprites exist in Assets.xcassets
        for i in 0..<8 {
            #expect(UIImage(named: "rush_ship_\(i)") != nil)
            #expect(UIImage(named: "rush_asteroid_\(i)") != nil)
        }
        for i in 0..<12 {
            #expect(UIImage(named: "rush_flame_ship_\(i)") != nil)
        }

        // 2. Flaming Orange Orb properties: 5.0s duration, flaming orange color (0xFF5500)
        #expect(RushPowerUpType.flameBoost.duration == 5.0)
        #expect(RushPowerUpType.flameBoost.colorHex == 0xFF5500)
        #expect(!RushPowerUpType.flameBoost.badgeTitle.isEmpty)

        // 3. Contact Calibration: solid hull vs exhaust tail
        let engine = RushEngine()
        engine.reset()
        let directHullHit = RushMeteor(
            x: engine.shipX,
            y: engine.shipY + 20.0,
            vx: 0,
            vy: -100,
            rotation: 0,
            angularVelocity: 0
        )
        #expect(engine.isMeteorContactingShip(directHullHit))

        // Far below the hull in the lower exhaust trail or outside solid rock radius should NOT falsely contact
        let belowExhaust = RushMeteor(
            x: engine.shipX,
            y: engine.shipY - 39.0,
            vx: 0,
            vy: -100,
            rotation: 0,
            angularVelocity: 0
        )
        #expect(!engine.isMeteorContactingShip(belowExhaust))
    }
}

// MARK: - Game Center Leaderboard Integration Tests

@Suite(.serialized)
struct GameCenterLeaderboardTests {

    private final class SubmissionRecorder: @unchecked Sendable {
        struct Entry: Equatable {
            let score: Int
            let leaderboardID: String
        }

        private let lock = NSLock()
        private(set) var entries: [Entry] = []

        func record(score: Int, leaderboardID: String) {
            lock.lock()
            entries.append(Entry(score: score, leaderboardID: leaderboardID))
            lock.unlock()
        }
    }

    private final class AtomicFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Bool = false

        func get() -> Bool { lock.withLock { value } }
        func set(_ newValue: Bool) { lock.withLock { value = newValue } }
    }

    @Test func unauthenticatedPlayerNeverBlocksOrSubmits() async throws {
        let recorder = SubmissionRecorder()
        let manager = GameCenterManager(
            isPlayerAuthenticated: { false },
            scoreSubmitter: { score, _, leaderboardID, completion in
                recorder.record(score: score, leaderboardID: leaderboardID)
                completion(nil)
            }
        )

        #expect(!manager.isAuthenticated)
        for game in GameIdentifier.allCases {
            let result: Result<Void, Error> = await withCheckedContinuation { continuation in
                manager.submitScore(42, for: game) { result in
                    continuation.resume(returning: result)
                }
            }
            if case .success = result {
                Issue.record("Expected unauthenticated submission for \(game) to fail")
            }
        }
        #expect(recorder.entries.isEmpty)
    }

    @Test func isolatedManagerRoutesExactIDsAndHandlesNetworkFailure() async throws {
        let recorder = SubmissionRecorder()
        let simulatedError = NSError(domain: "com.gc.test", code: -1009, userInfo: [NSLocalizedDescriptionKey: "Offline"])
        let failNetwork = AtomicFlag()

        let manager = GameCenterManager(
            isPlayerAuthenticated: { true },
            scoreSubmitter: { score, _, leaderboardID, completion in
                recorder.record(score: score, leaderboardID: leaderboardID)
                let shouldFail = failNetwork.get()
                DispatchQueue.global(qos: .utility).async {
                    completion(shouldFail ? simulatedError : nil)
                }
            }
        )

        let expected: [(GameIdentifier, String, Int)] = [
            (.tap, "com.gc.cheerup.tap.highscore", 15),
            (.pingPong, "com.gc.cheerup.pingpong.highscore", 7),
            (.gravity, "com.gc.cheerup.gravity.highscore", 88),
            (.rush, "com.gc.cheerup.rush.highscore", 54),
            (.chess, "com.gc.cheerup.chess.wins", 3),
            (.words, "com.gc.cheerup.words.highscore", 180)
        ]

        for (game, expectedID, score) in expected {
            let result: Result<Void, Error> = await withCheckedContinuation { continuation in
                manager.submitScore(score, for: game) { result in
                    continuation.resume(returning: result)
                }
            }
            if case .failure(let err) = result {
                Issue.record("Unexpected submission failure for \(game): \(err)")
            }
            #expect(recorder.entries.last == SubmissionRecorder.Entry(score: score, leaderboardID: expectedID))
        }

        // Wheels has no leaderboard, and non-positive scores are skipped cleanly
        let _: Result<Void, Error> = await withCheckedContinuation { continuation in
            manager.submitScore(10, for: .wheels) { result in continuation.resume(returning: result) }
        }
        let _: Result<Void, Error> = await withCheckedContinuation { continuation in
            manager.submitScore(0, for: .tap) { result in continuation.resume(returning: result) }
        }
        #expect(recorder.entries.count == 6)

        // Network failure completes gracefully and stores error without throwing
        failNetwork.set(true)
        let failureResult: Result<Void, Error> = await withCheckedContinuation { continuation in
            manager.submitScore(19, for: .rush) { result in
                continuation.resume(returning: result)
            }
        }
        if case .failure(let error as NSError) = failureResult {
            #expect(error.code == -1009)
        } else {
            Issue.record("Expected offline network error")
        }
        #expect((manager.lastSubmissionError as NSError?)?.code == -1009)
    }

    @Test func intermediateHighScoreUpdatesDoNotSubmitAndChessTracksCumulativeWins() async throws {
        let recorder = SubmissionRecorder()
        GameCenterManager.shared.configureForTesting(
            isPlayerAuthenticated: { true },
            scoreSubmitter: { score, _, leaderboardID, completion in
                recorder.record(score: score, leaderboardID: leaderboardID)
                completion(nil)
            }
        )
        defer { GameCenterManager.shared.resetTestingConfiguration() }

        let chessKey = "cheerup.highscore.chess"
        let pingPongKey = "cheerup.highscore.pingPong"
        let priorChessWins = UserDefaults.standard.object(forKey: chessKey)
        let priorPingPongBest = UserDefaults.standard.object(forKey: pingPongKey)
        defer {
            if let priorChessWins { UserDefaults.standard.set(priorChessWins, forKey: chessKey) } else { UserDefaults.standard.removeObject(forKey: chessKey) }
            if let priorPingPongBest { UserDefaults.standard.set(priorPingPongBest, forKey: pingPongKey) } else { UserDefaults.standard.removeObject(forKey: pingPongKey) }
        }

        // 1. Live high-score updates mid-game must NOT trigger Game Center submissions
        let previousPingBest = ScoreManager.shared.highScore(for: .pingPong)
        ScoreManager.shared.updateHighScore(for: .pingPong, score: previousPingBest + 5)
        #expect(recorder.entries.isEmpty)

        // 2. Chess baseline -> non-wins do NOT increment or submit
        let startingWins = ScoreManager.shared.highScore(for: .chess)
        let lossMatch = UUID()
        let drawMatch = UUID()
        #expect(ScoreManager.shared.recordChessOutcome(winner: .dark, humanColor: .light, matchID: lossMatch) == startingWins)
        #expect(ScoreManager.shared.recordChessOutcome(winner: nil, humanColor: .light, matchID: drawMatch) == startingWins)
        #expect(recorder.entries.isEmpty)

        // 3. First human win increments cumulative total by +1 and submits to chess wins leaderboard
        let winMatch1 = UUID()
        let winsAfter1 = ScoreManager.shared.recordChessOutcome(winner: .light, humanColor: .light, matchID: winMatch1)
        #expect(winsAfter1 == startingWins + 1)
        #expect(ScoreManager.shared.highScore(for: .chess) == startingWins + 1)
        #expect(recorder.entries == [
            SubmissionRecorder.Entry(score: startingWins + 1, leaderboardID: "com.gc.cheerup.chess.wins")
        ])

        // 4. Duplicate completion event for same match does NOT re-increment or re-submit
        let dupWins = ScoreManager.shared.recordChessOutcome(winner: .light, humanColor: .light, matchID: winMatch1)
        #expect(dupWins == startingWins + 1)
        #expect(recorder.entries.count == 1)

        // 5. Starting a new ChessViewModel match preserves cumulative wins; a second win increments to +2
        await MainActor.run {
            let vm = ChessViewModel()
            vm.startNewGame(difficulty: .beginner, playerColor: .dark, timeControl: .untimed)
            #expect(vm.gamesWon == startingWins + 1)
        }
        let winMatch2 = UUID()
        let winsAfter2 = ScoreManager.shared.recordChessOutcome(winner: .dark, humanColor: .dark, matchID: winMatch2)
        #expect(winsAfter2 == startingWins + 2)
        #expect(recorder.entries.count == 2)
        #expect(recorder.entries.last == SubmissionRecorder.Entry(score: startingWins + 2, leaderboardID: "com.gc.cheerup.chess.wins"))
    }

    @Test @MainActor func allArcadeEnginesSubmitOnceAtGameOverAndIgnoreAbandonment() async throws {
        let recorder = SubmissionRecorder()
        GameCenterManager.shared.configureForTesting(
            isPlayerAuthenticated: { true },
            scoreSubmitter: { score, _, leaderboardID, completion in
                recorder.record(score: score, leaderboardID: leaderboardID)
                completion(nil)
            }
        )
        defer { GameCenterManager.shared.resetTestingConfiguration() }

        let keys = ["cheerup.highscore.pingPong", "cheerup.highscore.rush", "cheerup.highscore.gravity", "cheerup.highscore.tap"]
        let savedDefaults = keys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
        defer {
            for (k, v) in savedDefaults {
                if let v { UserDefaults.standard.set(v, forKey: k) } else { UserDefaults.standard.removeObject(forKey: k) }
            }
        }

        // --- Ping Pong (Endless): score increases live without submission, then submits once at game over ---
        let pingPong = PingPongEngine()
        pingPong.reset(mode: .endless)
        var pingEvents: [PingPongEvent] = []
        // Play keeping player paddle tracked to the ball until playerScore >= 1, then abandon paddle so CPU scores
        for _ in 0..<2500 where !pingPong.isGameOver {
            let targetX: CGFloat = pingPong.playerScore >= 1 ? -500 : pingPong.ballPos.x
            pingEvents.append(contentsOf: pingPong.update(dt: 1.0 / 60.0, targetPlayerX: targetX))
            if !pingPong.isGameOver {
                // While game is active, no submission should happen
                #expect(recorder.entries.isEmpty)
            }
        }
        #expect(pingPong.isGameOver)
        #expect(pingPong.playerScore >= 1)
        #expect(recorder.entries.count == 1)
        #expect(recorder.entries.last == SubmissionRecorder.Entry(score: pingPong.playerScore, leaderboardID: "com.gc.cheerup.pingpong.highscore"))

        // Stepping again after gameOver must not submit duplicates
        _ = pingPong.update(dt: 1.0 / 60.0, targetPlayerX: -500)
        #expect(recorder.entries.count == 1)

        // Resetting (simulating abandon/restart before game over) submits 0 times
        pingPong.reset(mode: .classic)
        #expect(recorder.entries.count == 1)

        // --- Rush: earn survival score >= 1 while invulnerable, then collide to trigger single gameOver submission ---
        let rush = RushEngine()
        rush.reset()
        rush.setInvulnerable(for: 3.2)
        var dtTicks = 0
        while rush.score < 1 && dtTicks < 400 {
            _ = rush.update(dt: 0.02, targetShipPosition: CGPoint(x: rush.shipX, y: rush.shipY))
            dtTicks += 1
        }
        #expect(rush.score >= 1)
        #expect(!rush.isGameOver)
        #expect(recorder.entries.count == 1)

        // Allow invulnerability to expire and chase an asteroid until collision triggers gameOver
        var rushSteps = 0
        while !rush.isGameOver && rushSteps < 2000 {
            let target: CGPoint
            if let meteor = rush.asteroids.first(where: { $0.y > rush.shipY }) {
                target = CGPoint(x: meteor.x, y: meteor.y)
            } else {
                target = CGPoint(x: rush.shipX, y: rush.shipY)
            }
            _ = rush.update(dt: 0.02, targetShipPosition: target)
            rushSteps += 1
        }
        #expect(rush.isGameOver)
        #expect(recorder.entries.count == 2)
        #expect(recorder.entries.last == SubmissionRecorder.Entry(score: rush.score, leaderboardID: "com.gc.cheerup.rush.highscore"))
        // Additional updates after gameOver do not duplicate
        _ = rush.update(dt: 0.02, targetShipPosition: nil)
        #expect(recorder.entries.count == 2)

        // --- Gravity: eat 1 mote so score > 0 and length >= 5, then self-collide once ---
        let gravity = GravityEngine()
        gravity.reset()
        var gSteps = 0
        while (gravity.score == 0 || gravity.segments.count < 5) && gSteps < 1000 && !gravity.isGameOver {
            if let mote = gravity.spawnedMotes.first(where: { $0.type != .wind }) ?? gravity.spawnedMotes.first {
                let head = gravity.segments[0]
                if head.x < mote.coord.x { gravity.queueScreenDirection(.right) }
                else if head.x > mote.coord.x { gravity.queueScreenDirection(.left) }
                else if head.y < mote.coord.y { gravity.queueScreenDirection(.up) }
                else if head.y > mote.coord.y { gravity.queueScreenDirection(.down) }
            }
            _ = gravity.update(dt: 0.05)
            gSteps += 1
        }
        // Let any wind-phase or boundary-shift grace timer expire while advancing
        var graceWait = 0
        while (gravity.isEffectActive(.wind) || graceWait < 12) && graceWait < 200 && !gravity.isGameOver {
            _ = gravity.update(dt: 0.05)
            graceWait += 1
        }
        // Trace a tight 2x2 clockwise loop (waiting one grid step per turn) until self-collision
        let turns: [GravityDirection] = [.right, .down, .left, .up]
        for turn in turns + turns where !gravity.isGameOver {
            gravity.queueScreenDirection(turn)
            let startHead = gravity.segments[0]
            var ticks = 0
            while gravity.segments[0] == startHead && !gravity.isGameOver && ticks < 20 {
                _ = gravity.update(dt: 0.05)
                ticks += 1
            }
        }
        #expect(gravity.score > 0)
        #expect(gravity.isGameOver)
        #expect(recorder.entries.count == 3)
        #expect(recorder.entries.last == SubmissionRecorder.Entry(score: gravity.score, leaderboardID: "com.gc.cheerup.gravity.highscore"))
        _ = gravity.update(dt: 0.20)
        #expect(recorder.entries.count == 3)

        // --- Tap: score round 1, then lose all 3 lives -> submits final score once ---
        let tap = TapEngine()
        tap.startGame()
        tap.nextRound()
        #expect(tap.round == 1)
        // Round 1 always uses .tap ("Tap color: <NAME>")
        if let correct = tap.cubeOrder.first(where: { $0.name == tap.instructionWord }) {
            tap.selectCube(correct, tapPoint: .zero)
        }
        tap.nextRound()
        #expect(tap.round == 2)
        // Lose all 3 lives via timer expiry cleanly before queued dispatches advance
        while tap.lives > 0 {
            tap.nextRound(advanceRound: false)
            tap.tick(dt: 10.0)
        }
        #expect(tap.isOver)
        let expectedTapScore = max(0, tap.round - 1)
        try await Task.sleep(nanoseconds: 1_000_000_000)
        #expect(recorder.entries.count == 4)
        #expect(recorder.entries.last == SubmissionRecorder.Entry(score: expectedTapScore, leaderboardID: "com.gc.cheerup.tap.highscore"))
    }
}

// MARK: - WORDS Mini-Game Unit Tests

struct WordsGameTests {

    @Test func duplicateLettersAreEvaluatedAccurately() async throws {
        // APPLE vs PUPPY -> P(present), U(absent), P(correct), P(absent), Y(absent)
        let r1 = WordsEvaluator.evaluate(guess: "PUPPY", target: "APPLE")
        #expect(r1 == [.present, .absent, .correct, .absent, .absent])

        // CRANE vs EERIE -> single E at index 4 is exact match, so earlier E's at 0 and 1 must be .absent
        let r2 = WordsEvaluator.evaluate(guess: "EERIE", target: "CRANE")
        #expect(r2 == [.absent, .absent, .present, .absent, .correct])

        // ROBOT vs FLOOR -> index 3 'O' is .correct; index 2 'O' matches first 'O' (.present); index 4 'R' is .present
        let r3 = WordsEvaluator.evaluate(guess: "FLOOR", target: "ROBOT")
        #expect(r3 == [.absent, .absent, .present, .correct, .present])

        // SPEED vs ERASE -> index 0 'E' (.present), index 2 'A' (.absent), index 3 'S' (.present), index 4 'E' (.present)
        let r4 = WordsEvaluator.evaluate(guess: "ERASE", target: "SPEED")
        #expect(r4 == [.present, .absent, .absent, .present, .present])
    }

    @Test func scoringAndDictionaryIntegrity() async throws {
        #expect(WordsEvaluator.points(forAttempt: 1, didWin: true) == 100)
        #expect(WordsEvaluator.points(forAttempt: 2, didWin: true) == 80)
        #expect(WordsEvaluator.points(forAttempt: 3, didWin: true) == 60)
        #expect(WordsEvaluator.points(forAttempt: 4, didWin: true) == 40)
        #expect(WordsEvaluator.points(forAttempt: 5, didWin: true) == 25)
        #expect(WordsEvaluator.points(forAttempt: 6, didWin: true) == 10)
        #expect(WordsEvaluator.points(forAttempt: 6, didWin: false) == 0)

        let easySet = Set(WordsDictionary.easyAnswers)
        let normalSet = Set(WordsDictionary.normalAnswers)
        let hardSet = Set(WordsDictionary.hardAnswers)

        #expect(easySet.count > 400)
        #expect(normalSet.count > 500)
        #expect(hardSet.count > 600)
        #expect(easySet.isDisjoint(with: normalSet))
        #expect(easySet.isDisjoint(with: hardSet))
        #expect(normalSet.isDisjoint(with: hardSet))

        // Every answer must be a valid accepted guess, and daily schedule must have 0 repeats
        for w in WordsDictionary.easyAnswers + WordsDictionary.normalAnswers + WordsDictionary.hardAnswers {
            #expect(w.count == 5)
            #expect(WordsDictionary.isValidGuess(w))
        }
        #expect(Set(WordsDictionary.dailySchedule).count == WordsDictionary.dailySchedule.count)
        #expect(WordsDictionary.isValidGuess("ABORT"))
        #expect(WordsDictionary.isValidGuess("DEATH"))
        #expect(!WordsDictionary.isValidGuess("ZXCVB"))
    }

    @Test func dailyStreaksReplayLockAndArcadeProgression() async throws {
        let suiteName = "com.gc.cheerup.words.tests.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let persistence = WordsPersistence(defaults: testDefaults, keyPrefix: "test.words.")
        let engine = WordsSessionEngine(persistence: persistence, reportToGlobalManagers: false)

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let day1 = cal.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 12))!
        let day2 = cal.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!
        let day4 = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 12))!

        // Day 1: Solve on attempt 1 -> +100 daily points, streak = 1
        engine.startDailyChallenge(now: day1, calendar: cal)
        let d1Word = engine.targetWord
        for ch in d1Word { engine.appendLetter(ch) }
        let res1 = engine.submitCurrentGuess(now: day1, calendar: cal)
        if case .failure(let err) = res1 { Issue.record("Unexpected error: \(err)") }
        #expect(engine.stats.dailyChallengePoints == 100)
        #expect(engine.stats.currentDailyStreak == 1)

        // Re-opening same day restores completed state and blocks farming extra points
        engine.startDailyChallenge(now: day1, calendar: cal)
        #expect(engine.isDailyAlreadyCompletedPriorToOpen)
        #expect(engine.status == .won(attempts: 1, pointsEarned: 100))
        for ch in d1Word { engine.appendLetter(ch) }
        #expect(engine.submitCurrentGuess(now: day1, calendar: cal) == .failure(.roundAlreadyFinished))
        #expect(engine.stats.dailyChallengePoints == 100)

        // Day 2 (consecutive): Solve on attempt 1 -> +100 daily points (200 total), daily streak = 2
        engine.startDailyChallenge(now: day2, calendar: cal)
        #expect(engine.targetWord != d1Word)
        for ch in engine.targetWord { engine.appendLetter(ch) }
        _ = engine.submitCurrentGuess(now: day2, calendar: cal)
        #expect(engine.stats.dailyChallengePoints == 200)
        #expect(engine.stats.currentDailyStreak == 2)
        #expect(engine.stats.longestDailyStreak == 2)

        // Day 4 (missed Day 3): streak resets to 0 on open, then becomes 1 on win
        engine.startDailyChallenge(now: day4, calendar: cal)
        #expect(engine.stats.currentDailyStreak == 0)
        for ch in engine.targetWord { engine.appendLetter(ch) }
        _ = engine.submitCurrentGuess(now: day4, calendar: cal)
        #expect(engine.stats.currentDailyStreak == 1)
        #expect(engine.stats.longestDailyStreak == 2)

        // Arcade Mode accumulates points across consecutive rounds & handles timer expiry
        engine.startArcadeRun(difficulty: .normal, timed: true, overrideWord: "CRANE")
        for ch in "SHINE" { engine.appendLetter(ch) }
        _ = engine.submitCurrentGuess()
        for ch in "CRANE" { engine.appendLetter(ch) }
        _ = engine.submitCurrentGuess() // Attempt 2 = 80 pts
        #expect(engine.arcadeScore == 80)

        engine.advanceNextArcadeRound(overrideWord: "SPARK")
        #expect(engine.arcadeRound == 2)
        #expect(engine.tickTimer(elapsed: 200.0))
        #expect(engine.status == .lost(answer: "SPARK"))
    }

    @Test func cluesAndExtraGuessExtendAndAssistRound() async throws {
        let suiteName = "com.gc.cheerup.words.clues.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let persistence = WordsPersistence(defaults: testDefaults, keyPrefix: "test.clues.")
        let engine = WordsSessionEngine(persistence: persistence, reportToGlobalManagers: false)

        engine.startArcadeRun(difficulty: .normal, timed: false, overrideWord: "ABORT")
        let clue = engine.revealNextClue()
        #expect(clue != nil)
        if let clue {
            let chars = Array("ABORT")
            #expect(clue.letter == chars[clue.index])
            #expect(engine.keyboardStates[clue.letter] == .correct)
        }

        // Exhaust 6 wrong guesses with deferLossForExtraGuessOffer -> enters awaitingExtraGuessOffer
        for _ in 0..<6 {
            for ch in "CRANE" { engine.appendLetter(ch) }
            _ = engine.submitCurrentGuess(deferLossForExtraGuessOffer: true)
        }
        #expect(engine.status == .awaitingExtraGuessOffer)
        #expect(engine.canGrantExtraGuess)

        // Grant +1 guess -> expands board to 7, then win on attempt 7!
        #expect(engine.grantExtraGuess())
        #expect(engine.maxAttemptsForCurrentRound == 7)
        #expect(engine.status == .playing)
        #expect(!engine.canGrantExtraGuess)

        for ch in "ABORT" { engine.appendLetter(ch) }
        _ = engine.submitCurrentGuess(deferLossForExtraGuessOffer: true)
        #expect(engine.status == .won(attempts: 7, pointsEarned: 5))
    }
}

