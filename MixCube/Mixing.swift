import simd

typealias RGB = SIMD3<Float>

func lerp(_ a: RGB, _ b: RGB, _ t: Float) -> RGB {
    a + (b - a) * t
}

func toLinear(_ c: Float) -> Float {
    c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
}

func toSRGB(_ c: Float) -> Float {
    c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055
}

func toLinear(_ c: RGB) -> RGB { RGB(toLinear(c.x), toLinear(c.y), toLinear(c.z)) }
func toSRGB(_ c: RGB) -> RGB { RGB(toSRGB(c.x), toSRGB(c.y), toSRGB(c.z)) }

func rgbToRyb(_ c: RGB) -> RGB {
    let white = c.min()
    var r = c.x - white, g = c.y - white, b = c.z - white
    let maxRGB = max(r, g, b)

    var y = min(r, g)
    r -= y
    g -= y
    if b > 0 && g > 0 {
        b /= 2
        g /= 2
    }
    y += g
    b += g

    let maxRYB = max(r, y, b)
    let n = maxRYB > 0 ? maxRGB / maxRYB : 1
    return RGB(r, y, b) * n + white
}

func rybToRgb(_ c: RGB) -> RGB {
    let white = c.min()
    var r = c.x - white, y = c.y - white, b = c.z - white
    let maxRYB = max(r, y, b)

    var g = min(y, b)
    y -= g
    b -= g
    if b > 0 && g > 0 {
        b *= 2
        g *= 2
    }
    r += y
    g += y

    let maxRGB = max(r, g, b)
    let n = maxRGB > 0 ? maxRYB / maxRGB : 1
    return RGB(r, g, b) * n + white
}

func rgbToLab(_ c: RGB) -> RGB {
    let l = toLinear(c)
    let x = (0.4124 * l.x + 0.3576 * l.y + 0.1805 * l.z) / 0.95047
    let y = (0.2126 * l.x + 0.7152 * l.y + 0.0722 * l.z)
    let z = (0.0193 * l.x + 0.1192 * l.y + 0.9505 * l.z) / 1.08883
    func f(_ t: Float) -> Float { t > 0.008856 ? pow(t, 1 / 3) : 7.787 * t + 16 / 116 }
    return RGB(116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z)))
}

func labToRgb(_ c: RGB) -> RGB {
    let fy = (c.x + 16) / 116, fx = fy + c.y / 500, fz = fy - c.z / 200
    func g(_ f: Float) -> Float { f > 0.206897 ? f * f * f : (f - 16 / 116) / 7.787 }
    let x = g(fx) * 0.95047, y = g(fy), z = g(fz) * 1.08883
    let l = RGB(3.2406 * x - 1.5372 * y - 0.4986 * z,
                -0.9689 * x + 1.8758 * y + 0.0415 * z,
                0.0557 * x - 0.2040 * y + 1.0570 * z)
    return simd_clamp(toSRGB(simd_clamp(l, RGB(repeating: 0), RGB(repeating: 1))), RGB(repeating: 0), RGB(repeating: 1))
}

func rgbToHsv(_ c: RGB) -> RGB {
    let v = c.max(), d = v - c.min()
    guard d > 0 else { return RGB(0, 0, v) }
    var h: Float
    if v == c.x { h = (c.y - c.z) / d } else if v == c.y { h = (c.z - c.x) / d + 2 } else { h = (c.x - c.y) / d + 4 }
    h /= 6
    if h < 0 { h += 1 }
    return RGB(h, d / v, v)
}

func hsvToRgb(_ c: RGB) -> RGB {
    func k(_ n: Float) -> Float {
        let x = (n + c.x * 6).truncatingRemainder(dividingBy: 6)
        return c.z - c.z * c.y * max(0, min(x, 4 - x, 1))
    }
    return RGB(k(5), k(3), k(1))
}

