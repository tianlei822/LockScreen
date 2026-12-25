import XCTest

@testable import LockScreenApp

final class SolarOrbitDepthTests: XCTestCase {
  func testSplitDepthLayersCommitSynchronously() {
    XCTAssertFalse(SolarOrbitRenderPolicy.rendersAsynchronously)
  }

  func testLowerNearSideOfOrbitRendersInFrontOfSun() {
    XCTAssertEqual(SolarOrbitDepth(angle: .pi / 2), .inFrontOfSun)
  }

  func testUpperFarSideOfOrbitRendersBehindSun() {
    XCTAssertEqual(SolarOrbitDepth(angle: .pi * 1.5), .behindSun)
  }

  func testSatelliteOnLowerNearSideRendersInFrontOfItsPlanet() {
    XCTAssertEqual(SolarSatelliteDepth(angle: .pi / 2), .inFrontOfPlanet)
  }

  func testSatelliteOnUpperFarSideRendersBehindItsPlanet() {
    XCTAssertEqual(SolarSatelliteDepth(angle: .pi * 1.5), .behindPlanet)
  }
}
