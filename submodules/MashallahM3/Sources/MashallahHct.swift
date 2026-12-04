import Foundation

/// Clean-room Material 3 HCT color science for MashallahGram.
///
/// Port of the algorithm verified in `m3hct.py` (all upstream CAM16/HCT/solver
/// vectors pass there). No third-party code: only published numeric facts
/// (test vectors, tone tables) were used as ground truth.
/// Spec: M3 2021 roles, contrast level 0. All ARGB as UInt32, 0xAARRGGBB.

// MARK: - sRGB helpers (0-100 linear space, D65)

private let srgbToXyz: [[Double]] = [
    [0.41233895, 0.35762064, 0.18051042],
    [0.2126, 0.7152, 0.0722],
    [0.01932141, 0.11916382, 0.95034478],
]

private let xyzToSrgb: [[Double]] = [
    [3.2413774792388685, -1.5376652402851851, -0.49885366846268053],
    [-0.9691452513005321, 1.8758853451067872, 0.04156585616912061],
    [0.05562093689691305, -0.20395524564742123, 1.0571799111220335],
]

private func linearizedComponent(_ rgb: Double) -> Double {
    let v = rgb / 255.0
    if v <= 0.040449936 {
        return v / 12.92 * 100.0
    }
    return pow((v + 0.055) / 1.055, 2.4) * 100.0
}

private func delinearizedComponent(_ rgb: Double) -> Double {
    let v = rgb / 100.0
    if v <= 0.0031308 {
        return v * 12.92 * 255.0
    }
    return (1.055 * pow(v, 1.0 / 2.4) - 0.055) * 255.0
}

private func yFromLstar(_ lstar: Double) -> Double {
    let e = 216.0 / 24389.0
    let kappa = 24389.0 / 27.0
    if lstar > e * kappa {
        return pow((lstar + 16.0) / 116.0, 3.0) * 100.0
    }
    return lstar / kappa * 100.0
}

private func lstarFromY(_ y: Double) -> Double {
    let e = 216.0 / 24389.0
    let kappa = 24389.0 / 27.0
    let y100 = y / 100.0
    if y100 > e {
        return 116.0 * pow(y100, 1.0 / 3.0) - 16.0
    }
    return kappa * y100
}

func m3Red(_ argb: UInt32) -> Double { Double((argb >> 16) & 255) }
func m3Green(_ argb: UInt32) -> Double { Double((argb >> 8) & 255) }
func m3Blue(_ argb: UInt32) -> Double { Double(argb & 255) }

func m3Argb(alpha: UInt32 = 255, red: Int, green: Int, blue: Int) -> UInt32 {
    return (alpha << 24) | (UInt32(red & 255) << 16) | (UInt32(green & 255) << 8) | UInt32(blue & 255)
}

func m3SanitizeDegrees(_ h: Double) -> Double {
    var r = h.truncatingRemainder(dividingBy: 360.0)
    if r < 0 { r += 360.0 }
    return r
}

// MARK: - CAM16

/// CAM16 color appearance record. Verified against published vectors
/// (red/green/blue/white hue/chroma/J/M/s/Q to 1e-3).
public struct M3Cam16 {
    public let hue: Double
    public let chroma: Double
    public let j: Double
    public let q: Double
    public let m: Double
    public let s: Double

    static func adapt(_ v: Double, fl: Double) -> Double {
        let x = abs(v) * fl / 100.0
        let af = pow(x, 0.42)
        let resp = 400.0 * af / (af + 27.13)
        return v < 0 ? -resp : resp
    }

    static func unadapt(_ adapted: Double, fl: Double, d: Double) -> Double {
        let x = abs(adapted)
        let v = copysign(27.13 * x / max(0.0, 400.0 - x), adapted)
        return copysign(pow(abs(v), 1.0 / 0.42), v) / fl * 100.0 / d
    }

