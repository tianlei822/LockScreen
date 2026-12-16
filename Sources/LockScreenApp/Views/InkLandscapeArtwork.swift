import AppKit
import LockScreenCore
import SwiftUI

@MainActor
private enum InkLandscapeAsset {
  static let boat = RitualArtwork.emptyScroll.image == nil ? nil : RitualArtwork.inkBoat.image
  static let image: NSImage = {
    if boat != nil, let scene = RitualArtwork.emptyScroll.image { return scene }
    if let scroll = RitualArtwork.landscape.image { return scroll }
    guard
      let url = Bundle.module.url(forResource: "InkLandscapeFoliage", withExtension: "png"),
      let image = NSImage(contentsOf: url)
    else {
      return NSImage()
    }
    return image
  }()
}

enum InkLandscapeBoatInteraction {
  static let normalizedTarget = CGRect(x: 0.64, y: 0.77, width: 0.23, height: 0.167)
}

/// A full-bleed shan-shui scroll with no formation geometry layered over the painting.
struct InkLandscapeArtwork: View {
  let isActivated: Bool
  let onBoatActivate: () -> Void

  @Environment(\.ritualAnimationsPaused) private var paused
  @Environment(\.ritualMotionReduced) private var reduced

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24, paused: paused || reduced)) { timeline in
      scene(time: reduced ? 0 : timeline.date.timeIntervalSinceReferenceDate)
    }
  }

  func scene(time: Double) -> some View {
    GeometryReader { proxy in
      let image = InkLandscapeAsset.image
      let viewport = InkLandscapeViewport(canvasSize: proxy.size, imageSize: image.size)
      let boat = InkLandscapeAsset.boat
      let pose = BoatPose(time: time)
      let boatTarget = viewport.rect(
        for: boat == nil ? InkLandscapeBoatInteraction.normalizedTarget : pose.target)
      let boatHitSize = CGSize(
        width: max(boatTarget.width, 88),
        height: max(boatTarget.height, 64)
      )

      ZStack {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .scaledToFill()
          .frame(width: proxy.size.width, height: proxy.size.height)
          .offset(viewport.imageOffset)
          .overlay { InkAtmosphere(viewport: viewport, time: time, boat: boat) }
          .overlay {
            LinearGradient(
              colors: [
                Color.black.opacity(0.22),
                Color.clear,
                Color.black.opacity(0.12),
              ],
              startPoint: .top,
              endPoint: .bottom
            )
          }
          .allowsHitTesting(false)
          .accessibilityHidden(true)

        Button(action: onBoatActivate) {
          Ellipse()
            .fill(Color.clear)
            .contentShape(Ellipse())
            .frame(width: boatHitSize.width, height: boatHitSize.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: boatHitSize.width, height: boatHitSize.height)
        .position(x: boatTarget.midX, y: boatTarget.midY)
        .accessibilityLabel(
          L10n.text("Fishing boat — click to leave the ink landscape")
        )
        .help(L10n.text("Fishing boat — click to leave the ink landscape"))
        .opacity(isActivated ? 0 : 1)
        .allowsHitTesting(!isActivated)
        .accessibilityHidden(isActivated)
        .animation(.easeOut(duration: 0.18), value: isActivated)
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
      .clipped()
    }
  }
}

struct InkLandscapeViewport {
  let canvasSize: CGSize
  let imageSize: CGSize

  /// Wide screens would otherwise center-crop the bottom of the scroll and hide the fishing boat.
  var imageOffset: CGSize {
    let target = InkLandscapeBoatInteraction.normalizedTarget
    let overflow = max(0, drawnSize.width - canvasSize.width)
    let shift = target.maxX * drawnSize.width - canvasSize.width - overflow * 0.5
    let verticalShift = target.maxY * drawnSize.height - canvasSize.height - verticalOverflow * 0.5
    return CGSize(
      width: -min(overflow * 0.5, max(0, shift + canvasSize.width * 0.025)),
      height: -min(verticalOverflow * 0.5, max(verticalOverflow * 0.27, verticalShift))
    )
  }

  private var scale: CGFloat {
    max(canvasSize.width / max(imageSize.width, 1), canvasSize.height / max(imageSize.height, 1))
  }

  private var drawnSize: CGSize {
    CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
  }

  private var verticalOverflow: CGFloat {
    max(0, drawnSize.height - canvasSize.height)
  }

  private var origin: CGPoint {
    CGPoint(
      x: (canvasSize.width - drawnSize.width) * 0.5 + imageOffset.width,
      y: (canvasSize.height - drawnSize.height) * 0.5 + imageOffset.height
    )
  }

  func rect(for normalizedRect: CGRect) -> CGRect {
    CGRect(
      x: origin.x + normalizedRect.minX * drawnSize.width,
      y: origin.y + normalizedRect.minY * drawnSize.height,
      width: normalizedRect.width * drawnSize.width,
      height: normalizedRect.height * drawnSize.height
    )
  }
}

/// Hull and interaction share the same motion, including in cropped windows.
struct BoatPose {
  let time: Double
  var x: Double { 1259 + sin(time * 0.62) * 35 }
  var y: Double { 859 + sin(time * 2.4) * 4 }
  var roll: Double { 0.027 * sin(time * 1.9 + 1) }
  var target: CGRect {
    CGRect(x: (x - 154) / 1672, y: (y - 136) / 941, width: 312.0 / 1672, height: 152.0 / 941)
  }
}

private struct InkAtmosphere: View {
  let viewport: InkLandscapeViewport
  let time: Double
  let boat: NSImage?

  var body: some View {
    Canvas { context, _ in
      // Use the painting's coordinates so the water and mist share the boat's crop.
      let frame = viewport.rect(for: CGRect(x: 0, y: 0, width: 1, height: 1))
      context.translateBy(x: frame.minX, y: frame.minY)
      context.scaleBy(x: frame.width / 1672, y: frame.height / 941)
      waterfall(context: context, time: time)
      lake(context: context, time: time)
      flight(context)
      if let boat { fishing(context, boat: boat) }
      for index in 0..<8 {
        let seed = Double(index)
        let x = index < 3 ? 490.0 : 940 + 120 * (seed - 3)
        let y = index < 3 ? 526 + seed * 22 : 308 + 90 * sin(seed * 2.3)
        var mist = context
        mist.translateBy(
          x: x + 115 * sin(time * 0.3 + seed), y: y + 12 * cos(time * 0.25 + seed))
        mist.scaleBy(x: 1, y: 0.38)
        let r: CGFloat = index < 3 ? 140 : 245
        mist.fill(
          Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)),
          with: .radialGradient(
            Gradient(colors: [Color(red: 1, green: 0.97, blue: 0.9).opacity(0.58), .clear]),
            center: .zero, startRadius: 0, endRadius: r))
      }
    }
  }

  private func flight(_ context: GraphicsContext) {
    for i in 0..<9 {
      let seed = Double(i)
      let phase = (time / 17 + 0.51 - seed * 0.024).truncatingRemainder(dividingBy: 1)
      guard phase > 0 else { continue }
      var bird = context
      let offset = i.isMultiple(of: 2) ? 1.0 : -1.0
      let height = 276 + 58 * sin(phase * 5) + offset * seed * 8
      bird.translateBy(x: 820 + 807 * phase, y: height + 8 * sin(time * 2 + seed))
      bird.opacity = min(0.84, 4 * sin(.pi * phase))
      let scale = 0.45 + 0.64 * detailHash(seed + 8)
      bird.scaleBy(x: scale, y: scale)
      let flap = 13 * cos(time * 7 + seed * 2)
      for side in [-1.0, 1.0] {
        var path = Path()
        path.move(to: .zero)
        path.addQuadCurve(
          to: CGPoint(x: 14 * side, y: flap), control: CGPoint(x: 5 * side, y: flap - 6))
        path.addQuadCurve(to: CGPoint(x: 0, y: 3), control: CGPoint(x: 6 * side, y: flap - 1))
        bird.fill(path, with: .color(.black))
      }
    }
  }

  private func fishing(_ context: GraphicsContext, boat: NSImage) {
    let pose = BoatPose(time: time)
    let rect = CGRect(x: -290, y: -142, width: 444, height: 148)
    let craft = context.resolve(Image(nsImage: boat))
    var water = context
    water.translateBy(x: pose.x, y: pose.y)
    for i in 0..<21 {
      let depth = Double(i)
      var mirror = water
      mirror.clip(to: Path(CGRect(x: -300, y: depth * 4, width: 500, height: 4)))
      mirror.opacity = 0.36 * (1 - depth / 21)
      mirror.translateBy(x: (3 + depth * 0.42) * sin(time * 3 + depth * 1.6), y: 1)
      mirror.scaleBy(x: 1, y: -0.76)
      mirror.rotate(by: .radians(pose.roll))
      mirror.draw(craft, in: rect)
    }
    var hull = water
    hull.rotate(by: .radians(pose.roll))
    hull.draw(craft, in: rect)
    let tip = CGPoint(x: -285, y: -136).applying(CGAffineTransform(rotationAngle: pose.roll))
    let float = CGPoint(x: -310 + 14 * sin(time), y: 3 * cos(time * 2))
    var line = Path()
    line.move(to: tip)
    line.addQuadCurve(to: float, control: CGPoint(x: float.x - 9 + 8 * sin(time * 1.7), y: -83))
    water.stroke(line, with: .color(.black.opacity(0.65)), lineWidth: 1)
    water.fill(
      Path(ellipseIn: CGRect(x: float.x - 2, y: float.y - 6, width: 4, height: 7)),
      with: .color(.red.opacity(0.75)))
    for point in [float, CGPoint(x: -115, y: -2), CGPoint(x: 116, y: -2)] {
      var ripple = water
      ripple.translateBy(x: point.x, y: point.y)
      ripples(ripple)
    }
  }

  private func waterfall(context: GraphicsContext, time: Double) {
    for i in 0..<118 {
      let seed = Double(i + 1)
      let age = (seed * 0.613 + time * (0.77 + 0.32 * detailHash(seed)))
        .truncatingRemainder(dividingBy: 1)
      let y = 177 + age * age * 338
      let x = 420 + 80 * detailHash(seed * 3.71) + 34 * (1 - exp(-age * 4))
      let length = 12 + age * 68
      let start = CGPoint(x: x, y: y)
      let end = CGPoint(x: x + 3, y: y + length)
      var thread = Path()
      thread.move(to: start)
      thread.addLine(to: end)
      context.stroke(
        thread,
        with: .linearGradient(
          Gradient(colors: [.clear, .white.opacity(0.88 * sin(.pi * age)), .clear]),
          startPoint: start, endPoint: end), lineWidth: 1.2 + detailHash(seed) * 2.3)
    }
  }

  private func lake(context: GraphicsContext, time: Double) {
    for index in 0..<126 {
      let seed = Double(index + 1)
      let x = 540 + detailHash(seed * 1.7) * 1050 + sin(time * 0.85 + seed) * 26
      let y = 710 + detailHash(seed * 4.1) * 217
      let width = 9 + 52 * detailHash(seed)
      let glint = pow(max(0, sin(time * 1.2 + seed)), 3)
      context.fill(
        Path(ellipseIn: CGRect(x: x, y: y, width: width, height: 1.6)),
        with: .color(.white.opacity(0.68 * glint)))
    }
  }

  private func ripples(_ context: GraphicsContext) {
    for index in 0..<3 {
      let age = (time * 0.42 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
      let r = 2 + age * 83
      let bounds = CGRect(x: -r, y: -r * 0.14, width: r * 2, height: r * 0.28)
      context.stroke(
        Path(ellipseIn: bounds), with: .color(.black.opacity(0.43 * (1 - age))), lineWidth: 0.8)
      context.stroke(
        Path(ellipseIn: bounds.offsetBy(dx: 0, dy: 1.3)),
        with: .color(.white.opacity(0.8 * (1 - age))), lineWidth: 1)
    }
  }
}
