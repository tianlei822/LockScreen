import XCTest

@testable import LockScreenApp

final class InkLandscapeArtworkTests: XCTestCase {
  @MainActor
  func testBoatRemainsInsideNarrowAndPanoramicViewports() throws {
    let image = try XCTUnwrap(RitualArtwork.emptyScroll.image)
    for size in [
      CGSize(width: 900, height: 1200), CGSize(width: 1836, height: 768),
      CGSize(width: 2560, height: 720),
    ] {
      let viewport = InkLandscapeViewport(canvasSize: size, imageSize: image.size)
      let boat = viewport.rect(for: BoatPose.travelBounds)
      let bounds = CGRect(origin: .zero, size: size).insetBy(dx: -0.01, dy: -0.01)
      XCTAssertTrue(bounds.contains(boat))
      for tick in 0..<120 {
        let pose = BoatPose(time: Double(tick) * 0.1)
        XCTAssertFalse(pose.target.contains(CGPoint(x: 0.55, y: 0.75)))
        XCTAssertTrue(bounds.contains(viewport.rect(for: pose.target)))
        XCTAssertTrue(pose.target.contains(CGPoint(x: pose.x / 1672, y: (pose.y - 30) / 941)))
      }
    }
  }
}
