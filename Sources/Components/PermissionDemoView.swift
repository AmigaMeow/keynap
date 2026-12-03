import SwiftUI

/// Simulated macOS System Settings window with continuous "Off → On" toggle loop,
/// merged cleanly with the concise permission steps inside a single InsetGroupedCard.
struct PermissionDemoView: View {
    @State private var isSwitchOn: Bool = false
    @State private var animTimer: Timer? = nil

    private var reduceMotion: Bool { QPAnimation.reduceMotion }
    private var displayedOn: Bool { reduceMotion ? true : isSwitchOn }

    var body: some View {
        InsetGroupedCard(horizontalPadding: 14, verticalPadding: 14) {
            // Miniature System Settings window frame
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    Circle().fill(QPColor.divider).frame(width: 6, height: 6)
                    Circle().fill(QPColor.divider).frame(width: 6, height: 6)
                    Circle().fill(QPColor.divider).frame(width: 6, height: 6)

                    Text(L10n.demoSettingsPaneTitle)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(QPColor.textMuted)
                        .lineLimit(1)
                        .padding(.leading, 4)

                    Spacer()
                }

                // Simulated Keynap toggle row with continuous Off → On animation
                HStack(spacing: 9) {
                    BrandMarkView(size: 24)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(L10n.appTitle)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(QPColor.textPrimary)
                        Text(displayedOn ? L10n.demoRowAllowed : L10n.demoRowWaiting)
                            .font(.system(size: 10, weight: .regular))
                            .foregroundColor(displayedOn ? QPColor.brandPrimary : QPColor.textMuted)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    ZStack(alignment: displayedOn ? .trailing : .leading) {
                        Capsule(style: .continuous)
                            .fill(displayedOn ? QPColor.brandPrimary : QPColor.divider)
                            .frame(width: 32, height: 18)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 14, height: 14)
                            .shadow(color: Color.black.opacity(0.18), radius: 1, x: 0, y: 0.5)
                            .padding(2)
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: displayedOn)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous)
                        .fill(QPColor.bgCard)
                        .overlay(
                            RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous)
                                .stroke(displayedOn ? QPColor.brandPrimary.opacity(0.65) : QPColor.divider, lineWidth: displayedOn ? 1.2 : 0.8)
                        )
                )
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .fill(QPColor.bgSubtle.opacity(0.75))
            )

            InsetGroupedDivider(verticalPadding: 12)

            // Merged concise steps directly underneath
            VStack(alignment: .leading, spacing: 8) {
                mergedStep("1", L10n.guideStep1)
                mergedStep("2", L10n.guideStep2)
            }
        }
        .onAppear { startLoopIfNeeded() }
        .onDisappear { stopLoop() }
    }

    private func mergedStep(_ num: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(num)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .foregroundColor(QPColor.brandPrimary)
                .frame(width: 17, height: 17)
                .background(Circle().fill(QPColor.brandSurface))
                .padding(.top, 1)

            Text(text)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(QPColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(1.5)
        }
    }

    private func startLoopIfNeeded() {
        guard !reduceMotion else { return }
        stopLoop()
        isSwitchOn = false
        animTimer = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: true) { _ in
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.35)) {
                    self.isSwitchOn.toggle()
                }
            }
        }
    }

    private func stopLoop() {
        animTimer?.invalidate()
        animTimer = nil
    }
}
