import LockScreenCore
import SwiftUI

struct ElementalPortrait: View {
  let element: FivePhaseElement
  let image: NSImage
  let time: TimeInterval
  let energy: Double

  var body: some View {
    ZStack {
      if element == .fire, let head = RitualArtwork.dragonHead.image {
        FireDragon(time: time, head: head)
      } else {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .rotationEffect(.radians(element == .water ? -time * 0.68 : 0))
      }

      Canvas { context, size in
        let unit = min(size.width, size.height)
        context.scaleBy(x: unit, y: unit)
        context.blendMode = .plusLighter
        switch element {
        case .fire:
          break
        case .metal:
          incense(context)
          // Highlights travel across the lip and the two repoussé eyes.
          for x in [0.382, 0.612] {
            glow(context, x, 0.58, 0.065, .yellow, 0.48 + 0.44 * cos(time * 3))
          }
          glow(context, 0.5 + sin(time * 2) * 0.246, 0.397, 0.088, .yellow, 0.68)
          glow(context, 0.49, 0.384, 0.2, .mint, 0.32 + 0.18 * sin(time * 3))
        case .earth:
          cloudBanks(context)
          for index in 0..<5 {
            let t = time * 0.42 + Double(index)
            glow(context, 0.45 + 0.2 * sin(t), 0.57 + 0.15 * cos(t), 0.21, .orange, 0.19)
          }
        case .wood:
          growingShoots(context)
          driftingLeaves(context)
        case .water:
          spray(context)
        }

        for index in 0..<48 {
          let seed = Double(index + 7)
          let offset = detailHash(seed * 3.7)
          let age = (time * (0.23 + offset * 0.35) + seed * 0.618).truncatingRemainder(
            dividingBy: 1)
          let fade = sin(.pi * age) * (0.6 + energy * 0.4)
          let spread = detailHash(seed * 5.1) - 0.5
          let drift = sin(time * 2 + seed) * 0.04
          let point: CGPoint
          switch element {
          case .fire:
            let pearl = DragonPose(time: time).pearl
            point = CGPoint(
              x: pearl.x / 1000 + spread * age * 0.78 + drift, y: pearl.y / 1000 - age * 0.55)
          case .metal:
            point = CGPoint(x: 0.49 + spread * 0.3 + drift, y: 0.39 - age * 0.38)
          case .wood:
            point = CGPoint(x: 0.5 + spread * 0.88 + drift, y: 0.82 - age * 0.73 + drift)
          case .water:
            let angle = seed * 2.4 + time * 0.74
            let r = 0.36 + 0.2 * age + spread * 0.12
            point = CGPoint(x: 0.5 + cos(angle) * r, y: 0.5 + sin(angle) * r)
          case .earth:
            point = CGPoint(x: 0.5 + spread * 0.87, y: 0.42 + age * age * 0.53)
          }
          let color: Color = index.isMultiple(of: 3) ? .white : element.color
          glow(context, point.x, point.y, 0.009 + offset * 0.023, color, fade)
          glow(context, point.x, point.y, 0.003 + offset * 0.005, .white, fade)
        }
      }
    }
    .blendMode(.screen)
    .accessibilityHidden(true)
  }

  private func incense(_ context: GraphicsContext) {
    for i in 0..<9 {
      var thread = Path()
      for step in 0...36 {
        let t = Double(step) / 36
        let wave = sin(t * 11 - time * 2.3 + Double(i) * 0.15)
        let p = CGPoint(x: 0.49 + t * (wave * 0.12 + 0.05 * cos(time + t * 4)), y: 0.39 - t * 0.38)
        step == 0 ? thread.move(to: p) : thread.addLine(to: p)
      }
      context.stroke(
        thread,
        with: .linearGradient(
          Gradient(colors: [.mint.opacity(0.34), .clear]),
          startPoint: CGPoint(x: 0.49, y: 0.39), endPoint: CGPoint(x: 0.49, y: 0.01)),
        lineWidth: 0.003)
    }
  }

  private func cloudBanks(_ context: GraphicsContext) {
    for i in 0..<20 {
      let seed = Double(i)
      let age = (seed * 0.618 + time * 0.33).truncatingRemainder(dividingBy: 1)
      let x = 0.09 + 0.82 * age
      let y = 0.36 + 0.42 * detailHash(seed) + 0.036 * sin(seed + age * 8)
      var cloud = context
      cloud.translateBy(x: x, y: y)
      cloud.scaleBy(x: 1, y: 0.23 + 0.12 * detailHash(seed + 5))
      glow(cloud, 0, 0, 0.18, .orange, 0.37 * sin(age * .pi))
      glow(cloud, -0.05, 0.04, 0.14, .white, 0.28 * sin(age * .pi))
    }
  }

