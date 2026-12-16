import SwiftUI

/// Catmull-Rom through moving joints, in a 1000-unit square. Successive
/// joints lag behind the head. The tail has a longer, faster sweep.
struct DragonPose {
  let time: Double
  var pearl: CGPoint { CGPoint(x: 126 + 46 * cos(time * 2.8), y: 560 + 62 * sin(time * 2.8)) }
  var pitch: Double { -0.17 + 0.22 * sin(time * 2.8 + 1) }
  var joints: [CGPoint] {
    let rest = [
      (367, 294), (552, 245), (755, 251), (817, 406), (654, 550), (417, 611),
      (296, 752), (446, 856), (697, 825), (833, 763), (922, 655),
    ]
    return rest.enumerated().map { i, p in
      let phase = time * 2.8 - Double(i) * 0.67
      let amplitude = i == 0 ? 85.0 : i == 10 ? 73.0 : 49.0
      return CGPoint(
        x: Double(p.0) + amplitude * sin(phase),
        y: Double(p.1) + amplitude * 0.68 * cos(phase) + (i == 10 ? 31 * sin(time * 5) : 0))
    }
  }

  var spine: [CGPoint] {
    let points = joints
    return (0...100).map { index in
      let i = min(index / 10, points.count - 2)
      let t = Double(index) / 10 - Double(i)
      let a = points[max(i - 1, 0)]
      let b = points[i]
      let c = points[i + 1]
      let d = points[min(i + 2, points.count - 1)]
      func interpolate(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
        let m = (c - a) / 2
        let n = (d - b) / 2
        let delta = c - b
        return b + t * (m + t * (3 * delta - 2 * m - n + t * (m + n - 2 * delta)))
      }
      return CGPoint(x: interpolate(a.x, b.x, c.x, d.x), y: interpolate(a.y, b.y, c.y, d.y))
    }
  }
}

struct FireDragon: View {
  let time: Double
  let head: NSImage
  private let gold = Color(red: 1, green: 0.75, blue: 0.26)
  private let scarlet = Color(red: 0.83, green: 0.046, blue: 0.012)
  private let shadow = Color(red: 0.23, green: 0.006, blue: 0.009)

