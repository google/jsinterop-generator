# Description:
#   Upstream dependency for J2Wasm cleaner extern tests.
#

load(
    "//:jsinterop_generator.bzl",
    "jsinterop_generator",
)

package(
    default_applicable_licenses = ["//:license"],
    default_visibility = [
        "//javatests/jsinterop/generator/externs/j2wasm:__pkg__",
    ],
    licenses = ["notice"],
)

jsinterop_generator(
    name = "dep",
    srcs = ["dep.js"],
    generate_j2cl_build_test = False,
    generate_j2wasm_library = True,
)
