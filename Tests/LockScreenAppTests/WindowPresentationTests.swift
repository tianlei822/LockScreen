import AppKit
import SwiftUI
import XCTest

@testable import LockScreenApp

final class WindowPresentationTests: XCTestCase {
  @MainActor
  func testLaunchActivationPolicyMatchesApplicationMode() {
    XCTAssertEqual(AppDelegate.launchActivationPolicy(backgroundMode: true), .accessory)
    XCTAssertEqual(AppDelegate.launchActivationPolicy(backgroundMode: false), .regular)
  }

  @MainActor
  func testBackgroundReopenPresentsRitualInsteadOfOpeningBootstrapWindow() {
    XCTAssertTrue(AppDelegate.shouldPresentRitualOnReopen(backgroundMode: true))
    XCTAssertFalse(AppDelegate.shouldPresentRitualOnReopen(backgroundMode: false))
  }

  @MainActor
  func testHiddenImmersiveWindowDoesNotSuppressPresentationRequest() {
    XCTAssertFalse(
      AppDelegate.shouldIgnorePresentationRequest(
        appIsHidden: true,
        windowIsVisible: false,
        windowIsImmersive: true
      ))
  }

  @MainActor
  func testPresentationTargetsTheScreenContainingThePointer() {
    let frames = [
      NSRect(x: 0, y: 0, width: 1_920, height: 1_080),
      NSRect(x: 1_920, y: 0, width: 2_560, height: 1_440),
    ]

    XCTAssertEqual(
      WindowPresentation.presentationScreenIndex(
        frames: frames,
        pointerLocation: NSPoint(x: 2_400, y: 700)
      ),
      1
    )
  }

  @MainActor
  func testAppStaysAliveWhileAnImmersiveRitualReplacesTheSceneWindow() {
    XCTAssertFalse(
      AppDelegate.shouldTerminateAfterLastWindowClosed(
        backgroundMode: false,
        ritualIsImmersive: true
      ))
    XCTAssertTrue(
      AppDelegate.shouldTerminateAfterLastWindowClosed(
        backgroundMode: false,
        ritualIsImmersive: false
      ))
  }

