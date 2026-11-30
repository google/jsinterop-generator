# Description:
#   Contains helper lib used by tests
#

load(
    "//:jsinterop_generator_import.bzl",
    "jsinterop_generator_import",
)

package(
    default_applicable_licenses = ["//:license"],
    default_visibility = [
        "//javatests/jsinterop/generator/externs:__subpackages__",
    ],
    licenses = ["notice"],
)

# In our test, we use a reference to native js types like Object or Array.
# In order to avoid generating java types for those types, we put its definitions in a separate lib
# and use it as a dependency or our test.
# We import handwritten java types so we don;t use the jsinterop generator for building dependencies
# of our tests.
jsinterop_generator_import(
    name = "natives",
    srcs = [
        "JsArray.java",
        "JsIterable.java",
        "JsObject.java",
    ],
    externs_srcs = ["native.js"],
    generate_j2wasm_build_test = True,
    generate_j2wasm_library = True,
    # TODO(b/576816812): Use a separate JsArray.java without Object varargs, which cannot cross
    # the Wasm-JS boundary.
    j2wasm_srcs = [
        "j2wasm/JsArray.java",
        "JsIterable.java",
        "JsObject.java",
    ],
    types_mapping_files = ["natives.types"],
)
