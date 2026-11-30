load(
    "//javatests/jsinterop/generator:jsinterop_generator_test.bzl",
    "jsinterop_generator_test",
)

package(
    default_applicable_licenses = ["//:license"],
    licenses = ["notice"],
)

jsinterop_generator_test(
    name = "nullabletypes",
    srcs = ["nullabletypes.js"],
    deps = ["//javatests/jsinterop/generator/externs/natives"],
)