  var body: some View {
    Canvas { context, size in
      let pose = DragonPose(time: time)
      let spine = pose.spine
      context.scaleBy(x: size.width / 1000, y: size.height / 1000)
      let gradient = Gradient(colors: [gold, scarlet, shadow, scarlet, .orange, gold, shadow])
      // Build overlapping sections from the tail forward. The local y-axis is
      // the spine normal so each row of scales bends around the same cross-section.
      let flame = RitualArtwork.dragonPlume.image.map { context.resolve(Image(nsImage: $0)) }
      for surfacePass in [false, true] {
        for i in (1..<spine.count).reversed() {
          let start = spine[i - 1]
          let end = spine[i]
          let dx = end.x - start.x
          let dy = end.y - start.y
          let u = Double(i) / 100
          let r = 7 + 78 * (1 - u * u)
          let length = hypot(dx, dy)
          var joint = context
          joint.translateBy(x: start.x, y: start.y)
          joint.rotate(by: .radians(atan2(dy, dx)))
          if !surfacePass {
            if i.isMultiple(of: 5), let flame {
              var crest = joint
              crest.translateBy(x: -r * 0.22, y: -r * 0.83)
              crest.rotate(by: .radians(-0.24 + 0.2 * sin(time * 4 - u * 20)))
              crest.draw(
                flame, in: CGRect(x: -r * 0.35, y: -r * 0.85, width: r * 2.6, height: r * 1.25))
            }
            if i.isMultiple(of: 2) {
              let flare = 1.27 + 0.16 * sin(time * 5 - u * 28)
              var fin = Path()
              fin.move(to: CGPoint(x: -8, y: -r * 0.8))
              fin.addQuadCurve(
                to: CGPoint(x: r * 1.37, y: -r * flare), control: CGPoint(x: r * 0.42, y: -r))
              fin.addQuadCurve(
                to: CGPoint(x: r * 0.6, y: -r * 0.58), control: CGPoint(x: r * 0.8, y: -r * 1.1))
              joint.fill(
                fin,
                with: .linearGradient(
                  Gradient(colors: [.yellow, .orange, scarlet]),
                  startPoint: CGPoint(x: r, y: -r * flare), endPoint: CGPoint(x: 0, y: -r)))
              joint.stroke(fin, with: .color(gold.opacity(0.76)), lineWidth: 1.6)
            }
            let rect = CGRect(x: -r, y: -r, width: length + 2 * r, height: r * 2)
            joint.fill(
              Path(roundedRect: rect, cornerRadius: r),
              with: .linearGradient(
                gradient,
                startPoint: CGPoint(x: 0, y: -r), endPoint: CGPoint(x: 0, y: r)))
            continue
          }
          if i == 98, let flame {
            var tip = joint
            tip.rotate(by: .radians(0.48))
            tip.draw(flame, in: CGRect(x: -33, y: -54, width: 164, height: 82))
          }
          var scales = Path()
          for row in -3...3 {
            let x = length - (row.isMultiple(of: 2) ? 0 : length * 0.5)
            let y = r * Double(row) * 0.24
            scales.move(to: CGPoint(x: x, y: y - r * 0.125))
            scales.addQuadCurve(
              to: CGPoint(x: x, y: y + r * 0.125), control: CGPoint(x: x + length, y: y))
          }
          joint.stroke(scales, with: .color(shadow.opacity(0.63)), lineWidth: 4.2)
          joint.translateBy(x: -2, y: 0)
          joint.stroke(scales, with: .color(gold.opacity(0.78)), lineWidth: 2.4)
        }
      }
      claw(context, at: spine[32], angle: 0.56 + sin(time * 3) * 0.27, scale: 1)
      claw(context, at: spine[69], angle: -0.43 + sin(time * 3 - 2) * 0.4, scale: 0.68)

      let center = spine[0]
      var face = context
      face.translateBy(x: center.x, y: center.y)
      face.rotate(by: .radians(pose.pitch))
      // The mouth is 24% across and 65% down the standalone head painting.
      let jaw = CGPoint(
        x: center.x - 136 * cos(pose.pitch) - 78 * sin(pose.pitch),
        y: center.y - 136 * sin(pose.pitch) + 78 * cos(pose.pitch))
      face.fill(
        Path(ellipseIn: CGRect(x: -165, y: -140, width: 360, height: 275)),
        with: .radialGradient(
          Gradient(colors: [.black, .black, .clear]), center: .zero, startRadius: 20, endRadius: 185
        ))
      face.blendMode = .screen
      face.draw(Image(nsImage: head), in: CGRect(x: -260, y: -260, width: 520, height: 520))
      breath(context, from: jaw, to: pose.pearl)
    }
  }

  private func claw(_ context: GraphicsContext, at p: CGPoint, angle: Double, scale: CGFloat) {
    var limb = context
    limb.translateBy(x: p.x, y: p.y)
    limb.rotate(by: .radians(angle))
    limb.scaleBy(x: scale, y: scale)
    if let claw = RitualArtwork.dragonClaw.image {
      limb.draw(Image(nsImage: claw), in: CGRect(x: -211, y: -29, width: 243, height: 162))
    }
  }

  private func breath(_ context: GraphicsContext, from jaw: CGPoint, to pearl: CGPoint) {
    var fire = context
    fire.blendMode = .plusLighter
    for i in 0..<15 {
      let seed = Double(i)
      var filament = Path()
      filament.move(to: jaw)
      filament.addCurve(
        to: pearl,
        control1: CGPoint(x: jaw.x - 125 + 58 * sin(time * 6 + seed), y: jaw.y + 42),
        control2: CGPoint(x: pearl.x + 76 * cos(time * 7 + seed), y: pearl.y - 64))
      let phase = (time * 1.65 + seed * 0.18).truncatingRemainder(dividingBy: 1) * 1.5
      let trail = filament.trimmedPath(from: max(0, phase - 0.5), to: min(1, phase))
      fire.stroke(trail, with: .color(scarlet.opacity(0.55)), lineWidth: 13)
      fire.stroke(trail, with: .color(gold.opacity(0.76)), lineWidth: 3)
    }
    fire.translateBy(x: pearl.x, y: pearl.y)
    let r = 105 + 20 * sin(time * 6)
    fire.fill(
      Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)),
      with: .radialGradient(
        Gradient(colors: [.white, gold, .red.opacity(0.5), .clear]), center: .zero, startRadius: 14,
        endRadius: r))
    fire.stroke(
      Path(ellipseIn: CGRect(x: -32, y: -32, width: 64, height: 64)), with: .color(.white),
      lineWidth: 3)
  }
}