  @MainActor
  func testRitualOverlayUsesANonactivatingPanel() {
    let panel = WindowPresentation.makeRitualPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 240)
    )
    defer { panel.close() }

    XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
    XCTAssertTrue(panel.canBecomeKey)
    XCTAssertTrue(panel.isFloatingPanel)
    XCTAssertFalse(panel.hidesOnDeactivate)
    XCTAssertEqual(panel.level, .screenSaver)
    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces))
    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllApplications))
  }

  @MainActor
  func testDisplaysHostTheSameRitualAtIndependentSizes() throws {
    let primary = WindowPresentation.makeRitualPanel(
      contentRect: NSRect(x: 0, y: 0, width: 1512, height: 982)
    )
    let external = NSRect(x: -3440, y: -200, width: 3440, height: 1440)
    let panels = WindowPresentation.panels(for: [external], reusing: [])
    let panel = try XCTUnwrap(panels.first)
    defer {
      primary.close()
      panel.close()
    }

    let mainHost = try XCTUnwrap(primary.contentView as? NSHostingView<HostedRitualView>)
    let host = try XCTUnwrap(panel.contentView as? NSHostingView<HostedRitualView>)
    XCTAssertFalse(mainHost === host)
    XCTAssertEqual(mainHost.bounds.size, primary.frame.size)
    XCTAssertEqual(panel.frame, external)
    XCTAssertEqual(host.bounds.size, external.size)
    XCTAssertTrue(mainHost.rootView.activity === host.rootView.activity)
    let coordinator = mainHost.rootView.activity.coordinator
    let originalTheme = coordinator.flow.theme
    defer { coordinator.selectTheme(originalTheme) }
    coordinator.selectTheme(.wood)
    host.rootView.activity.coordinator.knockWoodDoor()
    XCTAssertEqual(coordinator.flow.woodKnockCount, 1)

    XCTAssertTrue(panel.canBecomeKey)
    XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
    XCTAssertTrue(panel.isFloatingPanel)
    XCTAssertFalse(panel.hidesOnDeactivate)
    XCTAssertEqual(panel.level, .screenSaver)
    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces))
    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllApplications))

    let portrait = NSRect(x: 1512, y: 0, width: 1080, height: 1920)
    let resized = WindowPresentation.panels(for: [portrait], reusing: panels)
    XCTAssertTrue(resized.first === panel)
    XCTAssertTrue(panel.contentView === host)
    XCTAssertEqual(panel.frame, portrait)
    XCTAssertEqual(host.bounds.size, portrait.size)
    XCTAssertTrue(WindowPresentation.panels(for: [], reusing: resized).isEmpty)
    XCTAssertEqual(coordinator.flow.woodKnockCount, 1)
  }

  @MainActor
  func testRitualPanelRestoresOverlayBehaviorAfterWindowedMode() {
    let panel = WindowPresentation.makeRitualPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 240)
    )
    defer { panel.close() }
    panel.styleMask = [.borderless]
    panel.isFloatingPanel = false
    panel.hidesOnDeactivate = true
    panel.level = .normal
    panel.collectionBehavior = [.fullScreenPrimary]

    WindowPresentation.configureForImmersivePresentation(panel)

    XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
    XCTAssertTrue(panel.isFloatingPanel)
    XCTAssertFalse(panel.hidesOnDeactivate)
    XCTAssertEqual(panel.level, .screenSaver)
    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces))
    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllApplications))
  }

  @MainActor
  func testOverlayWindowsJoinAllSpacesAndApplications() {
    let behavior = WindowPresentation.overlayCollectionBehavior

    XCTAssertTrue(behavior.contains(.canJoinAllSpaces))
    XCTAssertTrue(behavior.contains(.canJoinAllApplications))
  }

  @MainActor
  func testCoverageRefreshesWhenTheActiveSpaceChanges() {
    XCTAssertTrue(
      AppDelegate.coverageRefreshNotifications.contains(
        NSWorkspace.activeSpaceDidChangeNotification
      ))
  }

  @MainActor
  func testGlobalHotKeyRegistrationRecoversAfterWakeAndSessionActivation() {
    XCTAssertTrue(
      AppDelegate.hotKeyRecoveryNotifications.contains(
        NSWorkspace.didWakeNotification
      ))
    XCTAssertTrue(
      AppDelegate.hotKeyRecoveryNotifications.contains(
        NSWorkspace.sessionDidBecomeActiveNotification
      ))
    XCTAssertFalse(
      AppDelegate.hotKeyRecoveryNotifications.contains(
        NSWorkspace.activeSpaceDidChangeNotification
      ))
  }

  @MainActor
  func testCoverageReassertionsRefreshTheCurrentScreenTopology() async {
    var refreshCount = 0

    await WindowPresentation.runCoverageReassertions(
      delays: [.zero, .zero],
      sleep: { _ in },
      refreshCoverage: { refreshCount += 1 }
    )

    XCTAssertEqual(refreshCount, 2)
  }

  @MainActor
  func testStatusItemUsesAStandardTemplateImageButton() {
    let button = NSStatusBarButton(
      frame: NSRect(x: 0, y: 0, width: 24, height: 24)
    )
    let image = NSImage(size: NSSize(width: 15, height: 15))

    StatusItemController.configureStandardButton(button, image: image)

    XCTAssertTrue(button.image === image)
    XCTAssertTrue(image.isTemplate)
  }

  @MainActor
  func testCancelledFadeRestoresAllDisplayOpacities() async {
    let windows = [makeFadeWindow(), makeFadeWindow()]
    let started = expectation(description: "window fade started")
    let fade = Task { @MainActor in
      started.fulfill()
      await WindowPresentation.fadeOut(windows)
    }

    await fulfillment(of: [started], timeout: 1)
    fade.cancel()
    await fade.value

    XCTAssertEqual(windows.map(\.alphaValue), [1, 1])
  }

  @MainActor
  func testCompletedFadeHidesEveryDisplay() async {
    let windows = [makeFadeWindow(), makeFadeWindow()]

    await WindowPresentation.fadeOut(windows)

    XCTAssertEqual(windows.map(\.alphaValue), [0, 0])
  }

  @MainActor
  func testRestoringWindowOpacityPreparesItForTheNextPresentation() {
    let window = makeFadeWindow()
    window.alphaValue = 0

    WindowPresentation.restoreWindowOpacity(window)

    XCTAssertEqual(window.alphaValue, 1)
  }

  @MainActor
  private func makeFadeWindow() -> NSWindow {
    NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
      styleMask: [.borderless],
      backing: .buffered,
      defer: false
    )
  }
}
