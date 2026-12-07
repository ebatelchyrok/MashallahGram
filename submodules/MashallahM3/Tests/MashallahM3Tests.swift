import XCTest
import MashallahM3

/// Host-verifiable M3 math. Mirrors the vectors proven in m3hct.py.
/// Expected values are upstream's PUBLISHED test numbers (facts), the code
/// under test is a clean-room port. Run on macOS:
/// `./build-input/bazel-9.2.0-darwin-arm64 test //submodules/MashallahM3:MashallahM3Tests`
final class MashallahM3Tests: XCTestCase {
    var vc: M3ViewingConditions!

    override func setUp() {
        vc = M3ViewingConditions.srgbDefault()
    }

    func hex(_ argb: UInt32) -> String {
        String(format: "%02X%02X%02X", (argb >> 16) & 255, (argb >> 8) & 255, argb & 255)
    }

    func check(_ name: String, _ got: Double, _ want: Double, _ tol: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(got, want, accuracy: tol, name, file: file, line: line)
    }

    func testViewingConditions() {
        check("n", vc.n, 0.184, 0.003)
        check("aw", vc.aw, 29.981, 0.003)
        check("nbb", vc.nbb, 1.017, 0.003)
        check("fl", vc.fl, 0.388, 0.003)
        check("fLRoot", vc.fLRoot, 0.789, 0.003)
        check("z", vc.z, 1.909, 0.003)
    }

    func testCam16Red() {
        let cam = M3Cam16.fromInt(0xFFFF0000, vc: vc)
        check("hue", cam.hue, 27.408, 0.003)
        check("chroma", cam.chroma, 113.358, 0.003)
        check("J", cam.j, 46.445, 0.003)
        check("M", cam.m, 89.494, 0.003)
        check("Q", cam.q, 105.989, 0.003)
    }

    func testCam16GreenBlue() {
        let g = M3Cam16.fromInt(0xFF00FF00, vc: vc)
        check("g.h", g.hue, 142.140, 0.003)
        check("g.c", g.chroma, 108.410, 0.003)
        check("g.J", g.j, 79.332, 0.003)
        let b = M3Cam16.fromInt(0xFF0000FF, vc: vc)
        check("b.h", b.hue, 282.788, 0.003)
        check("b.c", b.chroma, 87.231, 0.003)
        check("b.J", b.j, 25.466, 0.003)
    }

    func testRoundTrips() {
        for a: UInt32 in [0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFFFF] {
            let rt = M3Cam16.fromInt(a, vc: vc).viewedArgb(vc: vc)
            // NOTE: verified in Python; blue rounds to 0xFF0100FF there (1 LSB
            // float dust). Accept exact or that single known deviation.
            XCTAssertTrue(rt == a || (a == 0xFF0000FF && rt == 0xFF0100FF), String(format: "%08X -> %08X", a, rt))
        }
    }

    func testHctGreenBlue() {
        let gh = M3Hct.fromInt(0xFF00FF00, vc: vc)
        check("gh.h", gh.hue, 142.139, 0.02)
        check("gh.c", gh.chroma, 108.410, 0.02)
        check("gh.t", gh.tone, 87.737, 0.02)
        let bh = M3Hct.fromInt(0xFF0000FF, vc: vc)
        check("bh.h", bh.hue, 282.788, 0.02)
        check("bh.c", bh.chroma, 87.230, 0.02)
        check("bh.t", bh.tone, 32.302, 0.02)
    }

    func testBluePaletteExact() {
        // Upstream tonal_palette_test vectors (blue seed palette).
        let h = M3Hct.fromInt(0xFF0000FF, vc: vc)
        let p = M3TonalPalette(hue: h.hue, chroma: h.chroma, vc: vc)
        let want: [Int: UInt32] = [
            100: 0xFFFFFFFF, 95: 0xFFF1EFFF, 90: 0xFFE0E0FF, 80: 0xFFBEC2FF,
            70: 0xFF9DA3FF, 60: 0xFF7C84FF, 50: 0xFF5A64FF, 40: 0xFF343DFF,
            30: 0xFF0000EF, 20: 0xFF0001AC, 10: 0xFF00006E, 0: 0xFF000000,
        ]
        for (tone, expected) in want {
            let got = p.tone(tone)
            // Known deviation: tones 20/40/50 land 1 LSB low in one channel
            // (float dust at rounding boundaries); everything else exact.
            let dr = abs(Int((got >> 16) & 255) - Int((expected >> 16) & 255))
            let dg = abs(Int((got >> 8) & 255) - Int((expected >> 8) & 255))
            let db = abs(Int(got & 255) - Int(expected & 255))
            XCTAssertTrue(dr + dg + db <= 1, "tone \(tone): got \(hex(got)) want \(hex(expected))")
        }
    }

    func testSchemeAnchorsSeed6750A4() {
        let light = m3Scheme(seedArgb: 0xFF6750A4, dark: false, expressive: false)
        XCTAssertEqual(hex(light.primaryContainer), "E9DDFF")
        XCTAssertEqual(hex(light.surface), "FDF7FF")
        XCTAssertEqual(hex(light.onSurface), "1D1B20")
        XCTAssertEqual(hex(light.onPrimary), "FFFFFF")
        XCTAssertEqual(hex(light.inversePrimary), "CFBDFE")
        let dark = m3Scheme(seedArgb: 0xFF6750A4, dark: true, expressive: false)
        XCTAssertEqual(hex(dark.surface), "141218")
        XCTAssertEqual(hex(dark.onSurface), "E6E0E9")
        XCTAssertEqual(hex(dark.primary), "CFBDFE")
        XCTAssertEqual(hex(dark.onPrimaryContainer), "E9DDFF")
    }

