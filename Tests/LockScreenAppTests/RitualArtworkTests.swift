import ImageIO
import LockScreenCore
import SwiftUI
import XCTest

@testable import LockScreenApp

final class RitualArtworkTests: XCTestCase {
  @MainActor
  func testArtworkIsReusedUntilSceneChangesOrRetreats() throws {
    let activity = RitualRenderActivity()
    activity.present()
    let coordinator = RitualCoordinator()
    func sun() throws -> CGImage {
      try XCTUnwrap(SolarPlanetTextureRenderer.image(name: "Sun", spin: 0, light: SIMD3(0, 0, 1)))
    }
    let frame = try sun()
    XCTAssertTrue(try sun() === frame)
    coordinator.selectTheme(.formation)
    XCTAssertFalse(try sun() === frame)
    let halo = try XCTUnwrap(RitualArtwork.haloFire.image)
    XCTAssertTrue(RitualArtwork.haloFire.image === halo)
    coordinator.selectFormationTrajectory(.infinity)
    XCTAssertFalse(RitualArtwork.haloFire.image === halo)
    let jade = try XCTUnwrap(RitualArtwork.bagua.image)
    activity.retreat()
    XCTAssertFalse(RitualArtwork.bagua.image === jade)
    RitualArtwork.releaseCaches()
  }