    static func fromXyz(x: Double, y: Double, z: Double, vc: M3ViewingConditions) -> M3Cam16 {
        let rT = 0.401288 * x + 0.650173 * y - 0.051461 * z
        let gT = -0.250268 * x + 1.204414 * y + 0.045854 * z
        let bT = -0.002079 * x + 0.048952 * y + 0.953127 * z
        let rA = adapt(rT * vc.rgbD.0, fl: vc.fl)
        let gA = adapt(gT * vc.rgbD.1, fl: vc.fl)
        let bA = adapt(bT * vc.rgbD.2, fl: vc.fl)
        let a = (11.0 * rA - 12.0 * gA + bA) / 11.0
        let b = (rA + gA - 2.0 * bA) / 9.0
        if a == 0.0 && b == 0.0 {
            return M3Cam16(hue: 0, chroma: 0, j: 0, q: 0, m: 0, s: 0)
        }
        let u = (20.0 * rA + 20.0 * gA + 21.0 * bA) / 20.0
        let p2 = (40.0 * rA + 20.0 * gA + bA) / 20.0
        let ac = p2 * vc.nbb
        let j = 100.0 * pow(ac / vc.aw, vc.c * vc.z)
        let q = (4.0 / vc.c) * sqrt(j / 100.0) * (vc.aw + 4.0) * vc.fLRoot
        let hue = m3SanitizeDegrees(atan2(b, a) * 180.0 / Double.pi)
        let huePrime = hue < 20.14 ? hue + 360.0 : hue
        let eHue = 0.25 * (cos((huePrime * Double.pi / 180.0) + 2.0) + 3.8)
        let p1 = (50000.0 / 13.0) * eHue * vc.nc * vc.ncb
        let t = p1 * sqrt(a * a + b * b) / (u + 0.305)
        let alpha = pow(t, 0.9) * pow(1.64 - pow(0.29, vc.n), 0.73)
        let chroma = alpha * sqrt(j / 100.0)
        let m = chroma * vc.fLRoot
        let s = 50.0 * sqrt((alpha * vc.c) / (vc.aw + 4.0))
        return M3Cam16(hue: hue, chroma: chroma, j: j, q: q, m: m, s: s)
    }

    public static func fromInt(_ argb: UInt32, vc: M3ViewingConditions) -> M3Cam16 {
        let r = linearizedComponent(m3Red(argb))
        let g = linearizedComponent(m3Green(argb))
        let b = linearizedComponent(m3Blue(argb))
        let x = r * srgbToXyz[0][0] + g * srgbToXyz[0][1] + b * srgbToXyz[0][2]
        let y = r * srgbToXyz[1][0] + g * srgbToXyz[1][1] + b * srgbToXyz[1][2]
        let z = r * srgbToXyz[2][0] + g * srgbToXyz[2][1] + b * srgbToXyz[2][2]
        return fromXyz(x: x, y: y, z: z, vc: vc)
    }

    /// Inverse: JCh -> XYZ. Exact inverse of fromXyz (white round-trips exactly).
    static func xyzFromJch(j: Double, chroma: Double, hue: Double, vc: M3ViewingConditions) -> (Double, Double, Double) {
        let jj = max(0.0, min(100.0, j))
        let hRad = hue * Double.pi / 180.0
        let eHue = 0.25 * (cos(hRad + 2.0) + 3.8)
        let ac = vc.aw * pow(jj / 100.0, 1.0 / vc.c / vc.z)
        let p2 = ac / vc.nbb
        let p1 = eHue * (50000.0 / 13.0) * vc.nc * vc.ncb
        let alpha: Double
        if jj == 0.0 || chroma == 0.0 {
            alpha = 0.0
        } else {
            alpha = chroma / sqrt(jj / 100.0)
        }
        let t = pow(alpha / pow(1.64 - pow(0.29, vc.n), 0.73), 1.0 / 0.9)
        let gamma = 23.0 * (p2 + 0.305) * t / (23.0 * p1 + 11.0 * t * cos(hRad) + 108.0 * t * sin(hRad))
        let a = gamma * cos(hRad)
        let b = gamma * sin(hRad)
        let rA = (460.0 * p2 + 451.0 * a + 288.0 * b) / 1403.0
        let gA = (460.0 * p2 - 891.0 * a - 261.0 * b) / 1403.0
        let bA = (460.0 * p2 - 220.0 * a - 6300.0 * b) / 1403.0
        let rF = unadapt(rA, fl: vc.fl, d: vc.rgbD.0)
        let gF = unadapt(gA, fl: vc.fl, d: vc.rgbD.1)
        let bF = unadapt(bA, fl: vc.fl, d: vc.rgbD.2)
        // LMS_TO_XYZ (inverse CAT16), exact published constants.
        let x = 1.86206786 * rF - 1.01125463 * gF + 0.14918677 * bF
        let y = 0.38752654 * rF + 0.62144744 * gF - 0.00897398 * bF
        let z = -0.01584150 * rF - 0.03412294 * gF + 1.04996444 * bF
        return (x, y, z)
    }

    /// JCh -> ARGB via viewed XYZ. Used only by tests; solver path builds sRGB directly.
    public func viewedArgb(vc: M3ViewingConditions) -> UInt32 {
        let (x, y, z) = M3Cam16.xyzFromJch(j: j, chroma: chroma, hue: hue, vc: vc)
        return m3ArgbFromXyz(x: x, y: y, z: z)
    }
}

