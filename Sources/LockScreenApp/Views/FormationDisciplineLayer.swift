import LockScreenCore
import SwiftUI

/// The school-specific layer that makes each tracing option feel like a distinct formation.
struct FormationDisciplineLayer: View {
  let trajectory: FormationTrajectory
  let diameter: CGFloat
  let time: TimeInterval
  let energy: Double
  let isActivated: Bool

  var body: some View {
    switch trajectory {
    case .circle:
      fivePhaseFormation
    case .infinity:
      baguaFormation
    case .triangle:
      thunderFormation
    }
  }

  private var fivePhaseFormation: some View {
    FivePhaseCycleField(
      diameter: diameter,
      time: time,
      energy: energy,
      isActivated: isActivated
    )
    .equatable()
  }

  private var baguaFormation: some View {
    let rotation = -time * 5 - energy * 35
    let style = trajectory.visualStyle

    return ZStack {
      BaguaPeripheralField(
        time: time,
        energy: energy,
        isActivated: isActivated,
        style: style
      )
      .frame(width: diameter * 1.28, height: diameter * 1.28)

      OrbitingSubformationField(
        discipline: .bagua,
        time: time,
        energy: energy,
        isActivated: isActivated,
        style: style
      )
      .frame(width: diameter * 1.18, height: diameter * 1.18)

      BaguaFormationCanvas(
        time: time,
        energy: energy,
        isActivated: isActivated,
        style: style
      )

      Group {
        if let jade = RitualArtwork.bagua.image {
          Image(nsImage: jade)
            .resizable()
            .interpolation(.high)
            .frame(width: diameter * 0.26, height: diameter * 0.26)
            .clipShape(Circle())
        } else {
          Text("☯").font(.system(size: diameter * 0.14)).foregroundStyle(style.primary)
        }
      }
      .rotationEffect(.degrees(rotation))
      .shadow(color: style.primary.opacity(0.5), radius: 10 + energy * 12)

      ForEach(0..<2, id: \.self) { index in
        Circle()
          .fill(index == 0 ? Color.white : style.secondary)
          .frame(width: 5 + energy * 4, height: 5 + energy * 4)
          .shadow(color: style.primary, radius: 8)
          .offset(y: -diameter * 0.19)
          .rotationEffect(.degrees(Double(index) * 180 - rotation * 2))
      }
    }
    .frame(width: diameter, height: diameter)
  }

  private var thunderFormation: some View {
    let style = trajectory.visualStyle
    let flash = pow(max(0, sin(time * 5.7)), 14)

    return ZStack {
      OrbitingSubformationField(
        discipline: .thunder,
        time: time,
        energy: energy,
        isActivated: isActivated,
        style: style
      )
      .frame(width: diameter * 1.18, height: diameter * 1.18)

      ThunderFormationCanvas(
        time: time,
        energy: energy,
        isActivated: isActivated,
        style: style
      )

      LightningStormField(
        style: style,
        time: time,
        energy: energy,
        isActivated: isActivated,
        seedOffset: 8_111,
        presentation: .core
      )
      .frame(width: diameter * 0.74, height: diameter * 0.74)

      if let guardian = RitualArtwork.thunder.image {
        ZStack {
          RadialGradient(
            colors: [.black, .black.opacity(0.9), .clear],
            center: .center, startRadius: 0, endRadius: diameter * 0.17)
          Image(nsImage: guardian)
            .resizable()
            .interpolation(.high)
            .contrast(1 + flash * 0.22)
            .blendMode(.screen)
        }
        .frame(width: diameter * 0.34, height: diameter * 0.34)
      } else {
        Image(systemName: "bolt.fill")
          .font(.system(size: diameter * 0.057, weight: .black))
          .foregroundStyle(style.flare)
      }
    }
    .frame(width: diameter, height: diameter)
  }

}