  @MainActor
  func testEveryPaintingDecodesAndEachElementHasItsOwnSquareArtwork() throws {
    let resources = try XCTUnwrap(
      Bundle.module.urls(forResourcesWithExtension: "png", subdirectory: nil))
    let bundled = Set(resources.map { $0.deletingPathExtension().lastPathComponent })
    XCTAssertEqual(bundled, Set(RitualArtwork.allCases.map(\.rawValue)))
    for artwork in RitualArtwork.allCases {
      let image = try XCTUnwrap(artwork.image, artwork.rawValue)
      XCTAssertTrue(image.isValid)
      XCTAssertNotNil(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
    }
    let phases = Set(FivePhaseElement.allCases.map(\.artwork))
    XCTAssertEqual(phases.count, FivePhaseElement.allCases.count)
    let halos = Set(FivePhaseElement.allCases.map(\.halo))
    XCTAssertEqual(halos.count, 5)
    XCTAssertTrue(halos.isDisjoint(with: phases))
    for halo in halos {
      let size = try XCTUnwrap(halo.image?.size)
      XCTAssertEqual(size.width, size.height)
    }
    let settings = Set(FivePhaseElement.allCases.map(\.setting))
    XCTAssertEqual(settings.count, 5)
    XCTAssertTrue(settings.isDisjoint(with: [.clouds, .baguaVale]))
    for artwork in phases {
      let size = try XCTUnwrap(artwork.image?.size)
      XCTAssertEqual(size.width, size.height)
    }
  }

  func testDragonSpineChangesShapeAndFollowsHead() {
    let early = DragonPose(time: 10.4).spine
    let later = DragonPose(time: 11.4).spine
    func distance(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }
    XCTAssertGreaterThan(distance(early[0], later[0]), 75)
    XCTAssertGreaterThan(distance(early[100], later[100]), 75)
    XCTAssertGreaterThan(abs(distance(early[0], early[50]) - distance(later[0], later[50])), 20)
    for tick in 0..<120 {
      let spine = DragonPose(time: Double(tick) / 24).spine
      for (a, b) in zip(spine, spine.dropFirst()) { XCTAssertLessThan(distance(a, b), 42) }
    }
  }

  @MainActor
  func testPlanetHoverAvoidsSunAndTiltPreservesLightDirection() throws {
    let center = CGPoint(x: 640, y: 448)
    let canvas = SolarOrbitCanvas(time: 0, center: center, planetDepth: .inFrontOfSun)
    let size = CGSize(width: 1280, height: 800)
    XCTAssertNil(canvas.planet(at: center, size: size))
    XCTAssertEqual(canvas.planet(at: CGPoint(x: 743, y: 446), size: size), "Mercury")
    let tilted = try XCTUnwrap(
      SolarSphereProjection.sample(x: 0.65, y: 0.1, tilt: PlanetAppearance.uranus.tilt))
    let normal = try XCTUnwrap(SolarSphereProjection.sample(x: 0.65, y: 0.1))
    XCTAssertEqual(tilted.normal, normal.normal)
    XCTAssertNotEqual(tilted.v, normal.v)
  }

  @MainActor
  func testEarthCloudMotionIsIndependentAndPeriodic() throws {
    func frame(_ drift: Double) throws -> CFData {
      let image = try XCTUnwrap(
        SolarPlanetTextureRenderer.image(
          name: "Earth", spin: 0, light: SIMD3(1, 0, 1), cloudDrift: drift))
      return try XCTUnwrap(image.dataProvider?.data)
    }
    XCTAssertNotEqual(try frame(0), try frame(0.25))
    XCTAssertEqual(try frame(0), try frame(1))
  }

  @MainActor
  func testScenePreviews() throws {
    for element in FivePhaseElement.allCases {
      let image = try XCTUnwrap(element.artwork.image)
      func pixels(at time: Double) throws -> CFData {
        let content = ElementalPortrait(element: element, image: image, time: time, energy: 0.35)
          .frame(width: 256, height: 256).background(.black)
        return try XCTUnwrap(ImageRenderer(content: content).cgImage?.dataProvider?.data)
      }
      XCTAssertNotEqual(try pixels(at: 1), try pixels(at: 1.2), element.artwork.rawValue)
    }
    guard let path = ProcessInfo.processInfo.environment["THRESHOLD_SCENE_PREVIEW"] else { return }
    _ = NSApplication.shared
    let folder = URL(fileURLWithPath: path, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    func render<V: View>(_ view: V, _ name: String) throws {
      let renderer = ImageRenderer(
        content: view.frame(width: 1280, height: 800).environment(\.colorScheme, .dark))
      let image = try XCTUnwrap(renderer.cgImage)
      let target = try XCTUnwrap(
        CGImageDestinationCreateWithURL(
          folder.appendingPathComponent(name + ".png") as CFURL, "public.png" as CFString, 1, nil))
      CGImageDestinationAddImage(target, image, nil)
      XCTAssertTrue(CGImageDestinationFinalize(target))
    }
    // AppKit hosting also captures the native SecureField and focus bindings.
    for theme in DoorTheme.allCases {
      let host = NSHostingView(
        rootView: LockScreenView(coordinator: RitualCoordinator(initialTheme: theme))
          .environment(\.colorScheme, .dark))
      let window = NSWindow(
        contentRect: CGRect(x: 0, y: 0, width: 1280, height: 800), styleMask: .borderless,
        backing: .buffered, defer: false)
      window.contentView = host
      host.layoutSubtreeIfNeeded()
      let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
      host.cacheDisplay(in: host.bounds, to: bitmap)
      try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(
        to: folder.appendingPathComponent(theme.rawValue + ".png"))
    }
    for planet in ["Saturn", "Neptune", "Jupiter", "Mars", "Uranus", "Venus", "Mercury", "Earth"] {
      try render(
        ZStack {
          RitualArtwork.stars.background(size: CGSize(width: 1280, height: 800))
          SolarSystemArtwork(isActivated: false, onActivate: {}).orbitScene(
            size: CGSize(width: 1280, height: 800), time: 2, exitProgress: 0, focus: planet)
        }, "Focus" + planet)
    }
    for trajectory in [FormationTrajectory.infinity, .triangle] {
      try render(
        ZStack {
          FormationDoorArtwork(energy: 0.12, isActivated: false, trajectory: trajectory)
          FormationTraceView(
            trajectory: trajectory, energy: 0.12, showsControls: false,
            onSelectTrajectory: { _ in }, onTrace: { _ in })
        }, trajectory.rawValue)
    }
    for element in FivePhaseElement.allCases {
      let time = (Double(element.rawValue) + 0.4) * FivePhaseCycleState.stageDuration
      try render(
        FormationDoorArtwork(energy: 0, isActivated: false, trajectory: .circle)
          .scene(time: time), element == .fire ? "PhaseFire" : element.artwork.rawValue)
    }
  }

  @MainActor
  func testFormationFrames() throws {
    let artwork = FormationDoorArtwork(energy: 0, isActivated: false, trajectory: .circle)
    func frame(_ t: Double) throws -> CGImage {
      let renderer = ImageRenderer(content: artwork.scene(time: t).frame(width: 1152, height: 720))
      return try XCTUnwrap(renderer.cgImage)
    }

    let midpoint = FivePhaseCycleState.stageDuration * 0.88
    let crossfade = try frame(midpoint)
    XCTAssertNotEqual(crossfade.dataProvider?.data, try frame(midpoint + 1 / 24).dataProvider?.data)
    let duration = FivePhaseCycleState.stageDuration * Double(FivePhaseElement.allCases.count)
    try exportFrames(key: "THRESHOLD_PHASE_FRAMES", duration: duration, frame: frame)
  }

  @MainActor
  func testSolarFrames() throws {
    let size = CGSize(width: 1440, height: 900)
    let artwork = SolarSystemArtwork(isActivated: false, onActivate: {})
    func frame(_ t: Double) throws -> CGImage {
      let scene = ZStack {
        RitualArtwork.stars.background(size: size)
        artwork.orbitScene(size: size, time: 2 + t, exitProgress: 0, focus: "Jupiter")
      }
      return try XCTUnwrap(
        ImageRenderer(content: scene.frame(width: size.width, height: size.height)).cgImage)
    }
    XCTAssertNotEqual(try frame(0).dataProvider?.data, try frame(1 / 60).dataProvider?.data)
    try exportFrames(key: "THRESHOLD_SOLAR_FRAMES", duration: 6, fps: 60, frame: frame)
  }

  @MainActor
  func testBaguaFrames() throws {
    let artwork = FormationDoorArtwork(energy: 0.12, isActivated: false, trajectory: .infinity)
    func frame(_ t: Double) throws -> CGImage {
      let renderer = ImageRenderer(content: artwork.scene(time: t).frame(width: 1152, height: 720))
      return try XCTUnwrap(renderer.cgImage)
    }
    XCTAssertNotEqual(try frame(0).dataProvider?.data, try frame(8).dataProvider?.data)
    try exportFrames(key: "THRESHOLD_BAGUA_FRAMES", duration: 10, frame: frame)
  }

  @MainActor
  func testInkFrames() throws {
    let artwork = InkLandscapeArtwork(isActivated: false, onBoatActivate: {})
    func frame(_ t: Double) throws -> CGImage {
      let renderer = ImageRenderer(content: artwork.scene(time: t).frame(width: 1152, height: 720))
      return try XCTUnwrap(renderer.cgImage)
    }
    XCTAssertNotEqual(try frame(0).dataProvider?.data, try frame(1).dataProvider?.data)
    try exportFrames(key: "THRESHOLD_INK_FRAMES", duration: 8, frame: frame)
  }

  @MainActor
  private func exportFrames(
    key: String, duration: Double, fps: Double = 24, frame: (Double) throws -> CGImage
  ) throws {
    guard let path = ProcessInfo.processInfo.environment[key] else { return }
    let folder = URL(fileURLWithPath: path, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for index in 0..<Int(duration * fps) {
      try autoreleasepool {
        let image = try frame(Double(index) / fps)
        let url = folder.appendingPathComponent(String(format: "%04d.jpg", index))
        let target = try XCTUnwrap(
          CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil))
        CGImageDestinationAddImage(
          target, image, [kCGImageDestinationLossyCompressionQuality: 0.97] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(target))
      }
    }
  }
}
