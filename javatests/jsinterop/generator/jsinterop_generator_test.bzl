"""jsinterop_generator_test build macro.

Defines an integration test for the JsInteropGenerator

Each call defines two tests:
- `name`: checks the output without --enable_j2wasm against the `*.java.txt` golden files
- `name-j2wasm` (if `generate_j2wasm_golden_test = True`): checks the output generated with
  --enable_j2wasm against the `*.java.j2wasm.txt` golden files
    - generates `Foo.java.j2wasm.txt` if the generated output differs from `Foo.java.txt`
    - `<incompatible j2wasm class>` indicates that `Foo` is not generated at all

Regenerate both with gen_jsinterop_golden.py

Example usage:

jsinterop_generator_test(
        name = "SimpleTest",
        srcs = ["test.d.ts"],
)

"""

load("@rules_shell//shell:sh_test.bzl", "sh_test")
load(
    "//:jsinterop_generator.bzl",
    "JS_INTEROP_J2WASM_RULE_NAME_PATTERN",
    "JS_INTEROP_RULE_NAME_PATTERN",
    "jsinterop_generator",
)

def jsinterop_generator_test(
        name,
        srcs,
        extension_type_prefix = None,
        global_scope_class_name = None,
        name_mapping_files = [],
        deps = [],
        j2cl_test_externs_list = None,
        integer_entities_files = [],
        wildcard_types_files = [],
        generate_j2cl_build_test = None,
        generate_j2wasm_build_test = False,
        generate_j2wasm_golden_test = False):
    """Defines an integration test for jsinterop_generator.

    Args:
      name: Name of the test target.
      srcs: Closure extern files passed to `jsinterop_generator`.
      extension_type_prefix: Prefix used for generated extension types.
      global_scope_class_name: Java class name for the global scope.
      name_mapping_files: Files mapping symbol FQNs to renamed parameter names.
      deps: Dependency `jsinterop_generator` targets.
      j2cl_test_externs_list: Externs file list passed as `externs_deps` to
        `jsinterop_generator`.
      integer_entities_files: Files listing numeric entities typed as integers.
      wildcard_types_files: Files specifying wildcard bounds for type parameters.
      generate_j2cl_build_test: Whether to generate a J2CL build test.
      generate_j2wasm_build_test: Whether to generate a J2Wasm build test.
      generate_j2wasm_golden_test: Whether to generate a J2Wasm golden test.
    """
    jsinterop_generator_name = "%s__jsinterop_generator" % name
    jsinterop_generator(
        name = jsinterop_generator_name,
        srcs = srcs,
        extension_type_prefix = extension_type_prefix,
        global_scope_class_name = global_scope_class_name,
        name_mapping_files = name_mapping_files,
        deps = deps,
        externs_deps = j2cl_test_externs_list,
        integer_entities_files = integer_entities_files,
        wildcard_types_files = wildcard_types_files,
        generate_j2cl_build_test = generate_j2cl_build_test,
        generate_j2wasm_library = True,
        generate_j2wasm_build_test = generate_j2wasm_build_test,
    )

    _jsinterop_generator_golden_test(
        name = name,
        jsinterop_generator_name = jsinterop_generator_name,
        enable_j2wasm = False,
    )

    if generate_j2wasm_golden_test:
        _jsinterop_generator_golden_test(
            name = "%s-j2wasm" % name,
            jsinterop_generator_name = jsinterop_generator_name,
            enable_j2wasm = True,
        )

def _jsinterop_generator_golden_test(
        name,
        jsinterop_generator_name,
        enable_j2wasm):
    expected_output = native.glob(["*.java.txt"])
    if enable_j2wasm:
        expected_output += native.glob(["*.java.j2wasm.txt"], allow_empty = True)

    output_rule = (
        JS_INTEROP_J2WASM_RULE_NAME_PATTERN if enable_j2wasm else JS_INTEROP_RULE_NAME_PATTERN
    ) % jsinterop_generator_name
    generator_output = ":%s.srcjar" % output_rule

    zip_tool = "@bazel_tools//tools/zip:zipper"
    java_format_tool = "//third_party:google_java_format-testonly"
    sh_test(
        name = name,
        size = "small",
        srcs = [
            "//javatests/jsinterop/generator:jsinterop_generator_test.sh",
        ],
        data = [
            zip_tool,
            java_format_tool,
            generator_output,
        ] + expected_output,
        args = [
            "$(rootpath %s)" % generator_output,
            native.package_name(),
            "$(rootpath %s)" % zip_tool,
            "$(rootpath %s)" % java_format_tool,
            "true" if enable_j2wasm else "false",
        ],
    )
