# Description:
#   Tests dependency mechanism
#

load(
    "//:jsinterop_generator.bzl",
    "jsinterop_generator",
)

package(
    default_applicable_licenses = ["//:license"],
    default_visibility = ["//:__subpackages__"],
    licenses = ["notice"],
)

jsinterop_generator(
    name = "thirdparty",
    srcs = ["thirdparty.js"],
    generate_j2cl_build_test = False,
    generate_j2wasm_library = True,
    name_mapping_files = ["name_mapping.txt"],
    deps = [
        "//javatests/jsinterop/generator/externs/dependency/parentthirdparty",
    ],
)
