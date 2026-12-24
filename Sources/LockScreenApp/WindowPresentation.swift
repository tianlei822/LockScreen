import AppKit
import SwiftUI

@MainActor
private final class RitualPanel: NSPanel {
  override var canBecomeKey: Bool { true }
}

@MainActor
enum WindowPresentation {
  /// Kiosk-style options so the ritual truly owns the screen while immersive:
  /// menu bar and Dock stay hidden, app switching / force quit are disabled.
  /// ⇧⌘F and ⌘Q remain as owner escape hatches.
  private static let kioskOptions: NSApplication.PresentationOptions = [
    .hideDock,
    .hideMenuBar,
    .disableAppleMenu,
    .disableProcessSwitching,
    .disableForceQuit,
    .disableSessionTermination,
    .disableHideApplication,
  ]

  /// Cover ordinary Spaces plus other apps' full-screen and Stage Manager sets.
  /// Source: https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallapplications
  static let overlayCollectionBehavior: NSWindow.CollectionBehavior = [
    .canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .stationary, .ignoresCycle,
  ]

  private static var secondaryPanels: [NSPanel] = []
  private static var ritualWindow: NSWindow?
  private static var coverageReassertionTask: Task<Void, Never>?
  private static let renderActivity = RitualRenderActivity()

  /// The panel retained for windowed mode and the next presentation.
  static func mainRitualWindow() -> NSWindow? {
    ritualWindow ?? NSApp.windows.first
  }

  static func toggle(_ window: NSWindow?) {
    guard let window else { return }
    isImmersive(window) ? enterWindowed(window) : enterImmersive(window)
  }

  static func enterImmersive(_ sourceWindow: NSWindow) {
    let screens = NSScreen.screens
    let screenIndex = presentationScreenIndex(
      frames: screens.map(\.frame),
      pointerLocation: NSEvent.mouseLocation
    )
    guard let screen = screenIndex.map({ screens[$0] }) ?? sourceWindow.screen ?? NSScreen.main
    else { return }

    // Accessory semantics plus a nonactivating panel let this system-style
    // overlay join other Spaces without activating and moving its owning app.
    // Source: https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel
    NSApp.setActivationPolicy(.accessory)
    let window = dedicatedRitualWindow(from: sourceWindow, frame: screen.frame)

    renderActivity.present()
    restoreWindowOpacity(window)

    configureForImmersivePresentation(window)
    setWindowButtonsHidden(true, in: window)

    window.setFrame(screen.frame, display: false)
    window.orderFrontRegardless()
    window.makeKey()
    NSApp.presentationOptions = kioskOptions

    // A borderless window can match the display exactly. Standard titled
    // windows get re-constrained after wake/Space changes and expose their
    // rounded corners even when their frame is temporarily overscanned.
    window.setFrame(screen.frame, display: true)

    IdleSuppression.begin()
    presentSecondaryPanels(except: screen)
    scheduleCoverageReassertion()
  }

  /// Kiosk options only apply while the app is frontmost; re-assert them
  /// when focus returns or something briefly steals it mid-ritual. The frame
  /// is re-applied too because the display can briefly report an intermediate
  /// frame while the menu bar, Dock, Space, or login session is transitioning.
  static func reassertKiosk() {
    guard !NSApp.isHidden,
      let window = mainRitualWindow(),
      isImmersive(window),
      let screen = window.screen ?? NSScreen.main
    else { return }

    NSApp.presentationOptions = kioskOptions

    configureForImmersivePresentation(window)

    let target = screen.frame
    if window.frame != target {
      window.setFrame(target, display: true)
    }
    window.orderFrontRegardless()
    presentSecondaryPanels(except: screen)
    if !secondaryPanels.contains(where: { $0.isKeyWindow }) {
      window.makeKey()
    }
  }

  static func refreshDisplays() {
    reassertKiosk()
    scheduleCoverageReassertion()
  }

  /// Background mode: after a completed ritual, re-seal and lurk until summoned again.
  static func retreatToBackground(_ window: NSWindow?) {
    coverageReassertionTask?.cancel()
    dismissSecondaryPanels()
    NSApp.presentationOptions = []
    IdleSuppression.end()
    renderActivity.retreat()

    // The accessory policy and hidden window are sufficient. Hiding the whole
    // application can make AppKit reapply a persistent status-item backing.
    window?.level = .normal
    window?.orderOut(nil)
    window?.alphaValue = 1
    NSApp.setActivationPolicy(.accessory)
  }

  static func fadeOut(_ window: NSWindow?) async {
    guard let window else { return }
    await fadeOut([window] + secondaryPanels)
  }

  static func fadeOut(_ windows: [NSWindow]) async {
    await NSAnimationContext.runAnimationGroup { context in
      context.duration = 0.28
      context.allowsImplicitAnimation = true
      for window in windows {
        window.animator().alphaValue = 0
      }
    }

    // AppKit finishes its animation even when the ritual task is cancelled.
    // A reset must leave the new sealed ritual visible on every display.
    if Task.isCancelled {
      for window in windows {
        restoreWindowOpacity(window)
      }
    }
  }

  static func restoreWindowOpacity(_ window: NSWindow) {
    window.alphaValue = 1
  }

