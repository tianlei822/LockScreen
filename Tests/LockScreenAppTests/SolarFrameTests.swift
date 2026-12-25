import SwiftUI
import XCTest

@testable import LockScreenApp

final class SolarFrameTests: XCTestCase {
  @MainActor
  func testPlanetNameOnlyAppearsInHoverDetail() throws {
    let size = CGSize(width: 1280, height: 800)
    let center = CGPoint(x: 640, y: 448)
    let pointer = CGPoint(x: 743, y: 446)
    let canvas = SolarOrbitCanvas(time: 0, center: center, planetDepth: .inFrontOfSun)
    let later = SolarOrbitCanvas(time: 4, center: center, planetDepth: .inFrontOfSun)
    XCTAssertEqual(canvas.planet(at: pointer, size: size), "Mercury")
    XCTAssertNil(later.planet(at: pointer, size: size))

    func frame(_ focus: String?) throws -> NSBitmapImageRep {
      var layer = canvas
      layer.focus = focus
      let renderer = ImageRenderer(content: layer.frame(width: size.width, height: size.height))
      return NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
    }

    func hasText(_ image: NSBitmapImageRep, around point: CGPoint) -> Bool {
      for y in (Int(point.y) - 6)...(Int(point.y) + 6) {
        for x in (Int(point.x) - 28)...(Int(point.x) + 28) {
          if let color = image.colorAt(x: x, y: y),
            color.alphaComponent > 0.4, color.brightnessComponent > 0.7
          {
            return true
          }
        }
      }
      return false
    }

    // At t = 0 Mercury has no moons or rings in either caption area.
    let orbit = CGPoint(x: 743, y: 475)
    let detail = CGPoint(x: 301, y: 317)
    let idle = try frame(nil)
    let hovered = try frame(canvas.planet(at: pointer, size: size))
    XCTAssertFalse(hasText(idle, around: orbit))
    XCTAssertFalse(hasText(idle, around: detail))
    XCTAssertFalse(hasText(hovered, around: orbit))
    XCTAssertTrue(hasText(hovered, around: detail))
  }

  @MainActor
  func testSlowRotationsAndCloudsAdvanceAtDisplayCadence() throws {
    for (name, speed) in [
      ("Venus", -0.12), ("Mercury", 0.24), ("Earth", 0.32), ("Mars", 1.28), ("Jupiter", 2.1),
      ("Saturn", 1.86), ("Uranus", -0.82), ("Neptune", 0.72), ("Earth", 0.0),
    ] {
      var last: CFData?
      var advances = 0
      for i in 0...12 {
        let t = 815_000_000 + Double(i) / 60
        let image = try XCTUnwrap(
          SolarPlanetTextureRenderer.image(
            name: name, spin: t * speed * 0.18, light: SIMD3(1, 0, 0.5), cloudDrift: t * 0.003))
        let pixels = try XCTUnwrap(image.dataProvider?.data)
        if let last, last != pixels { advances += 1 }
        last = pixels
      }
      XCTAssertEqual(advances, 12, "\(name) spin \(speed)")
    }
  }

  @MainActor
  func testHoverLensCachesOnlyMatchingResolution() throws {
    func render(_ diameter: CGFloat) throws -> CGImage {
      try XCTUnwrap(
        SolarPlanetTextureRenderer.image(
          name: "Mars", spin: 1, light: SIMD3(0, 0, 1), diameter: diameter))
    }
    let orbit = try render(28)
    let detail = try render(192)
    XCTAssertGreaterThan(detail.width, orbit.width)
    XCTAssertTrue(try render(192) === detail)
    XCTAssertEqual(try render(28).width, orbit.width)
  }

  // Opt in explicitly. Results include SwiftUI offscreen compositing, not display refresh.
  @MainActor
  func testProfile() throws {
    try XCTSkipUnless(
      ProcessInfo.processInfo.environment["SOLAR_PROFILE"] != nil,
      "Set SOLAR_PROFILE to benchmark rendering.")
    let size = CGSize(width: 1440, height: 900)
    let center = CGPoint(x: 720, y: 504)
    func measureFrames(_ label: String, _ draw: (Double) throws -> Void) throws {
      var samples = [Double]()
      for i in -8..<120 {
        try autoreleasepool {
          let start = CACurrentMediaTime()
          try draw(815_000_000 + Double(i) / 60)
          if i >= 0 { samples.append((CACurrentMediaTime() - start) * 1000) }
        }
      }
      samples.sort()
      print(
        String(
          format: "PROFILE %@ median %.2f p95 %.2f max %.2f ms", label, samples[60], samples[113],
          samples[119]))
    }
    func render<V: View>(_ view: V) throws {
      let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
      _ = try XCTUnwrap(renderer.cgImage)
    }
    try measureFrames("sunTexture") { t in
      _ = try XCTUnwrap(
        SolarPlanetTextureRenderer.image(name: "Sun", spin: t * 0.045, light: SIMD3(0, 0, 1)))
    }
    try measureFrames("behind") { t in
      try render(SolarOrbitCanvas(time: t, center: center, planetDepth: .behindSun))
    }
    try measureFrames("foreground") { t in
      try render(SolarOrbitCanvas(time: t, center: center, planetDepth: .inFrontOfSun))
    }
    for focus in [nil, "Saturn"] {
      try measureFrames(focus ?? "full") { t in
        try render(
          SolarSystemArtwork(isActivated: false, onActivate: {}).orbitScene(
            size: size, time: t, exitProgress: 0, focus: focus))
      }
    }
  }
}