  private func growingShoots(_ context: GraphicsContext) {
    let age = (time * 0.43).truncatingRemainder(dividingBy: 1)
    var trunk = Path()
    trunk.move(to: CGPoint(x: 0.5, y: 0.77))
    trunk.addCurve(
      to: CGPoint(x: 0.44, y: 0.52), control1: CGPoint(x: 0.58, y: 0.62),
      control2: CGPoint(x: 0.4, y: 0.6))
    trunk.addCurve(
      to: CGPoint(x: 0.48, y: 0.32), control1: CGPoint(x: 0.45, y: 0.46),
      control2: CGPoint(x: 0.67, y: 0.42))
    let segment = trunk.trimmedPath(from: max(0, age * 1.45 - 0.45), to: min(1, age * 1.45))
    context.stroke(segment, with: .color(.yellow.opacity(0.6)), lineWidth: 0.008)
    if let tip = segment.currentPoint {
      glow(context, tip.x, tip.y, 0.109, .orange, 0.78 * sin(age * .pi))
    }
    let buds = [(0.58, 0.14), (0.59, 0.39), (0.41, 0.53), (0.29, 0.27), (0.77, 0.41)]
    for (index, bud) in buds.enumerated() {
      let phase = time * 2.7 - Double(index)
      let growth = 0.67 + 0.3 * sin(phase)
      for side in [-1.0, 1.0] {
        var shoot = context
        shoot.translateBy(x: bud.0, y: bud.1)
        shoot.rotate(by: .radians(side * (0.52 + 0.35 * growth) + 0.2 * sin(phase)))
        shoot.scaleBy(x: growth, y: growth)
        var leaf = Path()
        leaf.move(to: .zero)
        leaf.addQuadCurve(to: CGPoint(x: 0, y: -0.104), control: CGPoint(x: 0.047, y: -0.033))
        leaf.addQuadCurve(to: .zero, control: CGPoint(x: -0.033, y: -0.039))
        shoot.fill(
          leaf,
          with: .linearGradient(
            Gradient(colors: [.green, .yellow]), startPoint: .zero,
            endPoint: CGPoint(x: 0, y: -0.104)))
        shoot.opacity = 0.68
        shoot.stroke(leaf, with: .color(.yellow), lineWidth: 0.002)
      }
    }
  }

  private func driftingLeaves(_ context: GraphicsContext) {
    for i in 0..<9 {
      let seed = Double(i)
      let t = (time * 0.32 + seed * 0.618).truncatingRemainder(dividingBy: 1)
      var leaf = context
      let base = i.isMultiple(of: 2) ? 0.23 : 0.78
      leaf.translateBy(x: base + 0.12 * sin(seed + t * 6), y: 0.3 + t * 0.6)
      leaf.rotate(by: .radians(seed + t * 5))
      leaf.scaleBy(x: 0.3 + 0.7 * abs(cos(seed + t * 8)), y: 1)
      var path = Path()
      path.move(to: CGPoint(x: 0, y: -0.026))
      path.addQuadCurve(to: CGPoint(x: 0, y: 0.026), control: CGPoint(x: 0.022, y: 0.005))
      path.addQuadCurve(to: CGPoint(x: 0, y: -0.026), control: CGPoint(x: -0.019, y: -0.005))
      leaf.opacity = 0.85 * sin(t * .pi)
      leaf.fill(
        path,
        with: .linearGradient(
          Gradient(colors: [.yellow, .green, .mint]),
          startPoint: CGPoint(x: 0, y: -0.026), endPoint: CGPoint(x: 0, y: 0.026)))
    }
  }

  private func spray(_ context: GraphicsContext) {
    for i in 0..<16 {
      let seed = Double(i)
      let age = (time * 0.6 + seed * 0.618).truncatingRemainder(dividingBy: 1)
      let theta = seed * 2.4 + age * 1.8
      var arc = Path()
      arc.addArc(
        center: CGPoint(x: 0.5, y: 0.5), radius: 0.4 + age * 0.09,
        startAngle: .radians(theta), endAngle: .radians(theta + 0.34 * sin(.pi * age)),
        clockwise: false)
      context.stroke(arc, with: .color(.cyan.opacity(0.76 * sin(.pi * age))), lineWidth: 0.003)
    }
  }

  private func glow(
    _ context: GraphicsContext, _ x: Double, _ y: Double,
    _ radius: CGFloat, _ tint: Color, _ opacity: Double
  ) {
    context.fill(
      Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
      with: .radialGradient(
        Gradient(colors: [tint.opacity(opacity), .clear]),
        center: CGPoint(x: x, y: y), startRadius: 0, endRadius: radius
      )
    )
  }
}
