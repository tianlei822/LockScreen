import LockScreenCore
import SwiftUI

struct FormationEnvironment: View {
  let trajectory: FormationTrajectory
  let time: TimeInterval
  let energy: Double
  let isActivated: Bool

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      switch trajectory {
      case .circle:
        let cycle = FivePhaseCycleState(time: time)
        let mix = cycle.opacity(for: cycle.next)
        ZStack {
          if cycle.current.setting.image != nil {
            // Keep the outgoing scene opaque beneath the dissolve.
            world(cycle.current.setting, size)
            if mix > 0 {
              world(cycle.next.setting, size).opacity(mix)
            }
          } else {
            FivePhaseAnimeBackdrop(time: time, energy: energy, isActivated: isActivated)
          }
        }
      case .infinity:
        // Keep both the moon and the temple visible on 16:10 notebook screens.
        let width = max(size.width, min(size.width * 1.12, size.height * 1672 / 941))
        world(.baguaVale, CGSize(width: width, height: size.height))
          .frame(width: width, height: size.height)
          .scaleEffect(x: size.width / max(1, width), y: 1)
          .position(x: size.width / 2, y: size.height / 2)
      case .triangle:
        RitualArtwork.clouds.background(size: size)
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  private func world(_ setting: RitualArtwork, _ size: CGSize) -> some View {
    let daylight = setting == .baguaVale ? 0.5 - 0.5 * cos(time * .pi / 8) : 0
    return ZStack {
      setting.background(size: size)
      if daylight > 0 {
        RitualArtwork.baguaDawn.background(size: size).opacity(daylight)
      }
      Canvas { context, _ in
        let scale = max(size.width / 1672, size.height / 941)
        context.translateBy(x: (size.width - 1672 * scale) / 2, y: (size.height - 941 * scale) / 2)
        context.scaleBy(x: scale, y: scale)
        context.blendMode = .screen
        // Paint in the same coordinates as the cropped background.
        if setting == .baguaVale {
          for i in 0..<48 {
            let seed = Double(i)
            let phase = (seed * 0.618 + time * 0.83).truncatingRemainder(dividingBy: 1)
            let x = 1540 + 68 * detailHash(seed) - phase * 78
            let y = 381 + phase * phase * 333
            var thread = Path()
            thread.move(to: CGPoint(x: x, y: y))
            thread.addLine(to: CGPoint(x: x - 6, y: y + 18 + 52 * phase))
            context.stroke(
              thread, with: .color(.white.opacity(0.43 * sin(phase * .pi))), lineWidth: 1.6)
          }
        }
        if setting == .baguaVale || setting == .tide {
          for i in 0..<120 {
            let seed = Double(i)
            let x = 1672 * detailHash(seed + 5) + 32 * sin(time + seed)
            let y = 790 + detailHash(seed * 2.3) * 148 + 4 * sin(time * 2 + seed)
            let shimmer = max(0, sin(time * 1.9 + seed))
            context.fill(
              Path(ellipseIn: CGRect(x: x, y: y, width: 48 * shimmer, height: 2)),
              with: .color(
                (daylight > detailHash(seed) ? Color.orange : .cyan).opacity(0.48 * shimmer)))
          }
        }
        if setting == .baguaVale || setting == .stoneSea {
          for i in 0..<12 {
            var cloud = context
            let seed = Double(i)
            cloud.translateBy(
              x: seed * 152 + 130 * sin(time * 0.26 + seed),
              y: 743 + 55 * sin(seed * 7 + time * 0.4))
            cloud.scaleBy(x: 1, y: 0.18)
            let tint: Color = setting == .baguaVale ? .cyan : .orange
            cloud.fill(
              Path(ellipseIn: CGRect(x: -260, y: -260, width: 520, height: 520)),
              with: .radialGradient(
                Gradient(colors: [tint.opacity(0.25), .clear]),
                center: .zero, startRadius: 0, endRadius: 260))
          }
        }
        for i in 0..<(setting == .baguaVale ? 20 : 116) {
          let seed = Double(i + 1)
          let speed = detailHash(seed)
          let progress = (time * (0.09 + speed * 0.19) + seed * 0.618).truncatingRemainder(
            dividingBy: 1)
          let side = i.isMultiple(of: 2) ? 1.0 : -1.0
          let edge = side > 0 ? 0.0 : 1672.0
          let spread = detailHash(seed * 3.8)
          let sway = sin(seed + time * 1.5)
          let x = edge + side * (540 * spread + 48 * sway)
          var ink = context
          ink.opacity = sin(.pi * progress) * (isActivated ? 1 : 0.74 + energy * 0.25)
          switch setting {
          case .grove:
            ink.translateBy(x: x, y: progress * 941)
            ink.rotate(by: .radians(seed + time * 1.7))
            ink.scaleBy(x: 0.2 + abs(sway), y: 0.5 + speed)
            var leaf = Path()
            leaf.move(to: CGPoint(x: 0, y: -11))
            leaf.addQuadCurve(to: CGPoint(x: 0, y: 11), control: CGPoint(x: -9, y: 3))
            leaf.addQuadCurve(to: CGPoint(x: 0, y: -11), control: CGPoint(x: 8, y: -4))
            ink.fill(
              leaf, with: .color(i % 3 == 0 ? .yellow : Color(red: 0.56, green: 0.85, blue: 0.26)))
          case .tide:
            ink.translateBy(x: x - side * 180 * progress, y: progress * 941)
            ink.rotate(by: .degrees(side * 13))
            ink.fill(
              Path(ellipseIn: CGRect(x: 0, y: 0, width: 1.7, height: 14 + 23 * speed)),
              with: .color(.cyan.opacity(0.65)))
          case .baguaVale:
            ink.opacity *= 1 - daylight * 0.78
            ink.translateBy(x: x, y: 820 - 780 * progress)
            ink.rotate(by: .degrees(sway * 9))
            ink.scaleBy(x: 0.35 + speed, y: 0.35 + speed)
            ink.fill(
              Path(ellipseIn: CGRect(x: -44, y: -44, width: 88, height: 88)),
              with: .radialGradient(
                Gradient(colors: [.orange, .clear]), center: .zero, startRadius: 1, endRadius: 44))
            ink.fill(
              Path(roundedRect: CGRect(x: -7, y: -11, width: 14, height: 22), cornerRadius: 5),
              with: .linearGradient(
                Gradient(colors: [.red, .orange, .yellow, .white]),
                startPoint: CGPoint(x: 0, y: -11), endPoint: CGPoint(x: 0, y: 11)))
          default:
            let furnace = setting == .foundry
            ink.translateBy(
              x: furnace ? edge + side * (114 + (spread - 0.5) * 320 * progress + 25 * sway) : x,
              y: (furnace ? 755 : 940) - progress * (setting == .stoneSea ? 390 : 720))
            ink.rotate(by: .radians(sway * 0.6))
            ink.fill(
              Path(ellipseIn: CGRect(x: -2, y: 0, width: 2 + 3 * speed, height: 3 + speed * 12)),
              with: .color(i % 3 == 0 ? .yellow : .orange))
          }
        }
      }
    }
  }
}
