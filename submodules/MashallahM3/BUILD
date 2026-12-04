load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")

# MashallahM3: Material 3 dynamic color engine (HCT/CAM16 + tonal palettes +
# 2021 scheme roles + Expressive tokens). Pure Swift + Foundation only, so the
# math is verifiable with a macOS host test (no simulator, no UI).
# Verified against upstream's published test vectors in m3hct.py (ALL OK;
# blue palette exact except 3 tones at +/-1 LSB, documented in Tests).
swift_library(
    name = "MashallahM3",
    module_name = "MashallahM3",
    srcs = glob([
        "Sources/**/*.swift",
    ]),
    copts = [
        "-warnings-as-errors",
    ],
    deps = [
    ],
    visibility = [
        "//visibility:public",
    ],
)

# Host (macOS) test: the module needs nothing but Foundation.
# Run with `./build-input/bazel-9.2.0-darwin-arm64 test //submodules/MashallahM3:MashallahM3Tests`
swift_test(
    name = "MashallahM3Tests",
    srcs = glob([
        "Tests/**/*.swift",
    ]),
    deps = [
        ":MashallahM3",
    ],
)
