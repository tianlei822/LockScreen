import LockScreenCore
import SwiftUI

/// Plays one elemental discipline at a time, cross-fading into the next phase.
struct FivePhaseCycleField: View, Equatable {
  let diameter: CGFloat
  let time: TimeInterval
  let energy: Double

  nonisolated private static let frameRate = 24.0

  nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
    floor(lhs.time * frameRate) == floor(rhs.time * frameRate)
      && lhs.diameter == rhs.diameter
      && lhs.energy == rhs.energy
  }

  var body: some View {
    let cycle = FivePhaseCycleState(time: time)

    let active = cycle.opacity(for: cycle.next) > 0.5 ? cycle.next : cycle.current

    ZStack {
      if let image = cycle.current.artwork.image {
        let style = cycle.traceStyle
        RadialGradient(
          stops: [
            .init(color: .black.opacity(0.38), location: 0),
            .init(color: style.primary.opacity(0.045 + 0.035 * energy), location: 0.53),
            .init(color: style.primary.opacity(0.12 + 0.08 * energy), location: 0.77),
            .init(color: .clear, location: 1),
          ], center: .center, startRadius: 0, endRadius: diameter * 0.49)
        phaseFilaments(style: style)
        portrait(cycle.current, image: image, opacity: cycle.opacity(for: cycle.current))
        if cycle.opacity(for: cycle.next) > 0, let next = cycle.next.artwork.image {
          portrait(cycle.next, image: next, opacity: cycle.opacity(for: cycle.next))
        }
        let mix = cycle.opacity(for: cycle.next)
        if mix > 0 {
          // Let one silhouette recede before the next appears. The rim and
          // reflected light stay continuous through the exchange.
          let intensity = pow(4 * mix * (1 - mix), 2)
          RadialGradient(
            colors: [style.flare.opacity(0.65), style.secondary.opacity(0.2), .clear],
            center: .center, startRadius: 0, endRadius: diameter * 0.24
          )
          .opacity(intensity)
          .blendMode(.screen)
        }
        ForEach(FivePhaseElement.allCases) { element in
          seal(element, cycle: cycle)
        }
      } else {
        Text(verbatim: active.glyph)
          .font(.custom("STKaiti", size: diameter * 0.24))
          .foregroundStyle(active.color)
      }
    }
    .frame(width: diameter, height: diameter)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      L10n.format("Five Phases cycle, %@ active", active.accessibilityName)
    )
  }

  private func portrait(_ element: FivePhaseElement, image: NSImage, opacity: Double) -> some View {
    let side = diameter * (element == .fire ? 0.59 : 0.6)
    let speed: Double =
      switch element {
      case .water: -10
      case .fire: 8
      case .wood: 3.8
      case .earth: 1.8
      case .metal: -2.8
      }
    return ZStack {
      if let halo = element.halo.image {
        Image(nsImage: halo)
          .resizable().interpolation(.high)
          .frame(width: diameter * 0.925, height: diameter * 0.925)
          .rotationEffect(
            .degrees((time * speed + energy * 9).truncatingRemainder(dividingBy: 360))
          )
          .opacity(opacity * (0.83 + energy * 0.17))
          .blendMode(.screen)
      }
      ElementalPortrait(element: element, image: image, time: time, energy: energy)
        .frame(width: side, height: side)
        .opacity(pow(opacity, 2.5))
    }
  }

  private func seal(_ element: FivePhaseElement, cycle: FivePhaseCycleState) -> some View {
    let index = element.rawValue
    let strength = cycle.opacity(for: element)
    let angle = Double(index) * 2 * .pi / 5
    let radius = diameter * 0.394
    let side = diameter * 0.066
    let gold = cycle.traceStyle.secondary
    let dark = Color(red: 0.10, green: 0.062, blue: 0.029)
    return ZStack {
      Circle().fill(dark)
      Circle().fill(
        RadialGradient(
          colors: [element.color.opacity(0.65 * strength), .clear],
          center: .center, startRadius: 0, endRadius: side * 0.64))
      Circle().strokeBorder(
        LinearGradient(
          colors: [.white, gold, dark, gold], startPoint: .topLeading, endPoint: .bottomTrailing),
        lineWidth: side * 0.055)
      Circle().strokeBorder(gold.opacity(0.54), lineWidth: 0.7).padding(side * 0.096)
      Text(verbatim: element.glyph)
        .font(.custom("STKaiti", size: side * 0.61))
        .foregroundStyle(gold)
    }
    .frame(width: side, height: side)
    .scaleEffect(0.9 + strength * 0.29)
    .shadow(color: element.color.opacity(strength * 0.82), radius: side * 0.34)
    .offset(x: cos(angle) * radius, y: sin(angle) * radius)
  }

  /// Five drifting filaments carry the portrait color into the inner gold rim.
  private func phaseFilaments(style: FormationVisualStyle) -> some View {
    Canvas { context, size in
      context.translateBy(x: size.width / 2, y: size.height / 2)
      context.scaleBy(x: diameter, y: diameter)
      context.blendMode = .screen
      for index in 0..<5 {
        let seed = Double(index)
        let phase = seed * 2 * .pi / 5 + time * 0.28
        var thread = Path()
        for step in 0...30 {
          let u = Double(step) / 30
          let angle = phase + u * 0.91
          let wave = 0.02 * sin(seed + time * 1.4 + u * 4)
          let radius = 0.24 + u * 0.17 + wave
          let p = CGPoint(x: radius * cos(angle), y: radius * sin(angle))
          if step == 0 { thread.move(to: p) } else { thread.addLine(to: p) }
        }
        if let end = thread.currentPoint {
          context.stroke(
            thread,
            with: .linearGradient(
              Gradient(colors: [
                .clear, style.primary.opacity(0.34 + energy * 0.36), style.secondary.opacity(0.66),
              ]), startPoint: .zero, endPoint: end), lineWidth: 0.0015)
          let r = 0.028 + 0.009 * sin(seed + time * 2)
          context.fill(
            Path(ellipseIn: CGRect(x: end.x - r, y: end.y - r, width: 2 * r, height: 2 * r)),
            with: .radialGradient(
              Gradient(colors: [style.flare, style.secondary.opacity(0.34), .clear]), center: end,
              startRadius: 0, endRadius: r))
        }
      }
    }
    .allowsHitTesting(false)
  }
}

extension FivePhaseElement {
  fileprivate var glyph: String { ["金", "木", "水", "火", "土"][rawValue] }

  var accessibilityName: String {
    switch self {
    case .wood: L10n.text("Wood")
    case .fire: L10n.text("Fire")
    case .earth: L10n.text("Earth")
    case .metal: L10n.text("Metal")
    case .water: L10n.text("Water")
    }
  }

  var color: Color {
    switch self {
    case .wood: Color(red: 0.34, green: 0.95, blue: 0.48)
    case .fire: Color(red: 0.95, green: 0.18, blue: 0.045)
    case .earth: Color(red: 0.72, green: 0.43, blue: 0.2)
    case .metal: Color(red: 0.42, green: 0.95, blue: 0.7)
    case .water: Color(red: 0.22, green: 0.62, blue: 1)
    }
  }
}
