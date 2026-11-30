"""jsinterop_generator_import macro.

Takes non standard input and repackages it with names that will allow the
jsinterop_generator_import() target to be directly depended upon from jsinterop_generator()
targets.
"""

load("@rules_java//java:defs.bzl", "java_library")
load("@j2cl//build_defs:rules.bzl", "j2cl_library", "j2wasm_library")
load(
    ":jsinterop_generator.bzl",
    "DEFAULT_J2CL_DEPS",
    "DEFAULT_J2WASM_DEPS",
    "DEFAULT_JAVA_DEPS",
    "JS_INTEROP_J2WASM_RULE_NAME_PATTERN",
    "JS_INTEROP_RULE_NAME_PATTERN",
    "JsInteropGeneratorInfo",
    "j2wasm_library_tags",
)

def _jsinterop_generator_import_impl(ctx):
    # expose files and properties used when the target is used as dependency
    return [
        JsInteropGeneratorInfo(
            transitive_sources = depset(ctx.files.externs_srcs),
            transitive_types_mappings = depset(ctx.files.types_mapping_files),
            transitive_names_mappings = depset(),
            gwt_module_names = [ctx.attr.gwt_module_name],
        ),
    ]

_jsinterop_generator_import = rule(
    attrs = {
        "externs_srcs": attr.label_list(allow_files = True),
        "types_mapping_files": attr.label_list(allow_files = True),
        "gwt_module_name": attr.string(),
    },
    implementation = _jsinterop_generator_import_impl,
)

def jsinterop_generator_import(
        name,
        srcs,
        j2wasm_srcs = None,
        externs_srcs = [],
        types_mapping_files = [],
        gwt_module_name = None,
        gwt_xml = None,
        enable_jspecify_support = False,
        generate_j2wasm_library = False,
        generate_j2wasm_build_test = False,
        visibility = None):
    _jsinterop_generator_import(
        name = JS_INTEROP_RULE_NAME_PATTERN % name,
        externs_srcs = externs_srcs,
        types_mapping_files = types_mapping_files,
        gwt_module_name = gwt_module_name,
    )

    if generate_j2wasm_library:
        native.alias(
            name = JS_INTEROP_J2WASM_RULE_NAME_PATTERN % name,
            actual = ":" + JS_INTEROP_RULE_NAME_PATTERN % name,
        )

    java_library(
        name = name,
        srcs = srcs,
        deps = DEFAULT_JAVA_DEPS,
        resources = [gwt_xml] if gwt_xml else [],
        visibility = visibility,
        # Keep compatibility with Java 11 for open source GWT.
        javacopts = ["-source 11 -target 11"],
    )

    if generate_j2wasm_library:
        # Declared before j2cl_library so it doesn't generate its own -j2wasm target.
        j2wasm_library(
            name = "%s-j2wasm" % name,
            srcs = j2wasm_srcs if j2wasm_srcs != None else srcs,
            generate_build_test = generate_j2wasm_build_test,
            tags = j2wasm_library_tags(generate_j2wasm_build_test),
            visibility = visibility,
            deps = DEFAULT_J2WASM_DEPS,
        )

    j2cl_library(
        name = "%s-j2cl" % name,
        srcs = srcs,
        visibility = visibility,
        deps = DEFAULT_J2CL_DEPS,
        experimental_enable_jspecify_support_do_not_enable_without_jspecify_static_checking_or_you_might_cause_an_outage = enable_jspecify_support,
    )