  private static func enterWindowed(_ window: NSWindow) {
    guard let screen = window.screen ?? NSScreen.main else { return }

    renderActivity.present()
    restoreWindowOpacity(window)

    coverageReassertionTask?.cancel()
    dismissSecondaryPanels()
    NSApp.presentationOptions = []
    IdleSuppression.end()

    window.styleMask = [.borderless]
    window.level = .normal
    window.collectionBehavior = [.fullScreenPrimary]
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isMovable = true
    window.hasShadow = true
    window.minSize = NSSize(width: 760, height: 520)
    if let panel = window as? NSPanel {
      panel.isFloatingPanel = false
      panel.hidesOnDeactivate = true
    }
    setWindowButtonsHidden(false, in: window)

    if !AppConfiguration.backgroundMode {
      NSApp.setActivationPolicy(.regular)
      NSApp.activate()
    }

    let visibleFrame = screen.visibleFrame
    let size = NSSize(
      width: min(1_180, visibleFrame.width - 80),
      height: min(780, visibleFrame.height - 80)
    )
    let origin = NSPoint(
      x: visibleFrame.midX - size.width / 2,
      y: visibleFrame.midY - size.height / 2
    )
    window.setFrame(NSRect(origin: origin, size: size), display: true, animate: true)
  }

  /// AppKit finishes hiding system UI and restoring a login session over
  /// several run-loop turns. Re-apply the exact display frame during that
  /// transition instead of relying on a single timing-sensitive assignment.
  private static func scheduleCoverageReassertion() {
    coverageReassertionTask?.cancel()
    coverageReassertionTask = Task { @MainActor in
      await runCoverageReassertions(
        delays: [150, 350, 700, 2_000].map { .milliseconds($0) },
        sleep: { try await Task.sleep(for: $0) },
        refreshCoverage: { reassertKiosk() }
      )
    }
  }

  static func runCoverageReassertions(
    delays: [Duration],
    sleep: @MainActor (Duration) async throws -> Void,
    refreshCoverage: @MainActor () -> Void
  ) async {
    for delay in delays {
      do {
        try await sleep(delay)
      } catch {
        return
      }
      refreshCoverage()
    }
  }

  /// SwiftUI owns the WindowGroup style and can restore its title bar after a
  /// kiosk or login-session transition. Keep that scene window hidden and
  /// render the ritual in a dedicated nonactivating AppKit panel instead.
  private static func dedicatedRitualWindow(
    from sourceWindow: NSWindow, frame: NSRect
  ) -> NSWindow {
    if let ritualWindow {
      return ritualWindow
    }

    let window = makeRitualPanel(contentRect: frame)
    window.delegate = sourceWindow.delegate

    sourceWindow.orderOut(nil)
    ritualWindow = window
    return window
  }

  static func makeRitualPanel(contentRect: NSRect) -> NSPanel {
    let panel = RitualPanel(
      contentRect: contentRect,
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    configureForImmersivePresentation(panel)
    panel.title = ProductMetadata.displayName
    panel.backgroundColor = .black
    panel.isOpaque = true
    panel.isReleasedWhenClosed = false

    let hostingView = NSHostingView(rootView: HostedRitualView(activity: renderActivity))
    hostingView.sizingOptions = []
    hostingView.autoresizingMask = [.width, .height]
    panel.contentView = hostingView
    return panel
  }

  static func presentationScreenIndex(
    frames: [NSRect],
    pointerLocation: NSPoint
  ) -> Int? {
    frames.firstIndex { $0.contains(pointerLocation) }
  }

  static func configureForImmersivePresentation(_ window: NSWindow) {
    window.styleMask = [.borderless, .nonactivatingPanel]
    window.minSize = .zero
    if let panel = window as? NSPanel {
      panel.isFloatingPanel = true
      panel.hidesOnDeactivate = false
    }
    window.level = .screenSaver
    window.collectionBehavior = overlayCollectionBehavior
    window.isMovable = false
    window.hasShadow = false
  }

  private static func presentSecondaryPanels(except primary: NSScreen) {
    let frames = NSScreen.screens.filter { $0 != primary }.map(\.frame)
    secondaryPanels = panels(for: frames, reusing: secondaryPanels)
    for panel in secondaryPanels {
      panel.orderFrontRegardless()
    }
  }

  // Reassertions during wake and Space changes must preserve SwiftUI view state.
  static func panels(for frames: [NSRect], reusing existing: [NSPanel]) -> [NSPanel] {
    for panel in existing.dropFirst(frames.count) {
      panel.orderOut(nil)
      panel.contentView = nil
    }
    return frames.enumerated().map { index, frame in
      let panel = index < existing.count ? existing[index] : makeRitualPanel(contentRect: frame)
      if panel.frame != frame {
        panel.setFrame(frame, display: true)
      }
      return panel
    }
  }

  private static func dismissSecondaryPanels() {
    secondaryPanels = panels(for: [], reusing: secondaryPanels)
  }

  static func isImmersive(_ window: NSWindow) -> Bool {
    window.level == .screenSaver
  }

  private static func setWindowButtonsHidden(_ hidden: Bool, in window: NSWindow) {
    let buttonTypes: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
    for buttonType in buttonTypes {
      window.standardWindowButton(buttonType)?.isHidden = hidden
    }
  }
}
