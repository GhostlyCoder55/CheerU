import SwiftUI

// MARK: - Update Available Prompt

struct UpdateAvailablePromptView: View {
    let update: AppUpdateManager.AvailableUpdate
    let onUpdateNow: () -> Void
    let onLater: () -> Void

    @State private var languageManager = LanguageManager.shared

    var body: some View {
        CheerUpModalCard {
            VStack(spacing: Spacing.md) {
                CheerUpMascotView(mood: .happy, size: 54)

                Text(languageManager.tr(
                    "Update Available",
                    "Mise à jour disponible",
                    "Actualización disponible"
                ))
                .font(CheerUpFont.title2)
                .foregroundStyle(CheerUpColors.lightGrey)
                .multilineTextAlignment(.center)

                Text(languageManager.tr(
                    "CheerUp! v\(update.latestVersion) is now on the App Store with the latest improvements and challenges.",
                    "CheerUp! v\(update.latestVersion) est disponible sur l'App Store avec les dernières nouveautés.",
                    "CheerUp! v\(update.latestVersion) ya está disponible en el App Store con las últimas mejoras."
                ))
                .font(CheerUpFont.callout)
                .foregroundStyle(CheerUpColors.mutedSilver)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: Spacing.sm) {
                    CheerUpPrimaryButton(
                        languageManager.tr("Update Now", "Mettre à jour", "Actualizar ahora"),
                        icon: "arrow.down.app.fill"
                    ) {
                        HapticsManager.shared.selection()
                        onUpdateNow()
                    }
                    .buttonStyle(PressableButtonStyle())

                    CheerUpSecondaryButton(
                        languageManager.tr("Later", "Plus tard", "Más tarde")
                    ) {
                        HapticsManager.shared.selection()
                        onLater()
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                .padding(.top, Spacing.xs)
            }
        }
    }
}

// MARK: - Daily Notification Pre-Permission Prompt

struct NotificationPermissionPromptView: View {
    let onEnable: () -> Void
    let onNotNow: () -> Void

    @State private var languageManager = LanguageManager.shared

    var body: some View {
        CheerUpModalCard {
            VStack(spacing: Spacing.md) {
                ZStack {
                    Circle()
                        .fill(CheerUpColors.blueGrey.opacity(0.45))
                        .frame(width: 58, height: 58)

                    Image(systemName: "bell.badge.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(CheerUpColors.lightGrey)
                }

                Text(languageManager.tr(
                    "Daily Arcade Reminders",
                    "Rappels quotidiens",
                    "Recordatorios diarios"
                ))
                .font(CheerUpFont.title3)
                .foregroundStyle(CheerUpColors.lightGrey)
                .multilineTextAlignment(.center)

                Text(languageManager.tr(
                    "Get a daily reminder to chase new high scores. You can customize the time or turn this off anytime in Settings.",
                    "Reçois un rappel quotidien pour battre tes records. Tu peux modifier l'heure ou le désactiver à tout moment dans les réglages.",
                    "Recibe un recordatorio diario para superar tus récords. Puedes personalizar la hora o desactivarlo en cualquier momento en Ajustes."
                ))
                .font(CheerUpFont.callout)
                .foregroundStyle(CheerUpColors.mutedSilver)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: Spacing.sm) {
                    CheerUpPrimaryButton(
                        languageManager.tr("Enable Daily Reminders", "Activer les rappels", "Activar recordatorios"),
                        icon: "bell.fill"
                    ) {
                        HapticsManager.shared.selection()
                        onEnable()
                    }
                    .buttonStyle(PressableButtonStyle())

                    CheerUpSecondaryButton(
                        languageManager.tr("Not Now", "Pas maintenant", "Ahora no")
                    ) {
                        HapticsManager.shared.selection()
                        onNotNow()
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                .padding(.top, Spacing.xs)
            }
        }
    }
}

// MARK: - Shared Modal Card Container

private struct CheerUpModalCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            content()
                .padding(Spacing.lg)
                .frame(maxWidth: 340)
                .background(
                    RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                        .fill(CheerUpColors.deepNavy)
                        .overlay(
                            RoundedRectangle(cornerRadius: Spacing.cardCornerRadius, style: .continuous)
                                .stroke(CheerUpColors.blueGrey.opacity(0.55), lineWidth: 1)
                        )
                )
                .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                .padding(.horizontal, Spacing.screenPadding)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
}