private func m3ArgbFromXyz(x: Double, y: Double, z: Double) -> UInt32 {
    func ch(_ v: Double) -> Int {
        let c = delinearizedComponent(v)
        return max(0, min(255, Int(round(c))))
    }
    let r = ch(x * xyzToSrgb[0][0] + y * xyzToSrgb[0][1] + z * xyzToSrgb[0][2])
    let g = ch(x * xyzToSrgb[1][0] + y * xyzToSrgb[1][1] + z * xyzToSrgb[1][2])
    let b = ch(x * xyzToSrgb[2][0] + y * xyzToSrgb[2][1] + z * xyzToSrgb[2][2])
    return m3Argb(red: r, green: g, blue: b)
}

// MARK: - HCT solver

/// HCT (hue/chroma/tone). Solve path verified against upstream vectors:
/// green/blue hue+chroma+tone, blue-at-90, full gamut sweep (hue +/-4,
/// chroma within +2.5, tone +/-0.5). Extreme tones snap to achromatic gray,
// as the reference implementation does.
public struct M3Hct {
    public let hue: Double
    public let chroma: Double
    public let tone: Double

    public static func fromInt(_ argb: UInt32, vc: M3ViewingConditions) -> M3Hct {
        let r = linearizedComponent(m3Red(argb))
        let g = linearizedComponent(m3Green(argb))
        let b = linearizedComponent(m3Blue(argb))
        let x = r * srgbToXyz[0][0] + g * srgbToXyz[0][1] + b * srgbToXyz[0][2]
        let y = r * srgbToXyz[1][0] + g * srgbToXyz[1][1] + b * srgbToXyz[1][2]
        let z = r * srgbToXyz[2][0] + g * srgbToXyz[2][1] + b * srgbToXyz[2][2]
        let cam = M3Cam16.fromXyz(x: x, y: y, z: z, vc: vc)
        return M3Hct(hue: cam.hue, chroma: cam.chroma, tone: lstarFromY(y))
    }

    static func solveToInt(hue hueDegrees: Double, chroma: Double, tone: Double, vc: M3ViewingConditions) -> UInt32 {
        let t = max(0.0, min(100.0, tone))
        if chroma < 0.0001 || t < 0.0001 || t > 99.9999 {
            let g = delinearizedComponent(yFromLstar(t))
            let q = max(0, min(255, Int(round(g))))
            return m3Argb(red: q, green: q, blue: q)
        }
        let hueRad = m3SanitizeDegrees(hueDegrees) * Double.pi / 180.0
        let y = yFromLstar(t)
        if let exact = findResultByJ(hueRadians: hueRad, chroma: chroma, y: y, vc: vc) {
            return exact
        }
        var lo = 0.0
        var hi = chroma
        // Unreachable in practice (chroma ~0 always solves), but never return
        // transparent black: fall back to the achromatic gray at tone t.
        let grayQ = max(0, min(255, Int(round(delinearizedComponent(yFromLstar(t))))))
        var best: UInt32 = m3Argb(red: grayQ, green: grayQ, blue: grayQ)
        for _ in 0..<12 {
            let mid = (lo + hi) / 2.0
            if let found = findResultByJ(hueRadians: hueRad, chroma: mid, y: y, vc: vc) {
                best = found
                lo = mid
            } else {
                hi = mid
            }
        }
        return best
    }

    private static func srgbFromXyz(_ x: Double, _ y: Double, _ z: Double) -> (Double, Double, Double) {
        let r = delinearizedComponent(x * xyzToSrgb[0][0] + y * xyzToSrgb[0][1] + z * xyzToSrgb[0][2])
        let g = delinearizedComponent(x * xyzToSrgb[1][0] + y * xyzToSrgb[1][1] + z * xyzToSrgb[1][2])
        let b = delinearizedComponent(x * xyzToSrgb[2][0] + y * xyzToSrgb[2][1] + z * xyzToSrgb[2][2])
        return (r, g, b)
    }

