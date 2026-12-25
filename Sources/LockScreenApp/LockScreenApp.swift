import AppKit
import LockScreenCore
import SwiftUI

@main
struct LockScreenApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

  var body: some Scene {
    WindowGroup {
      if AppConfiguration.backgroundMode {
        // The background scene only bootstraps AppKit. Building the full ritual
        // here would leave a hidden SwiftUI animation tree running forever.
        Color.clear
          .frame(minWidth: 900, minHeight: 640)
          .accessibilityHidden(true)
      } else {
        WindowedRitualView()
          .frame(minWidth: 900, minHeight: 640)
      }
    }
    .defaultSize(width: 1180, height: 780)
    .windowStyle(.hiddenTitleBar)
    .windowResizability(.contentMinSize)
  }
}

private struct WindowedRitualView: View {
  @StateObject private var coordinator = RitualCoordinator(
    initialTheme: AppConfiguration.initialTheme,
    vaultPasscode: AppConfiguration.vaultPasscode
  )

  var body: some View {
    LockScreenView(coordinator: coordinator)
      .onDisappear {
        coordinator.cancel()
        RitualArtwork.releaseCaches()
      }
  }
}

@MainActor
final class RitualRenderActivity: ObservableObject {
  // Each display has its own view, but the unlock task belongs to the session.
  let coordinator = RitualCoordinator(
    initialTheme: AppConfiguration.initialTheme,
    vaultPasscode: AppConfiguration.vaultPasscode,
    backgroundMode: AppConfiguration.backgroundMode
  )
  @Published private(set) var state = RitualRenderState()

  func present() {
    guard !state.isPresented else { return }
    state.present()
  }

  func retreat() {
    guard state.isPresented else { return }
    state.retreat()
    RitualArtwork.releaseCaches()
  }
}

struct HostedRitualView: View {
  @ObservedObject var activity: RitualRenderActivity

  var body: some View {
    LockScreenView(coordinator: activity.coordinator)
      .environment(\.ritualAnimationsPaused, activity.state.pausesAnimations)
  }
}
