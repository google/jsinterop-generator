# Description:
#   Tests stripping of J2Wasm-incompatible APIs.
#

load(
    "//javatests/jsinterop/generator:jsinterop_generator_test.bzl",
    "jsinterop_generator_test",
)

package(
    default_applicable_licenses = ["//:license"],
    licenses = ["notice"],
)

jsinterop_generator_test(
    name = "j2wasm",
    srcs = ["j2wasm.js"],
    generate_j2wasm_golden_test = True,
    wildcard_types_files = ["wildcardtypes.txt"],
    deps = [
        "//javatests/jsinterop/generator/externs/j2wasm/dep",
        "//javatests/jsinterop/generator/externs/natives",
    ],
)