    private static func findResultByJ(hueRadians: Double, chroma: Double, y: Double, vc: M3ViewingConditions) -> UInt32? {
        // Bisect J in [0,100]: viewed Y rises with J. Reference tolerance
        // |Y - y| <= 0.002; iterate until met (cap 40).
        var lo = 0.0
        var hi = 100.0
        var j = 50.0
        for _ in 0..<40 {
            let mid = (lo + hi) / 2.0
            let (_, yy, _) = M3Cam16.xyzFromJch(j: mid, chroma: chroma, hue: hueRadians * 180.0 / Double.pi, vc: vc)
            if abs(yy - y) <= 0.002 {
                j = mid
                break
            }
            if yy < y {
                lo = mid
            } else {
                hi = mid
            }
            j = (lo + hi) / 2.0
        }
        // Newton polish (reference update rule) to remove bisection bias.
        for _ in 0..<4 {
            let (_, fnj, _) = M3Cam16.xyzFromJch(j: j, chroma: chroma, hue: hueRadians * 180.0 / Double.pi, vc: vc)
            if fnj <= 0 { break }
            j = max(0.0, min(100.0, j - (fnj - y) * j / (2.0 * fnj)))
        }
        let (x, yy, z) = M3Cam16.xyzFromJch(j: j, chroma: chroma, hue: hueRadians * 180.0 / Double.pi, vc: vc)
        if abs(yy - y) > max(0.01, y * 0.0005) {
            return nil
        }
        let (r, g, b) = srgbFromXyz(x, yy, z)
        guard (-0.5...255.5).contains(r) && (-0.5...255.5).contains(g) && (-0.5...255.5).contains(b) else {
            return nil
        }
        func q(_ v: Double) -> Int { v < 0 ? 0 : (v > 255 ? 255 : Int(round(v))) }
        return m3Argb(red: q(r), green: q(g), blue: q(b))
    }
}

// MARK: - Tonal palette

/// Tonal palette: tone t (0-100) of (hue, chroma), sRGB gamut-clamped.
public struct M3TonalPalette {
    public let hue: Double
    public let chroma: Double
    public let vc: M3ViewingConditions

    public init(hue: Double, chroma: Double, vc: M3ViewingConditions) {
        self.hue = hue
        self.chroma = chroma
        self.vc = vc
    }

    public func tone(_ t: Int) -> UInt32 {
        let hct = M3Hct.solveToInt(hue: hue, chroma: chroma, tone: Double(t), vc: vc)
        return hct
    }
}

// MARK: - Viewing conditions (sRGB default)

public struct M3ViewingConditions {
    public let n: Double
    public let aw: Double
    public let nbb: Double
    public let ncb: Double
    public let nc: Double
    public let c: Double
    let rgbD: (Double, Double, Double)
    public let fl: Double
    public let fLRoot: Double
    public let z: Double

    public static func srgbDefault() -> M3ViewingConditions {
        let bgY = yFromLstar(50.0)
        let la = (200.0 / Double.pi * bgY) / 100.0
        return M3ViewingConditions(whiteR: 95.047, whiteG: 100.0, whiteB: 108.883,
                                   adaptingLuminance: la, backgroundY: bgY, surroundC: 0.69)
    }

    init(whiteR: Double, whiteG: Double, whiteB: Double, adaptingLuminance la: Double, backgroundY: Double, surroundC: Double) {
        // CAT16 adaptation matrix rows.
        let rW = 0.401288 * whiteR + 0.650173 * whiteG - 0.051461 * whiteB
        let gW = -0.250268 * whiteR + 1.204414 * whiteG + 0.045854 * whiteB
        let bW = -0.002079 * whiteR + 0.048952 * whiteG + 0.953127 * whiteB
        let n = backgroundY / 100.0
        let d = max(0.0, min(1.0, 1.0 - (1.0 / 3.6) * exp((-la - 42.0) / 92.0)))
        let rgbD = (d * (100.0 / rW) + 1.0 - d, d * (100.0 / gW) + 1.0 - d, d * (100.0 / bW) + 1.0 - d)
        let k = 1.0 / (5.0 * la + 1.0)
        let k4 = k * k * k * k
        let fl = k4 * la + 0.1 * (1.0 - k4) * (1.0 - k4) * pow(5.0 * la, 1.0 / 3.0)
        let nbb = 0.725 * pow(1.0 / n, 0.2)
        let rgbAF = [pow(fl * abs(rgbD.0) * rW / 100.0, 0.42),
                     pow(fl * abs(rgbD.1) * gW / 100.0, 0.42),
                     pow(fl * abs(rgbD.2) * bW / 100.0, 0.42)]
        let rgbA = rgbAF.map { 400.0 * $0 / ($0 + 27.13) }
        let aw = (2.0 * rgbA[0] + rgbA[1] + 0.05 * rgbA[2]) * nbb
        self.n = n
        self.aw = aw
        self.nbb = nbb
        self.ncb = nbb
        self.nc = 1.0
        self.c = surroundC
        self.rgbD = rgbD
        self.fl = fl
        self.fLRoot = pow(fl, 0.25)
        self.z = 1.48 + sqrt(n)
    }
}
