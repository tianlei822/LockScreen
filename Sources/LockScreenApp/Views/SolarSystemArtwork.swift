import LockScreenCore
import SwiftUI

struct SolarSystemArtwork: View {
  let isActivated: Bool
  let onActivate: () -> Void
  @Environment(\.ritualAnimationsPaused) private var ritualAnimationsPaused
  @Environment(\.ritualMotionReduced) private var ritualMotionReduced
  @State private var exitStartedAt: Date?
  @State private var hoverLocation: CGPoint?

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let center = CGPoint(x: size.width * 0.5, y: size.height * 0.56)

      ZStack {
        RitualArtwork.stars.background(size: size)
          .opacity(isActivated ? 0 : 1)

        TimelineView(
          .animation(
            minimumInterval: 1 / 60,
            paused: RitualMotionPolicy.pausesVisualEffects(
              renderingPaused: ritualAnimationsPaused,
              reduceMotion: ritualMotionReduced
            )
          )
        ) { timeline in
          let time = timeline.date.timeIntervalSinceReferenceDate
          let exitProgress = min(
            1,
            max(0, exitStartedAt.map { timeline.date.timeIntervalSince($0) / 1.35 } ?? 0)
          )

          // A planet can orbit out from under a stationary pointer.
          let focus = hoverLocation.flatMap { point in
            SolarOrbitCanvas(time: time, center: center, planetDepth: .inFrontOfSun)
              .planet(at: point, size: size)
          }
          orbitScene(size: size, time: time, exitProgress: exitProgress, focus: focus)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
              switch phase {
              case .active(let point):
                hoverLocation = isActivated ? nil : point
              case .ended:
                hoverLocation = nil
              }
            }
        }
        .opacity(isActivated && ritualMotionReduced ? 0 : 1)

        VStack {
          Spacer()
          HStack(spacing: 14) {
            Rectangle()
              .fill(Color.white.opacity(0.24))
              .frame(width: 44, height: 1)
            Text(L10n.text("DOUBLE-CLICK THE SUN TO UNLOCK"))
              .font(.system(size: 10, weight: .medium, design: .monospaced))
              .tracking(2.8)
            Rectangle()
              .fill(Color.white.opacity(0.24))
              .frame(width: 44, height: 1)
          }
          .foregroundStyle(Color.white.opacity(0.68))
          .padding(.bottom, max(48, size.height * 0.07))
          .opacity(isActivated ? 0 : 1)
          .accessibilityHidden(true)
        }
      }
      .background(
        RadialGradient(
          colors: [
            Color(red: 0.055, green: 0.075, blue: 0.14),
            Color(red: 0.008, green: 0.014, blue: 0.038),
            .black,
          ],
          center: UnitPoint(x: 0.5, y: 0.56),
          startRadius: 0,
          endRadius: max(size.width, size.height) * 0.74
        )
      )
    }
    .onChange(of: isActivated) { _, activated in
      hoverLocation = nil
      exitStartedAt = activated ? Date() : nil
    }
    .animation(.easeOut(duration: ritualMotionReduced ? 0.18 : 0.28), value: isActivated)
  }

  func orbitScene(size: CGSize, time: TimeInterval, exitProgress: Double, focus: String?)
    -> some View
  {
    let unit = min(size.width, size.height)
    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.56)
    let foreground = SolarOrbitCanvas(
      time: time, center: center, planetDepth: .inFrontOfSun, focus: focus)
    return ZStack {
      SolarOrbitCanvas(time: time, center: center, planetDepth: .behindSun, focus: focus)
        .opacity(max(0, 1 - exitProgress * 1.08))
        .scaleEffect(1 + exitProgress * 0.16, anchor: .center)
        .blur(radius: exitProgress * 13)

      SolarWarpExitCanvas(
        center: center,
        progress: exitProgress
      )

      SolarUnlockSun(
        diameter: unit * 0.14,
        time: time,
        exitProgress: exitProgress,
        onActivate: onActivate
      )
      .position(center)

      foreground
        .opacity(max(0, 1 - exitProgress * 1.08))
        .scaleEffect(1 + exitProgress * 0.16, anchor: .center)
        .blur(radius: exitProgress * 13)
        .allowsHitTesting(false)
    }
  }
}

private struct SolarUnlockSun: View {
  let diameter: CGFloat
  let time: TimeInterval
  let exitProgress: Double
  let onActivate: () -> Void
  @State private var isHovering = false

