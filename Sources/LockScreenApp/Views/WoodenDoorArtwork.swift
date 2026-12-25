import SwiftUI

struct WoodenDoorArtwork: View {
  let knockCount: Int

  private let darkWood = Color(red: 0.155, green: 0.07, blue: 0.026)
  private let warmWood = Color(red: 0.36, green: 0.16, blue: 0.055)
  private let edgeWood = Color(red: 0.055, green: 0.022, blue: 0.01)
  private let brass = Color(red: 0.8, green: 0.57, blue: 0.25)

  @State private var rippleProgress = 1.0
  @Environment(\.ritualMotionReduced) private var ritualMotionReduced

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size

      ZStack {
        LinearGradient(
          colors: [edgeWood, darkWood, warmWood.opacity(0.82), darkWood, edgeWood],
          startPoint: .leading,
          endPoint: .trailing
        )

        RitualArtwork.ancientGate.background(size: size)
          .overlay(edgeWood.opacity(0.16))
        knockSeals(size: size)
        knockResponse(size: size)
      }
      .task(id: knockCount) {
        guard knockCount > 0, !ritualMotionReduced else {
          rippleProgress = 1
          return
        }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { rippleProgress = 0 }
        await Task.yield()
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.68)) {
          rippleProgress = 1
        }
      }
    }
  }

  private func knockSeals(size: CGSize) -> some View {
    VStack(spacing: 13) {
      ForEach(0..<3, id: \.self) { index in
        Diamond()
          .fill(index < knockCount ? brass : edgeWood)
          .overlay(Diamond().stroke(brass.opacity(0.62), lineWidth: 1))
          .frame(width: 8, height: 8)
          .shadow(color: index < knockCount ? Color.orange.opacity(0.9) : .clear, radius: 6)
      }
    }
    .position(x: size.width / 2, y: size.height * 0.68)
    .allowsHitTesting(false)
  }

  private func knockResponse(size: CGSize) -> some View {
    let remaining = 1 - rippleProgress
    let unit = min(size.width, size.height)

    return ZStack {
      ForEach(0..<3, id: \.self) { index in
        let delayedProgress = max(
          0,
          min(1, rippleProgress * 1.24 - Double(index) * 0.13)
        )
        let diameter = unit * (0.18 + delayedProgress * (0.7 + Double(index) * 0.12))
        Circle()
          .stroke(
            brass.opacity((1 - delayedProgress) * (0.72 - Double(index) * 0.11)),
            lineWidth: 5 - CGFloat(index) * 0.8
          )
          .frame(width: diameter, height: diameter)
          .shadow(color: Color.orange.opacity((1 - delayedProgress) * 0.3), radius: 10)
      }

      RoundedRectangle(cornerRadius: 8)
        .stroke(brass.opacity(remaining * 0.32), lineWidth: 3)
        .frame(
          width: size.width * (0.78 + rippleProgress * 0.14),
          height: size.height * (0.6 + rippleProgress * 0.28)
        )

      RadialGradient(
        colors: [Color.orange.opacity(remaining * 0.16), .clear],
        center: .center,
        startRadius: 0,
        endRadius: max(size.width, size.height) * 0.42
      )
    }
    .blendMode(.plusLighter)
    .allowsHitTesting(false)
  }

}

private struct Diamond: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.midX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
      path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
      path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
      path.closeSubpath()
    }
  }
}
