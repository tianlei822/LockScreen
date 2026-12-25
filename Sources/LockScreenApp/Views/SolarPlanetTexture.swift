import CoreGraphics
import Foundation
import ImageIO
import simd

struct SolarSphereSample {
  // Store scalars to avoid SIMD3 padding in the cached projection grid.
  let x: Double
  let y: Double
  let z: Double
  var normal: SIMD3<Double> { SIMD3(x, y, z) }
  let u: Double
  let v: Double

  func illumination(light: SIMD3<Double>) -> Double {
    let diffuse = max(0, simd_dot(normal, light))
    // A small fill keeps the night side readable in the decorative atlas.
    return (0.28 + 0.72 * sqrt(diffuse)) * (0.78 + z * 0.22)
  }
}

enum SolarSphereProjection {
  static func sample(x: Double, y: Double, tilt: Double = 0) -> SolarSphereSample? {
    let squaredRadius = x * x + y * y
    guard squaredRadius <= 1 else { return nil }
    let z = sqrt(max(0, 1 - squaredRadius))
    // Only the texture rotates. Lighting remains in screen space.
    let east = x * cos(tilt) + y * sin(tilt)
    let south = y * cos(tilt) - x * sin(tilt)
    return SolarSphereSample(
      x: x, y: y, z: z,
      u: 0.5 + atan2(east, z) / (2 * .pi),
      v: 0.5 + asin(max(-1, min(1, south))) / .pi
    )
  }
}

/// Art direction for the atlas. Tilt is the projected equator angle, shared with the rings.
enum PlanetAppearance: String {
  case mercury = "Mercury"
  case venus = "Venus"
  case mars = "Mars"
  case jupiter = "Jupiter"
  case saturn = "Saturn"
  case uranus = "Uranus"
  case neptune = "Neptune"

  var tilt: Double {
    switch self {
    case .saturn: -0.25
    case .uranus: 1.12
    case .neptune, .mars: -0.4
    case .venus, .jupiter, .mercury: -0.05
    }
  }

  var haze: SIMD3<Double> {
    switch self {
    case .mercury: .zero
    case .mars: SIMD3(95, 41, 22)
    case .venus, .saturn, .jupiter: SIMD3(100, 80, 56)
    case .neptune, .uranus: SIMD3(68, 165, 248)
    }
  }
}

/// Small projected discs; only the latest frame for each planet is retained.
@MainActor
enum SolarPlanetTextureRenderer {
  // Keep the sample cache bounded when a preview window is resized.
  static func resolution(for name: String, diameter: CGFloat) -> Int {
    if name == "Sun" { return diameter > 112 ? 288 : 224 }
    // Small moving discs need less detail than the magnified view.
    switch diameter {
    case ...34: return 48
    case ...46: return 64
    case ...68: return 96
    case ...92: return 128
    case ...120: return 160
    default: return 192
    }
  }

  private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
  private static let bitmapInfo = CGBitmapInfo.byteOrder32Big.union(
    CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
  )
  private struct Projection: Hashable {
    let tilt: Double
    let resolution: Int
  }
  private struct DiscPixel {
    let offset: Int
    let sample: SolarSphereSample
  }
  private static var projected: [Projection: [DiscPixel]] = [:]
  private static func planetSamples(tilt: Double, resolution: Int) -> [DiscPixel] {
    let key = Projection(tilt: tilt, resolution: resolution)
    if let cached = projected[key] { return cached }
    let result = samples(resolution: resolution, tilt: tilt)
    projected[key] = result
    return result
  }

  private static func samples(resolution: Int, tilt: Double = 0) -> [DiscPixel] {
    var pixels: [DiscPixel] = []
    pixels.reserveCapacity(Int(Double.pi * Double(resolution * resolution) / 4) + resolution)
    for index in 0..<resolution * resolution {
      if let sample = SolarSphereProjection.sample(
        x: (Double(index % resolution) + 0.5) / Double(resolution) * 2 - 1,
        y: (Double(index / resolution) + 0.5) / Double(resolution) * 2 - 1, tilt: tilt
      ) {
        pixels.append(DiscPixel(offset: index * 4, sample: sample))
      }
    }
    return pixels
  }

