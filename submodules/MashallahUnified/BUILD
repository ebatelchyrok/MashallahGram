load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")

# MashallahUnified: the pure model behind the "All accounts" chat list (merging the chat lists of
# several accounts, local pins, unread totals). Foundation only, so it is testable on the host.
swift_library(
    name = "MashallahUnified",
    module_name = "MashallahUnified",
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

# Run with `./build-input/bazel-9.2.0-darwin-arm64 test //submodules/MashallahUnified:MashallahUnifiedTests`
swift_test(
    name = "MashallahUnifiedTests",
    srcs = glob([
        "Tests/**/*.swift",
    ]),
    deps = [
        ":MashallahUnified",
    ],
)