  var body: some View {
    let pulse = 1 + sin(time * 1.7) * 0.025
    let contraction = min(1, exitProgress / 0.16) * 0.16
    let expansion = max(0, (exitProgress - 0.16) / 0.84)
    let exitScale = 1 - contraction + expansion * 2.35
    let exitOpacity = 1 - max(0, (exitProgress - 0.6) / 0.4)

    ZStack {
      RadialGradient(
        colors: [Color.orange.opacity(0.38), Color.orange.opacity(0.13), .clear],
        center: .center, startRadius: diameter * 0.45, endRadius: diameter * 1.45
      )
      .frame(width: diameter * 2.9, height: diameter * 2.9)

      if let corona = RitualArtwork.corona.image {
        // The painted limb spans 58% of the texture. Keep it behind the disc.
        Image(nsImage: corona)
          .resizable()
          .interpolation(.high)
          .frame(width: diameter * 1.74, height: diameter * 1.74)
          .offset(x: diameter * 0.006, y: diameter * 0.022)
          .rotationEffect(.radians((time * 0.023).truncatingRemainder(dividingBy: 2 * .pi)))
          .blendMode(.screen)
      }

      SolarProminences(time: time)
        .frame(width: diameter * 2, height: diameter * 2)

      Circle()
        .fill(
          RadialGradient(
            colors: [
              .white,
              Color(red: 1, green: 0.9, blue: 0.32),
              Color(red: 1, green: 0.47, blue: 0.07),
              Color(red: 0.72, green: 0.12, blue: 0.02),
            ],
            center: UnitPoint(x: 0.36, y: 0.32),
            startRadius: 0,
            endRadius: diameter * 0.62
          )
        )
        .overlay {
          SolarGranulationCanvas(time: time)
            .clipShape(Circle())
        }
        .overlay {
          Circle()
            .stroke(Color.white.opacity(isHovering ? 0.82 : 0), lineWidth: 1)
            .padding(-8)
        }
        .shadow(color: Color.orange.opacity(0.9), radius: isHovering ? 34 : 22)
        .frame(width: diameter, height: diameter)
    }
    .frame(width: diameter * 2, height: diameter * 2)
    .contentShape(Circle())
    .scaleEffect(exitProgress > 0 ? exitScale : pulse * (isHovering ? 1.06 : 1))
    .opacity(exitOpacity)
    .allowsHitTesting(exitProgress == 0)
    .onHover { isHovering = $0 }
    .onTapGesture(count: 2) {
      onActivate()
    }
    .accessibilityRepresentation {
      Button(L10n.text("Sun — double-click to unlock"), action: onActivate)
    }
    .help(L10n.text("Double-click the sun to unlock"))
  }
}

private struct SolarWarpExitCanvas: View {
  let center: CGPoint
  let progress: Double

  var body: some View {
    Canvas(opaque: false, rendersAsynchronously: true) { context, size in
      guard progress > 0 else { return }

      let unit = min(size.width, size.height)
      let visibility = sin(progress * .pi)
      let acceleration = pow(progress, 1.7)

      for index in 0..<72 {
        let seed = Double(index + 1_307)
        let angle = Double(detailHash(seed * 2.71)) * 2 * Double.pi
        let direction = CGVector(dx: cos(angle), dy: sin(angle))
        let baseDistance = unit * (0.06 + detailHash(seed * 4.9) * 0.38)
        let startDistance = baseDistance * (0.82 + progress * 0.32)
        let length =
          unit
          * (0.008 + acceleration * (0.045 + detailHash(seed * 7.3) * 0.12))
        let start = CGPoint(
          x: center.x + direction.dx * startDistance,
          y: center.y + direction.dy * startDistance
        )
        let end = CGPoint(
          x: start.x + direction.dx * length,
          y: start.y + direction.dy * length
        )

        var streak = Path()
        streak.move(to: start)
        streak.addLine(to: end)
        let warmth = index.isMultiple(of: 7)
        context.stroke(
          streak,
          with: .linearGradient(
            Gradient(colors: [
              Color.white.opacity(0.04),
              (warmth ? Color.orange : Color.cyan).opacity(visibility * 0.72),
              Color.white.opacity(visibility * 0.9),
            ]),
            startPoint: start,
            endPoint: end
          ),
          style: StrokeStyle(
            lineWidth: 0.35 + detailHash(seed * 11.2) * 1.15 + acceleration * 0.6,
            lineCap: .round
          )
        )
      }

      for ring in 0..<3 {
        let delayed = max(0, min(1, progress * 1.35 - Double(ring) * 0.16))
        let radius = unit * (0.04 + delayed * (0.34 + Double(ring) * 0.08))
        context.stroke(
          Path(
            ellipseIn: CGRect(
              x: center.x - radius,
              y: center.y - radius,
              width: radius * 2,
              height: radius * 2
            )
          ),
          with: .color(
            Color(red: 0.58, green: 0.82, blue: 1)
              .opacity((1 - delayed) * (0.42 - Double(ring) * 0.08))
          ),
          lineWidth: 0.7 + CGFloat(ring) * 0.35
        )
      }

      let flash = max(0, 1 - abs(progress - 0.38) / 0.28)
      var bloom = context
      bloom.addFilter(.blur(radius: unit * 0.025))
      let bloomRadius = unit * (0.06 + progress * 0.18)
      bloom.fill(
        Path(
          ellipseIn: CGRect(
            x: center.x - bloomRadius,
            y: center.y - bloomRadius,
            width: bloomRadius * 2,
            height: bloomRadius * 2
          )
        ),
        with: .radialGradient(
          Gradient(colors: [
            Color.white.opacity(flash * 0.8),
            Color.orange.opacity(flash * 0.28),
            .clear,
          ]),
          center: center,
          startRadius: 0,
          endRadius: bloomRadius
        )
      )
    }
    .accessibilityHidden(true)
  }
}