  private static var textures: [String: PlanetTexture] = [:]
  private static var frames:
    [String: (phase: Double, cloudPhase: Double, light: SIMD3<Double>, image: CGImage)] = [:]

  static func releaseCache() {
    frames.removeAll()
    projected.removeAll()
    textures.removeAll()
  }

  static func image(
    name: String, spin: Double, light: SIMD3<Double>, cloudDrift: Double = 0, diameter: CGFloat = 80
  )
    -> CGImage?
  {
    let resource: String
    switch name {
    case "Venus": resource = "venus_atmosphere"
    case "Earth": resource = "earth_daymap"
    default: resource = name.lowercased()
    }
    let style = PlanetAppearance(rawValue: name)
    guard let surfaceTexture = texture(named: resource, style: style), spin.isFinite,
      cloudDrift.isFinite
    else {
      return nil
    }
    let turn = spin / (2 * .pi)
    // Reuse an exact render within this frame (e.g. the hover lens). Even
    // sub-pixel changes matter for the next frame's bilinear texture lookup.
    let phase = turn - floor(turn)
    let cloudPhase = name == "Earth" ? cloudDrift - floor(cloudDrift) : 0
    let resolution = resolution(for: name, diameter: diameter)
    if let frame = frames[name], frame.phase == phase, frame.cloudPhase == cloudPhase,
      frame.light == light, frame.image.width == resolution
    {
      return frame.image
    }
    let direction = simd_length(light) > 0 ? simd_normalize(light) : SIMD3(0, 0, 1)
    let clouds = name == "Earth" ? texture(named: "earth_clouds") : nil
    let samples = planetSamples(tilt: style?.tilt ?? 0, resolution: resolution)
    var pixels = [UInt8](repeating: 0, count: resolution * resolution * 4)
    let halfVector = direction + SIMD3<Double>(0, 0, 1)
    let reflection = simd_length(halfVector) > 0 ? simd_normalize(halfVector) : .zero
    for pixel in samples {
      let sample = pixel.sample
      let u = sample.u + phase
      let v = sample.v
      var color = surfaceTexture.color(u: u, v: v)
      var scatter = SIMD3<Double>.zero
      if let style {
        let rim = 1 - sample.z
        let day = max(0, simd_dot(sample.normal, direction))
        scatter = style.haze * (rim * rim * (0.22 + day))
        switch style {
        case .mercury, .mars:
          let neighbor = surfaceTexture.color(u: u + direction.x / 512, v: v + direction.y / 256)
          let relief = max(-36, min(36, (color.x - neighbor.x) * 1.4))
          color += SIMD3(repeating: relief)
          if style == .mars {
            let ice = min(0.92, max(0, (abs(v - 0.5) - 0.374 + 0.012 * sin(38 * u)) * 16))
            color = color * (1 - ice) + SIMD3(248, 232, 216) * ice
          }
        case .venus, .jupiter, .saturn:
          break  // Tint and bands are fixed in the rotating texture.
        case .uranus, .neptune:
          let polar = max(0, abs(v - 0.5) - 0.2)
          color += SIMD3(92, 82, 70) * polar
          if style == .neptune {
            let longitude = u - floor(u) - 0.53
            let latitude = v - 0.59 + longitude * 0.1
            let spot = longitude * longitude * 850 + latitude * latitude * 1450
            color *= 1 - 0.56 * max(0, 1 - spot)
            let cloud = max(0, 1 - abs(spot - 1) * 2.8) * max(0, -latitude * 38)
            color += SIMD3(repeating: cloud * 115)
          }
        }
      }
      if let clouds {
        let cloud = clouds.color(u: sample.u + phase + 0.025 + cloudPhase, v: sample.v).x / 255
        let coverage = min(0.92, cloud * 0.88)
        let daylight = max(0, simd_dot(sample.normal, direction))
        let ocean = min(1, max(0, (color.z - color.y) / 50))
        let glint = pow(max(0, simd_dot(sample.normal, reflection)), 78)
        let limb = pow(1 - sample.z, 2)
        scatter =
          SIMD3(55, 130, 205) * limb * sqrt(daylight)
          + SIMD3(125, 110, 86) * (glint * ocean * daylight * (1 - coverage))
        color = color * (1 - coverage) + SIMD3<Double>(repeating: 248) * coverage
      }
      let brightness =
        name == "Sun" ? 0.72 + sample.z * 0.28 : sample.illumination(light: direction)
      let coverage = min(1, sample.z * sample.z * Double(resolution) * 0.5)
      let offset = pixel.offset
      for channel in 0..<3 {
        let radiance = min(255, max(0, color[channel] * brightness + scatter[channel]))
        pixels[offset + channel] = UInt8(radiance * coverage)
      }
      pixels[offset + 3] = UInt8(255 * coverage)
    }
    guard let provider = CGDataProvider(data: Data(pixels) as CFData),
      let image = CGImage(
        width: resolution, height: resolution, bitsPerComponent: 8, bitsPerPixel: 32,
        bytesPerRow: resolution * 4, space: colorSpace, bitmapInfo: bitmapInfo,
        provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
      )
    else { return nil }
    frames[name] = (phase, cloudPhase, light, image)
    return image
  }

