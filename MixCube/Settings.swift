import SwiftUI

enum MixMode: Int, CaseIterable, Identifiable {
    case srgb
    case linear, ryb, mixbox
    case lab, wheel, cmy
    case spectral

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .srgb: return "sRGB (straight line)"
        case .linear: return "Linear RGB"
        case .ryb: return "RYB"
        case .mixbox: return "Mixbox"
        case .lab: return "Lab"
        case .wheel: return "HSV wheel"
        case .cmy: return "CMY (= sRGB)"
        case .spectral: return "Spectral (Kubelka-Munk)"
        }
    }

    var lineColor: SIMD3<Float> {
        switch self {
        case .srgb: return [1.0, 1.0, 1.0]
        case .linear: return [1.0, 0.62, 0.15]
        case .ryb: return [1.0, 0.35, 0.80]
        case .mixbox: return [0.25, 0.90, 1.0]
        case .lab: return [0.55, 1.0, 0.45]
        case .wheel: return [0.75, 0.60, 1.0]
        case .cmy: return [1.0, 0.92, 0.35]
        case .spectral: return [1.0, 0.45, 0.40]
        }
    }
}

struct Settings: Equatable {
    var colorA = Color(red: 0.0, green: 0.13, blue: 0.52)
    var colorB = Color(red: 0.99, green: 0.83, blue: 0.0)
    var modes: Set<MixMode> = [.srgb, .ryb, .mixbox]
    var ownColor = true
    var linearAxes = false
    var t: Float = 0.5

    var activeModes: [MixMode] {
        MixMode.allCases.filter { modes.contains($0) }
    }

    func place(_ c: SIMD3<Float>) -> SIMD3<Float> {
        linearAxes ? toLinear(c) : c
    }
}

enum Layout {
    static let stripHeight: CGFloat = 30
}

extension Color {
    var rgb: SIMD3<Float> {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .black
        return [Float(c.redComponent), Float(c.greenComponent), Float(c.blueComponent)]
    }
}