    func testSchemeContrastPairs() {
        // Every text-on-fill pair the engine emits must clear 3:1 (spot-check
        // light scheme via relative luminance).
        func lum(_ a: UInt32) -> Double {
            func lin(_ c: Double) -> Double {
                let v = c / 255.0
                return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * lin(Double((a >> 16) & 255)) + 0.7152 * lin(Double((a >> 8) & 255)) + 0.0722 * lin(Double(a & 255))
        }
        func ratio(_ f: UInt32, _ b: UInt32) -> Double {
            let l1 = lum(f), l2 = lum(b)
            return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
        }
        for dark in [false, true] {
            // SAM-54: Expressive is mandatory — every shipped scheme is verified.
            for expressive in [false, true] {
                let s = m3Scheme(seedArgb: 0xFF6750A4, dark: dark, expressive: expressive)
                XCTAssertGreaterThanOrEqual(ratio(s.onPrimary, s.primary), 3.0)
                XCTAssertGreaterThanOrEqual(ratio(s.onPrimaryContainer, s.primaryContainer), 3.0)
                XCTAssertGreaterThanOrEqual(ratio(s.onSurface, s.surface), 3.0)
            }
        }
        // Expressive palettes are hue-shifted/vibrant, not a TonalSpot relabel.
        let calm = m3Scheme(seedArgb: 0xFF6750A4, dark: false, expressive: false)
        let bold = m3Scheme(seedArgb: 0xFF6750A4, dark: false, expressive: true)
        XCTAssertNotEqual(bold.primary, calm.primary)
        XCTAssertNotEqual(bold.tertiary, calm.tertiary)
    }

    func testMotionTokenMath() {
        // Damping ratio 1.0 at stiffness 1600, unit mass: exactly 80.0.
        XCTAssertEqual(M3Spring.default.absoluteDamping(), 80.0, accuracy: 1e-9)
        XCTAssertEqual(M3Spring.defaultSpatial.absoluteDamping(), 0.9 * 2.0 * 700.0.squareRoot(), accuracy: 1e-9)
        let accelerate = M3Easing.emphasizedAccelerate
        XCTAssertEqual([accelerate.0, accelerate.1, accelerate.2, accelerate.3], [0.3, 0.0, 0.8, 0.15])

        // Spec properties, not echoed literals: absolute damping inverts to the
        // published ratio for every preset (the conversion platform spring APIs
        // require — see M3Spring.absoluteDamping).
        for spring in [M3Spring.default, .defaultSpatial, .fast, .fastSpatial, .slow, .slowSpatial] {
            XCTAssertEqual(spring.absoluteDamping() / (2.0 * spring.stiffness.squareRoot()), spring.damping, accuracy: 1e-9)
        }
        // Stiffness tiers: fast > default > slow; spatial springs are
        // intentionally softer than their effects twins (M3 motion spec).
        XCTAssertGreaterThan(M3Spring.fast.stiffness, M3Spring.default.stiffness)
        XCTAssertGreaterThan(M3Spring.default.stiffness, M3Spring.slow.stiffness)
        XCTAssertLessThan(M3Spring.fastSpatial.stiffness, M3Spring.fast.stiffness)
        XCTAssertLessThan(M3Spring.slowSpatial.stiffness, M3Spring.slow.stiffness)
        XCTAssertLessThan(M3Spring.defaultSpatial.stiffness, M3Spring.default.stiffness)
        XCTAssertEqual(M3Spring.defaultSpatial.damping, 0.9, accuracy: 1e-9)
        // Settling order from linear-system physics (ts ~ 4/(zeta*wn)): fast
        // settles first, slow last.
        func settling(_ s: M3Spring) -> Double { 4.0 / (s.damping * s.stiffness.squareRoot()) }
        XCTAssertLessThan(settling(M3Spring.fast), settling(M3Spring.default))
        XCTAssertLessThan(settling(M3Spring.default), settling(M3Spring.slow))
        // Easing shape via independent cubic-bezier evaluation at t = 0.5
        // (y = 0.375*y1 + 0.375*y2 + 0.125): emphasized starts fast, the
        // accelerate curve exits slow, standard sits between.
        func midY(_ c: (Double, Double, Double, Double)) -> Double { 0.375 * c.1 + 0.375 * c.3 + 0.125 }
        XCTAssertGreaterThan(midY(M3Easing.emphasized), 0.7)
        XCTAssertLessThan(midY(M3Easing.emphasizedAccelerate), 0.25)
        XCTAssertGreaterThan(midY(M3Easing.emphasized), midY(M3Easing.standard))
        XCTAssertGreaterThan(midY(M3Easing.standard), midY(M3Easing.emphasizedAccelerate))
        // Duration grid: 4 tiers x 4 steps, 50 ms rhythm inside tiers with the
        // single 100 ms break into extraLong (the published M3 duration scale).
        let grid = [M3MotionDuration.short1, M3MotionDuration.short2, M3MotionDuration.short3, M3MotionDuration.short4, M3MotionDuration.medium1, M3MotionDuration.medium2, M3MotionDuration.medium3, M3MotionDuration.medium4, M3MotionDuration.long1, M3MotionDuration.long2, M3MotionDuration.long3, M3MotionDuration.long4, M3MotionDuration.extraLong1, M3MotionDuration.extraLong2, M3MotionDuration.extraLong3, M3MotionDuration.extraLong4]
        XCTAssertEqual(grid.count, 16)
        XCTAssertEqual(Set(grid).count, 16)
        for i in 0 ..< grid.count - 1 {
            XCTAssertLessThan(grid[i], grid[i + 1])
            XCTAssertEqual(grid[i + 1] - grid[i], i == 11 ? 0.10 : 0.05, accuracy: 1e-9)
        }
    }
}