private struct SolarProminences: View {
  let time: TimeInterval

  var body: some View {
    Canvas { context, size in
      let r = size.width * 0.25
      context.translateBy(x: size.width * 0.5, y: size.height * 0.5)
      context.blendMode = .plusLighter
      for index in 0..<28 {
        let seed = Double(index + 1)
        let age = (time * (0.12 + detailHash(seed) * 0.21) + seed * 0.618)
          .truncatingRemainder(dividingBy: 1)
        let lift = sin(.pi * age)
        let height = r * lift * (0.08 + 0.26 * detailHash(seed * 2.7))
        var loop = context
        loop.rotate(by: .radians(seed * 2.4 + time * 0.023))
        for strand in 0..<4 {
          let width = r * (0.035 + Double(strand) * 0.013)
          var arc = Path()
          arc.move(to: CGPoint(x: -width, y: -r * 0.97))
          arc.addCurve(
            to: CGPoint(x: width, y: -r * 0.97),
            control1: CGPoint(x: -width * 2.2, y: -r - height),
            control2: CGPoint(x: width * 2.5 + height * 0.5, y: -r - height * 1.22))
          loop.stroke(
            arc, with: .color(Color.orange.opacity(lift * 0.46)),
            lineWidth: max(0.35, r * 0.008))
        }
      }
    }
  }
}

private struct SolarGranulationCanvas: View {
  let time: TimeInterval

  var body: some View {
    Canvas(opaque: false, rendersAsynchronously: SolarOrbitRenderPolicy.rendersAsynchronously) {
      context, size in
      let radius = min(size.width, size.height) * 0.5
      let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)

      if let image = SolarPlanetTextureRenderer.image(
        name: "Sun", spin: time * 0.045, light: SIMD3(0, 0, 1), diameter: size.width
      ) {
        context.draw(Image(decorative: image, scale: 1), in: CGRect(origin: .zero, size: size))
        return
      }

      for index in 0..<58 {
        let seed = Double(index + 1)
        let angle = detailHash(seed * 4.13) * 2 * Double.pi + time * 0.018
        let distance = sqrt(detailHash(seed * 7.71)) * radius * 0.86
        let point = CGPoint(
          x: center.x + cos(angle) * distance,
          y: center.y + sin(angle) * distance
        )
        let width = radius * (0.045 + detailHash(seed * 11.9) * 0.1)
        let height = width * (0.4 + detailHash(seed * 2.3) * 0.45)
        let shimmer = 0.5 + 0.5 * sin(time * 0.8 + seed * 1.7)
        context.fill(
          Path(
            ellipseIn: CGRect(
              x: point.x - width * 0.5,
              y: point.y - height * 0.5,
              width: width,
              height: height
            )
          ),
          with: .color(Color.yellow.opacity(0.08 + shimmer * 0.12))
        )
      }

      for index in 0..<3 {
        let drift = sin(time * 0.12 + Double(index) * 2.1) * radius * 0.08
        let spotRadius = radius * (0.05 + CGFloat(index) * 0.012)
        let point = CGPoint(
          x: center.x + radius * (-0.28 + CGFloat(index) * 0.29) + drift,
          y: center.y + radius * (index.isMultiple(of: 2) ? 0.18 : -0.23)
        )
        context.fill(
          Path(
            ellipseIn: CGRect(
              x: point.x - spotRadius,
              y: point.y - spotRadius * 0.52,
              width: spotRadius * 2,
              height: spotRadius * 1.04
            )
          ),
          with: .color(Color(red: 0.35, green: 0.06, blue: 0.015).opacity(0.42))
        )
      }
    }
  }
}