func mixOnWheel(_ a: RGB, _ b: RGB, _ t: Float) -> RGB {
    var ha = rgbToHsv(a), hb = rgbToHsv(b)
    if ha.y == 0 { ha.x = hb.x }
    if hb.y == 0 { hb.x = ha.x }
    var dh = hb.x - ha.x
    if dh > 0.5 { dh -= 1 }
    if dh < -0.5 { dh += 1 }
    var h = ha.x + dh * t
    if h < 0 { h += 1 }
    if h >= 1 { h -= 1 }
    return hsvToRgb(RGB(h, ha.y + (hb.y - ha.y) * t, ha.z + (hb.z - ha.z) * t))
}

func reflectance(_ c: RGB) -> [Double] {
    let l = toLinear(c)
    var r = Double(l.x), g = Double(l.y), b = Double(l.z)
    let w = min(r, g, b)
    r -= w; g -= w; b -= w
    let cyan = min(g, b), magenta = min(r, b), yellow = min(r, g)
    let red = max(0, min(r - b, r - g))
    let green = max(0, min(g - b, g - r))
    let blue = max(0, min(b - g, b - r))
    return spectralBasis.map { k in
        max(1e-16, w * k[0] + cyan * k[1] + magenta * k[2] + yellow * k[3] + red * k[4] + green * k[5] + blue * k[6])
    }
}

func luminance(_ spectrum: [Double]) -> Double {
    var y = 0.0
    for i in 0..<spectralSize { y += spectrum[i] * spectralToXYZ[i].y }
    return y
}

func spectrumToRgb(_ spectrum: [Double]) -> RGB {
    var xyz = SIMD3<Double>(repeating: 0)
    for i in 0..<spectralSize { xyz += spectrum[i] * spectralToXYZ[i] }
    let l = RGB(Float(3.24096994190452 * xyz.x - 1.53738317757009 * xyz.y - 0.498610760293003 * xyz.z),
                Float(-0.969243636280879 * xyz.x + 1.87596750150772 * xyz.y + 0.0415550574071756 * xyz.z),
                Float(0.0556300796969936 * xyz.x - 0.203976958888976 * xyz.y + 1.05697151424287 * xyz.z))
    return simd_clamp(toSRGB(simd_clamp(l, RGB(repeating: 0), RGB(repeating: 1))), RGB(repeating: 0), RGB(repeating: 1))
}

func spectralMix(_ a: RGB, _ b: RGB, _ t: Float) -> RGB {
    let ra = reflectance(a), rb = reflectance(b)
    let ca = Double((1 - t) * (1 - t)) * luminance(ra)
    let cb = Double(t * t) * luminance(rb)
    var mixed = [Double](repeating: 0, count: spectralSize)
    for i in 0..<spectralSize {
        let ksA = (1 - ra[i]) * (1 - ra[i]) / (2 * ra[i])
        let ksB = (1 - rb[i]) * (1 - rb[i]) / (2 * rb[i])
        let ks = (ksA * ca + ksB * cb) / (ca + cb)
        mixed[i] = 1 + ks - (ks * ks + 2 * ks).squareRoot()
    }
    return spectrumToRgb(mixed)
}

func mixColors(_ a: RGB, _ b: RGB, _ t: Float, _ mode: MixMode) -> RGB {
    switch mode {
    case .srgb:
        return lerp(a, b, t)
    case .linear:
        return toSRGB(lerp(toLinear(a), toLinear(b), t))
    case .ryb:
        return rybToRgb(lerp(rgbToRyb(a), rgbToRyb(b), t))
    case .mixbox:
        var r: Float = 0, g: Float = 0, bl: Float = 0
        mixbox_lerp_float(a.x, a.y, a.z, b.x, b.y, b.z, t, &r, &g, &bl)
        return RGB(r, g, bl)
    case .lab:
        return labToRgb(lerp(rgbToLab(a), rgbToLab(b), t))
    case .wheel:
        return mixOnWheel(a, b, t)
    case .cmy:
        let one = RGB(repeating: 1)
        return one - lerp(one - a, one - b, t)
    case .spectral:
        return spectralMix(a, b, t)
    }
}
