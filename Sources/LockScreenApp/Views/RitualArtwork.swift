import LockScreenCore
import SwiftUI

/// Resolve each bundled painting once, outside the per-frame drawing loops.
enum RitualArtwork: String, CaseIterable {
  case haloMetal = "HaloMetal"
  case haloWood = "HaloWood"
  case haloWater = "HaloWater"
  case haloFire = "HaloFire"
  case haloEarth = "HaloEarth"

  case grove = "Grove"
  case caldera = "Caldera"
  case tide = "Tide"
  case foundry = "Foundry"
  case stoneSea = "StoneSea"
  case baguaDawn = "BaguaDawn"
  case baguaVale = "BaguaVale"
  case vaultSatin = "VaultSatin"
  case ancientGate = "AncientGate"
  case dragonClaw = "DragonClaw"
  case dragonPlume = "DragonPlume"
  case dragonHead = "DragonHead"
  case emptyScroll = "EmptyScroll"
  case inkBoat = "InkBoat"

  case metal = "PhaseMetal"
  case wood = "PhaseWood"
  case water = "PhaseWater"
  case fire = "PhaseFire"
  case earth = "PhaseEarth"
  case bagua = "BaguaJade"
  case thunder = "ThunderSeal"
  case clouds = "CloudSea"
  case landscape = "InkScroll"
  case stars = "StarCloud"
  case corona = "SolarCorona"
  case lion = "GuardianBoss"
  case carving = "PineRelief"
  case vault = "VaultSteel"

  @MainActor private static var cache: [Self: NSImage] = [:]

  @MainActor var image: NSImage? {
    if let image = Self.cache[self] { return image }
    guard let url = Bundle.module.url(forResource: rawValue, withExtension: "png"),
      let image = NSImage(contentsOf: url)
    else { return nil }
    Self.cache[self] = image
    return image
  }

  @MainActor @ViewBuilder
  func background(size: CGSize) -> some View {
    if let image {
      Image(nsImage: image)
        .resizable()
        .interpolation(.high)
        .scaledToFill()
        .frame(width: size.width, height: size.height)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
  }
}

extension FivePhaseElement {
  var halo: RitualArtwork {
    switch self {
    case .metal: .haloMetal
    case .wood: .haloWood
    case .water: .haloWater
    case .fire: .haloFire
    case .earth: .haloEarth
    }
  }

  var setting: RitualArtwork {
    switch self {
    case .metal: .foundry
    case .wood: .grove
    case .water: .tide
    case .fire: .caldera
    case .earth: .stoneSea
    }
  }

  var artwork: RitualArtwork {
    switch self {
    case .metal: .metal
    case .wood: .wood
    case .water: .water
    case .fire: .fire
    case .earth: .earth
    }
  }
}
