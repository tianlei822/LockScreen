import LockScreenCore
import SwiftUI

struct VaultDoorArtwork: View {
  private let graphite = Color(red: 0.025, green: 0.031, blue: 0.036)
  private let steel = Color(red: 0.18, green: 0.21, blue: 0.22)
  private let amber = ThemePalette.vault.accent
  @Environment(\.ritualAnimationsPaused) private var ritualAnimationsPaused
  @Environment(\.ritualMotionReduced) private var ritualMotionReduced

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      // Follow the inner brass lip in the original 1672 × 941 painting.
      let scale = max(size.width / 1672, size.height / 941)
      ZStack {
        LinearGradient(
          colors: [graphite, steel.opacity(0.86), graphite],
          startPoint: .topLeading,
          endPoint: .bottomTrailing
        )
        RitualArtwork.vaultSatin.background(size: size)
          .overlay(Color.black.opacity(0.09))

        TimelineView(
          .animation(
            minimumInterval: 1 / 20,
            paused: RitualMotionPolicy.pausesVisualEffects(
              renderingPaused: ritualAnimationsPaused, reduceMotion: ritualMotionReduced)
          )
        ) { timeline in
          dial(time: timeline.date.timeIntervalSinceReferenceDate, diameter: 790 * scale)
            .offset(x: -9 * scale, y: -5 * scale)
        }
      }
    }
  }

  private func dial(time: TimeInterval, diameter: CGFloat) -> some View {
    ZStack {
      Circle()
        .stroke(
          amber.opacity(0.28),
          style: StrokeStyle(
            lineWidth: 3, lineCap: .round, dash: [1, max(1, diameter * .pi / 120 - 1)]))
      Circle()
        .stroke(
          amber.opacity(0.45),
          style: StrokeStyle(
            lineWidth: 7, lineCap: .round, dash: [2, max(1, diameter * .pi / 24 - 2)]))
      Circle()
        .trim(from: 0, to: 0.18)
        .stroke(
          AngularGradient(
            colors: [.clear, amber.opacity(0.8), .clear], center: .center,
            startAngle: .zero, endAngle: .degrees(65)), lineWidth: 2
        )
        .shadow(color: amber, radius: 5)
        .padding(10)
        .rotationEffect(.degrees(time * 8))
    }
    .frame(width: diameter, height: diameter)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
