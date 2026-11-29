import Foundation
import Observation
import UserNotifications

// MARK: - Notification Manager
// Schedules non-repeating rotating daily local reminders at the user's chosen local time
// (default 6:00 PM) using Apple's native UserNotifications framework.

@Observable
@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    static let reminderPrefix = "cheerup.reminder.daily."
    static let legacyTwoDayIdentifier = "cheerup.reminder.twoDays"

    static let defaultReminderHour = 18   // 6:00 PM local time
    static let defaultReminderMinute = 0
    static let scheduleHorizonDays = 30   // Well under iOS's 64 pending notification limit

    private static let enabledKey = "cheerup.notifications.enabled"
    private static let requestedKey = "cheerup.notifications.requested"
    private static let hourKey = "cheerup.notifications.hour"
    private static let minuteKey = "cheerup.notifications.minute"
    private static let lastScheduledSignatureKey = "cheerup.notifications.lastSignature"

    private let center: UNUserNotificationCenter
    private let defaults: UserDefaults

    private(set) var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Self.enabledKey)
        }
    }

    private(set) var reminderHour: Int {
        didSet {
            defaults.set(reminderHour, forKey: Self.hourKey)
        }
    }

    private(set) var reminderMinute: Int {
        didSet {
            defaults.set(reminderMinute, forKey: Self.minuteKey)
        }
    }

    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    /// Set to `true` when ready to show CheerUp!'s brief pre-permission explanation on the Arcade home screen.
    var shouldShowPermissionExplanation = false

    var isAuthorized: Bool {
        #if os(iOS)
        return authorizationStatus == .authorized
            || authorizationStatus == .provisional
            || authorizationStatus == .ephemeral
        #else
        return authorizationStatus == .authorized
            || authorizationStatus == .provisional
        #endif
    }

    /// Date value representing today at the configured `(reminderHour, reminderMinute)` for SwiftUI `DatePicker`.
    var reminderTimeDate: Date {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: .now)
        components.hour = reminderHour
        components.minute = reminderMinute
        components.second = 0
        return calendar.date(from: components) ?? .now
    }

    private var hasRequestedPermission: Bool {
        get { defaults.bool(forKey: Self.requestedKey) }
        set { defaults.set(newValue, forKey: Self.requestedKey) }
    }

    // MARK: - Trilingual Daily Reminder Messages

    struct ReminderMessage: Equatable, Sendable {
        let en: String
        let fr: String
        let es: String

        func body(for language: AppLanguage) -> String {
            switch language {
            case .english: return en
            case .french:  return fr
            case .spanish: return es
            }
        }
    }

    static let reminderMessages: [ReminderMessage] = [
        ReminderMessage(
            en: "Your next high score is waiting. Ready to play?",
            fr: "Ton prochain record t'attend. Prêt à jouer ?",
            es: "Tu próximo récord te espera. ¿Listo para jugar?"
        ),
        ReminderMessage(
            en: "The leaderboard is calling. Will you answer?",
            fr: "Le classement t'appelle. Vas-tu répondre ?",
            es: "La clasificación te llama. ¿Responderás?"
        ),
        ReminderMessage(
            en: "Think you can beat your last score?",
            fr: "Tu penses pouvoir battre ton dernier score ?",
            es: "¿Crees que puedes superar tu última puntuación?"
        ),
        ReminderMessage(
            en: "Your arcade is waiting. Play a quick game!",
            fr: "Ton arcade t'attend. Fais une partie rapide !",
            es: "Tu arcade te espera. ¡Juega una partida rápida!"
        ),
        ReminderMessage(
            en: "A new day, another chance to dominate the leaderboard.",
            fr: "Un nouveau jour, une nouvelle chance de dominer le classement.",
            es: "Un nuevo día, otra oportunidad para dominar la clasificación."
        ),
        ReminderMessage(
            en: "One quick game? You know you want to.",
            fr: "Une petite partie ? Tu sais que tu en as envie.",
            es: "¿Una partida rápida? Sabes que te apetece."
        ),
        ReminderMessage(
            en: "It’s time for a little CheerUp!",
            fr: "C’est l’heure d’un petit CheerUp!",
            es: "¡Es hora de un poco de CheerUp!"
        ),
        ReminderMessage(
            en: "Challenge a friend — who takes the top spot today?",
            fr: "Défie un ami — qui prend la première place aujourd’hui ?",
            es: "Reta a un amigo — ¿quién se lleva el primer puesto hoy?"
        )
    ]

    // MARK: - Initialization

    private init(
        center: UNUserNotificationCenter = .current(),
        defaults: UserDefaults = .standard
    ) {
        self.center = center
        self.defaults = defaults

        if defaults.object(forKey: Self.enabledKey) == nil {
            defaults.set(true, forKey: Self.enabledKey)
        }
        self.isEnabled = defaults.bool(forKey: Self.enabledKey)

        let storedHour = defaults.object(forKey: Self.hourKey) as? Int ?? Self.defaultReminderHour
        let storedMinute = defaults.object(forKey: Self.minuteKey) as? Int ?? Self.defaultReminderMinute
        self.reminderHour = min(max(storedHour, 0), 23)
        self.reminderMinute = min(max(storedMinute, 0), 59)
    }

    // MARK: - Authorization Flow

    func refreshAuthorizationStatus() async {
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    /// Evaluates whether CheerUp! should display the pre-permission explanation on launch/home,
    /// or sync the rolling daily schedule if already authorized.
    func prepareNotificationsOnHomeIfNeeded() async {
        await refreshAuthorizationStatus()

        if authorizationStatus == .notDetermined && !hasRequestedPermission && isEnabled {
            shouldShowPermissionExplanation = true
            return
        }

        if isAuthorized && isEnabled {
            await scheduleDailyRemindersIfNeeded()
        } else if !isEnabled {
            await cancelPendingReminders()
        }
    }

    /// Invoked when the user taps "Enable" on CheerUp!'s pre-permission explanation card.
    func acceptPermissionExplanation() async {
        shouldShowPermissionExplanation = false
        hasRequestedPermission = true

        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
            if granted {
                isEnabled = true
                await scheduleDailyRemindersIfNeeded(force: true)
            } else {
                isEnabled = false
                await cancelPendingReminders()
            }
        } catch {
            await refreshAuthorizationStatus()
            isEnabled = false
        }
    }

    /// Invoked when the user taps "Not Now" on the pre-permission explanation card.
    func declinePermissionExplanation() {
        shouldShowPermissionExplanation = false
        hasRequestedPermission = true
        isEnabled = false
        defaults.removeObject(forKey: Self.lastScheduledSignatureKey)
        Task {
            await cancelPendingReminders()
        }
    }

    /// Enables or disables daily reminders from Settings. Returns `false` if system notification permission is denied.
    @discardableResult
    func setEnabled(_ enabled: Bool) async -> Bool {
        isEnabled = enabled

        guard enabled else {
            shouldShowPermissionExplanation = false
            await cancelPendingReminders()
            return true
        }

        await refreshAuthorizationStatus()

        if authorizationStatus == .notDetermined {
            hasRequestedPermission = true
            shouldShowPermissionExplanation = false
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                await refreshAuthorizationStatus()
                if granted {
                    await scheduleDailyRemindersIfNeeded(force: true)
                    return true
                } else {
                    isEnabled = false
                    await cancelPendingReminders()
                    return false
                }
            } catch {
                isEnabled = false
                return false
            }
        }

        if isAuthorized {
            await scheduleDailyRemindersIfNeeded(force: true)
            return true
        }

        // System permission was previously denied
        isEnabled = false
        await cancelPendingReminders()
        return false
    }

    /// Updates the preferred daily notification time and cleanly reschedules pending reminders.
    func updateReminderTime(from date: Date, calendar: Calendar = .current) async {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        await updateReminderTime(
            hour: components.hour ?? Self.defaultReminderHour,
            minute: components.minute ?? Self.defaultReminderMinute
        )
    }

    /// Updates the preferred daily `(hour, minute)` and cleanly reschedules pending reminders.
    func updateReminderTime(hour: Int, minute: Int) async {
        let clampedHour = min(max(hour, 0), 23)
        let clampedMinute = min(max(minute, 0), 59)
        guard clampedHour != reminderHour || clampedMinute != reminderMinute else { return }

        reminderHour = clampedHour
        reminderMinute = clampedMinute
        defaults.removeObject(forKey: Self.lastScheduledSignatureKey)

        await refreshScheduleIfNeeded(force: true)
    }

    /// Refreshes the rolling 30-day daily reminder queue on app lifecycle transitions, restarts, and updates.
    func refreshScheduleIfNeeded(force: Bool = false) async {
        guard isEnabled else {
            await cancelPendingReminders()
            return
        }

        await refreshAuthorizationStatus()
        guard isAuthorized else { return }

        await scheduleDailyRemindersIfNeeded(force: force)
    }

    // MARK: - Rolling Non-Repeating Daily Scheduler

    func scheduleDailyRemindersIfNeeded(
        force: Bool = false,
        now: Date = .now,
        calendar: Calendar = .current
    ) async {
        guard isEnabled else {
            await cancelPendingReminders()
            return
        }

        let language = LanguageManager.shared.currentLanguage
        let upcomingDates = Self.upcomingTriggerDates(
            count: Self.scheduleHorizonDays,
            hour: reminderHour,
            minute: reminderMinute,
            relativeTo: now,
            calendar: calendar
        )
        guard let firstDate = upcomingDates.first else { return }

        let firstIdentifier = Self.identifier(for: firstDate, calendar: calendar)
        let scheduleSignature = "\(language.rawValue)|\(reminderHour):\(reminderMinute)|\(firstIdentifier)|\(upcomingDates.count)"

        let existingPending = await center.pendingNotificationRequests()
        let hasLegacyRequest = existingPending.contains { $0.identifier == Self.legacyTwoDayIdentifier }
        let existingDailyCount = existingPending.filter { $0.identifier.hasPrefix(Self.reminderPrefix) }.count

        // Skip redundant rescheduling when the exact current horizon, language, and time are already pending.
        if !force,
           !hasLegacyRequest,
           existingDailyCount == upcomingDates.count,
           defaults.string(forKey: Self.lastScheduledSignatureKey) == scheduleSignature {
            return
        }

        await cancelPendingReminders()

        let daySeed = Self.dayNumber(for: firstDate, calendar: calendar)
        let messageIndices = Self.rotatedMessageIndices(
            count: upcomingDates.count,
            messageCount: Self.reminderMessages.count,
            startDaySeed: daySeed
        )

        for (offset, triggerDate) in upcomingDates.enumerated() {
            let identifier = Self.identifier(for: triggerDate, calendar: calendar)
            let content = makeReminderContent(for: language, index: messageIndices[offset])
            let components = Self.dateComponentsTrigger(
                for: triggerDate,
                hour: reminderHour,
                minute: reminderMinute,
                calendar: calendar
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

            do {
                try await center.add(request)
            } catch {
                // Ignore individual scheduling errors silently without crashing.
                continue
            }
        }

        defaults.set(scheduleSignature, forKey: Self.lastScheduledSignatureKey)
    }

    func cancelPendingReminders() async {
        let pending = await center.pendingNotificationRequests()
        let identifiersToRemove = pending
            .map(\.identifier)
            .filter { $0 == Self.legacyTwoDayIdentifier || $0.hasPrefix(Self.reminderPrefix) }

        if !identifiersToRemove.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: identifiersToRemove)
        }
        // Also ensure legacy ID is always cleared even if pending query lagged.
        center.removePendingNotificationRequests(withIdentifiers: [Self.legacyTwoDayIdentifier])
        defaults.removeObject(forKey: Self.lastScheduledSignatureKey)
    }

    // MARK: - Content & Pure Scheduling Helpers

    func makeReminderContent(for language: AppLanguage, index: Int? = nil) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "CheerUp!"

        let message: ReminderMessage
        if let index, Self.reminderMessages.indices.contains(index) {
            message = Self.reminderMessages[index]
        } else {
            message = Self.reminderMessages.randomElement() ?? Self.reminderMessages[0]
        }

        content.body = message.body(for: language)
        content.sound = .default
        return content
    }

    static func upcomingTriggerDates(
        count: Int,
        hour: Int,
        minute: Int,
        relativeTo now: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        guard count > 0 else { return [] }

        let clampedHour = min(max(hour, 0), 23)
        let clampedMinute = min(max(minute, 0), 59)

        let todayStart = calendar.startOfDay(for: now)
        var firstDayComponents = calendar.dateComponents([.year, .month, .day], from: todayStart)
        firstDayComponents.hour = clampedHour
        firstDayComponents.minute = clampedMinute
        firstDayComponents.second = 0

        let startDay: Date
        if let todayCandidate = calendar.date(from: firstDayComponents),
           todayCandidate > now.addingTimeInterval(5) {
            startDay = todayStart
        } else {
            startDay = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart
        }

        return (0..<count).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: startDay)
        }
    }

    static func dateComponentsTrigger(
        for day: Date,
        hour: Int,
        minute: Int,
        calendar: Calendar = .current
    ) -> DateComponents {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = min(max(hour, 0), 23)
        components.minute = min(max(minute, 0), 59)
        components.second = 0
        return components
    }

    static func identifier(for day: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: day)
        let year = components.year ?? 0
        let month = components.month ?? 0
        let dayNumber = components.day ?? 0
        return String(format: "%@%04d-%02d-%02d", reminderPrefix, year, month, dayNumber)
    }

    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: date)
        return Int(start.timeIntervalSinceReferenceDate / 86_400)
    }

    /// Generates message indices across `count` consecutive days so all messages rotate
    /// cleanly and no two consecutive days ever use the same message.
    static func rotatedMessageIndices(
        count: Int,
        messageCount: Int,
        startDaySeed: Int
    ) -> [Int] {
        guard count > 0, messageCount > 0 else { return [] }
        guard messageCount > 1 else { return Array(repeating: 0, count: count) }

        // Deterministic stride per full cycle keeps the rotation fresh across cycles without back-to-back repeats.
        var result: [Int] = []
        result.reserveCapacity(count)

        var previousIndex: Int?
        for offset in 0..<count {
            let absoluteDay = abs(startDaySeed + offset)
            let cycle = absoluteDay / messageCount
            let positionInCycle = absoluteDay % messageCount
            // Reverse/offset odd cycles while ensuring boundary between cycles never repeats `previousIndex`.
            var candidate = (cycle.isMultiple(of: 2)
                ? positionInCycle
                : (messageCount - 1 - positionInCycle))
            candidate = (candidate + (cycle * 3)) % messageCount
            if candidate == previousIndex {
                candidate = (candidate + 1) % messageCount
            }
            result.append(candidate)
            previousIndex = candidate
        }

        return result
    }
}
