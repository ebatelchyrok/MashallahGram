load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")

# MashallahGates: fork feature flags as a dependency-free latch.
# TelegramCore cannot depend on TelegramUIPreferences (it imports TelegramCore),
# so flags that state-machine code must read live here (Foundation only).
# Everything defaults to OFF = pixel-identical current behavior.
swift_library(
    name = "MashallahGates",
    module_name = "MashallahGates",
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
# Run with `./build-input/bazel-9.2.0-darwin-arm64 test //submodules/MashallahGates:MashallahGatesTests`
swift_test(
    name = "MashallahGatesTests",
    srcs = glob([
        "Tests/**/*.swift",
    ]),
    deps = [
        ":MashallahGates",
    ],
)
