# Description:
#   Tests conversion of a simple type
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
    name = "simpleclass",
    srcs = ["simpleclass.js"],
    deps = ["//javatests/jsinterop/generator/externs/natives"],
)