  private static func texture(named name: String, style: PlanetAppearance? = nil) -> PlanetTexture?
  {
    if let texture = textures[name] { return texture }
    guard let url = Bundle.module.url(forResource: "2k_\(name)", withExtension: "jpg"),
      let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
      let context = CGContext(
        data: nil, width: 1_024, height: 512, bitsPerComponent: 8, bytesPerRow: 1_024 * 4,
        space: colorSpace, bitmapInfo: bitmapInfo.rawValue
      )
    else { return nil }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: 1_024, height: 512))
    guard let data = context.data else { return nil }
    var texture = PlanetTexture(
      pixels: Array(
        UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: 1_024 * 512 * 4)
      )
    )
    texture.applyBands(style)
    textures[name] = texture
    return texture
  }

  private struct PlanetTexture {
    var pixels: [UInt8]

    // These clouds stay fixed in longitude and latitude. Bake them once on
    // decode, before bilinear sampling, instead of per pixel on every frame.
    mutating func applyBands(_ style: PlanetAppearance?) {
      guard let style, style != .mercury, style != .mars else { return }
      let ice = style == .uranus || style == .neptune
      let contrast = ice ? 1.0 : (style == .saturn ? 1.65 : 1.28)
      let strength = ice ? 7.0 : (style == .saturn ? 10.0 : 5.0)
      let columns = (0..<1024).map { x in
        let angle = 2 * Double.pi * Double(x) / 1024
        let shift = ice ? 0.3 * cos(2 * angle) : 0.6 * sin(5 * angle)
        return (cos(shift), sin(shift))
      }
      for y in 0..<512 {
        let v = Double(y) / 511
        let latitude = (ice ? 97.0 : 113.0) * v
        let a = sin(latitude) * strength
        let b = cos(latitude) * strength
        let base = 164 * (1 - contrast) + (ice ? 0 : 0.5 * sin(227 * v) * strength)
        for x in 0..<1024 {
          let offset = (y * 1024 + x) * 4
          let tint = base + a * columns[x].0 + b * columns[x].1
          for channel in offset..<(offset + 3) {
            pixels[channel] = UInt8(clamping: Int(Double(pixels[channel]) * contrast + tint + 0.5))
          }
        }
      }
    }

    func color(u: Double, v: Double) -> SIMD3<Double> {
      let x = (u - floor(u)) * 1_024
      let y = min(511, max(0, v * 511))
      let x0 = Int(x) % 1_024
      let x1 = (x0 + 1) % 1_024
      let y0 = Int(y)
      let y1 = min(511, y0 + 1)
      let fx = x - floor(x)
      let fy = y - floor(y)
      func pixel(_ x: Int, _ y: Int) -> SIMD3<Double> {
        let offset = (y * 1_024 + x) * 4
        return SIMD3(Double(pixels[offset]), Double(pixels[offset + 1]), Double(pixels[offset + 2]))
      }
      let top = pixel(x0, y0) * (1 - fx) + pixel(x1, y0) * fx
      let bottom = pixel(x0, y1) * (1 - fx) + pixel(x1, y1) * fx
      return top * (1 - fy) + bottom * fy
    }
  }
}
