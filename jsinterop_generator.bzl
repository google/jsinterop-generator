"""jsinterop_generator build rule.

Takes closure extern files and generates java files annotated with JsInterop annotations for the types
defined in the extern files.

By default, this rule produces a java_library with the same name usable with gwt.

By default, this rule produces a j2cl_library with the same name suffixed by '-j2cl'. This
behavior can be disabled by setting the parameter generate_j2cl_library to False.

If generate_j2wasm_library is set to True, this rule produces a j2wasm_library with the same name
suffixed by '-j2wasm'.

Examples:

    jsinterop_generator(
      name = "foo",
      srcs = ["foo_extern.js"],
    )

    Generates:
    java_library(
       name = "foo"
       # contains generated sources and related gwt module
    }

    j2cl_library(
       name = "foo-j2cl",
       # contains generated sources
    )
"""

load("@google_bazel_common//tools/javadoc:javadoc.bzl", "javadoc_library")
load("@rules_java//java:defs.bzl", "java_library")
load("@j2cl//build_defs:rules.bzl", "j2cl_library", "j2wasm_library")
load("@rules_closure//closure:defs.bzl", "closure_js_library")

DEFAULT_JAVA_DEPS = [
    Label("@j2cl//:jsinterop-annotations"),
    Label("@jsinterop_base//:jsinterop-base"),
    Label("//third_party:jspecify_annotations"),
]
DEFAULT_J2CL_DEPS = [d.same_package_label("%s-j2cl" % d.name) for d in DEFAULT_JAVA_DEPS]
DEFAULT_J2WASM_DEPS = [d.same_package_label("%s-j2wasm" % d.name) for d in DEFAULT_JAVA_DEPS]

JS_INTEROP_RULE_NAME_PATTERN = "%s__internal_src_generated"
JS_INTEROP_J2WASM_RULE_NAME_PATTERN = "%s__internal_j2wasm_src_generated"

JsInteropGeneratorInfo = provider()

def j2wasm_library_tags(generate_build_test):
    """Returns the tags of a generated -j2wasm library."""
    return ["j2wasm"] if generate_build_test else ["manual", "notap", "no-ide", "j2wasm"]

def _get_generator_files(deps):
    transitive_srcs = [dep[JsInteropGeneratorInfo].transitive_sources for dep in deps]
    transitive_types_mappings = [dep[JsInteropGeneratorInfo].transitive_types_mappings for dep in deps]
    gwt_module_names = [name for dep in deps for name in dep[JsInteropGeneratorInfo].gwt_module_names]

    return struct(
        sources = depset(transitive = transitive_srcs),
        types_mappings = depset(transitive = transitive_types_mappings),
        gwt_module_names = gwt_module_names,
    )

def _jsinterop_generator_export_impl(ctx):
    """ Implementation of the _jsinterop_generator_export skylark rule.

    This rule is used to export existing jsinterop_generator targets.
    It collects the infos of the JsInteropGeneratorInfo provider of each target
    of the exports attribute and reexpose everything in one provider.
    """
    jsinterop_files = _get_generator_files(ctx.attr.exports)

    # reexpose files and properties collected from all exported targets.
    return [
        JsInteropGeneratorInfo(
            transitive_sources = jsinterop_files.sources,
            transitive_types_mappings = jsinterop_files.types_mappings,
            gwt_module_names = jsinterop_files.gwt_module_names,
        ),
    ]

_jsinterop_generator_export = rule(
    attrs = {
        "exports": attr.label_list(allow_files = True),
    },
    implementation = _jsinterop_generator_export_impl,
)

def _closure_impl(srcs, deps_files, types_mapping_file, ctx):
    deps_srcs = deps_files.sources.to_list()
    dep_types_mapping_files = deps_files.types_mappings.to_list()
    names_mapping_files = ctx.files.name_mapping_files

    arguments = [
        "--output=%s" % ctx.outputs._generated_jar.path,
        "--output_dependency_file=%s" % types_mapping_file.path,
        "--package_prefix=%s" % ctx.attr.package_prefix,
        "--extension_type_prefix=%s" % ctx.attr.extension_type_prefix,
        "--global_scope_class_name=%s" % ctx.attr.global_scope_class_name,
    ]
    arguments += ["--dependency=%s" % f.path for f in deps_srcs]
    arguments += ["--dependency_mapping_file=%s" % f.path for f in dep_types_mapping_files]
    arguments += ["--name_mapping_file=%s" % f.path for f in names_mapping_files]
    arguments += ["--integer_entities_file=%s" % f.path for f in ctx.files.integer_entities_files]
    arguments += ["--wildcard_types_file=%s" % f.path for f in ctx.files.wildcard_types_files]

    if ctx.attr.debug:
        arguments += ["--debug_mode"]

    if ctx.attr.enable_j2wasm:
        arguments += ["--enable_j2wasm"]

    if ctx.attr.runtime_deps:
        runtime_deps_expanded = [f.path for d in ctx.attr.runtime_deps for f in d.files.to_list()]
        main_advice_classpath = "--main_advice_classpath=%s" % ":".join(runtime_deps_expanded)

        # main_advice_classpath is a flag for the java launcher shell script used for prepending
        # additional class path entries. If it isn't the first flag presented to the script, it
        # won't be recognized unless it's wrapped like so:
        # --wrapper_script_flag=--main_advice_classpath=...
        arguments += ["--wrapper_script_flag=%s" % main_advice_classpath]

    if ctx.attr.custom_preprocessing_pass:
        arguments += [
            "--custom_preprocessing_pass=%s" % v
            for v in ctx.attr.custom_preprocessing_pass
        ]

    arguments += ["%s" % f.path for f in srcs]

    inputs = srcs + deps_srcs + dep_types_mapping_files + names_mapping_files
    inputs += ctx.files.integer_entities_files + ctx.files.wildcard_types_files
    inputs += [f for d in ctx.attr.runtime_deps for f in d.files.to_list()]

    ctx.actions.run(
        inputs = inputs,
        outputs = [ctx.outputs._generated_jar, types_mapping_file],
        executable = ctx.executable._closure_generator,
        progress_message = "Generating JsInterop classes from externs",
        arguments = arguments,
        mnemonic = "JsInteropClassesGen",
    )

def _jsinterop_generator_impl(ctx):
    srcs = ctx.files.srcs
    deps_files = _get_generator_files(ctx.attr.deps)
    types_mapping_file = ctx.actions.declare_file("%s_types" % ctx.attr.name)

    _closure_impl(srcs, deps_files, types_mapping_file, ctx)

    if bool(ctx.attr.gwt_module_name) != bool(ctx.outputs.gwt_xml_file):
        fail("gwt_module_name and gwt_xml_file must be set together.")

    gwt_module_names = []
    if ctx.attr.gwt_module_name:
        # generate the gwt.xml file by concatenating dependencies gwt inherits files
        gwt_xml_content = [
            "<module>",
            "<source path=\"\"/>",
            "<inherits name=\"jsinterop.base.Base\" />",
        ]
        gwt_xml_content += ["<inherits name=\"%s\" />" % dep_module for dep_module in deps_files.gwt_module_names]
        gwt_xml_content.append("</module>")

        ctx.actions.write(
            output = ctx.outputs.gwt_xml_file,
            content = "\n".join(gwt_xml_content),
        )

        # generate the gwt module name for dependency purpose
        if not ctx.attr.package_prefix:
            gwt_module_names = [ctx.attr.gwt_module_name]
        else:
            gwt_module_names = ["%s.%s" % (ctx.attr.package_prefix, ctx.attr.gwt_module_name)]

    # format output
    arguments = [
        ctx.outputs._generated_jar.path,
        ctx.outputs._formatted_jar.path,
        ctx.executable._google_java_formatter.path,
        ctx.executable._zip.path,
    ]

    tools = [
        ctx.executable._google_java_formatter,
        ctx.executable._zip,
    ]

    ctx.actions.run(
        inputs = [ctx.outputs._generated_jar],
        tools = tools,
        outputs = [ctx.outputs._formatted_jar],
        executable = ctx.executable._format_jar_script,
        progress_message = "Formatting java classes",
        arguments = arguments,
        mnemonic = "JsInteropClassesFormat",
    )

    return [
        JsInteropGeneratorInfo(
            transitive_sources = depset(srcs, transitive = [deps_files.sources]),
            transitive_types_mappings = depset([types_mapping_file], transitive = [deps_files.types_mappings]),
            gwt_module_names = gwt_module_names,
        ),
    ]

_jsinterop_generator = rule(
    attrs = {
        "srcs": attr.label_list(
            mandatory = True,
            allow_files = [
                ".d.ts",
                ".js",
            ],
        ),
        "deps": attr.label_list(allow_files = True),
        "package_prefix": attr.string(),
        "extension_type_prefix": attr.string(),
        "global_scope_class_name": attr.string(),
        "name_mapping_files": attr.label_list(allow_files = True),
        "integer_entities_files": attr.label_list(allow_files = True),
        "wildcard_types_files": attr.label_list(allow_files = True),
        "debug": attr.bool(),
        "enable_j2wasm": attr.bool(),
        "gwt_module_name": attr.string(),
        "gwt_xml_file": attr.output(),
        "runtime_deps": attr.label_list(),
        "custom_preprocessing_pass": attr.string_list(),
        "_zip": attr.label(
            cfg = "exec",
            executable = True,
            default = Label("@bazel_tools//tools/zip:zipper"),
        ),
        "_google_java_formatter": attr.label(
            cfg = "exec",
            executable = True,
            allow_files = True,
            default = Label("//third_party:google_java_format"),
        ),
        "_closure_generator": attr.label(
            cfg = "exec",
            executable = True,
            default = Label("//java/jsinterop/generator/closure:ClosureJsinteropGenerator"),
        ),
        "_format_jar_script": attr.label(
            cfg = "exec",
            executable = True,
            allow_files = True,
            default = Label(
                "//internal_do_not_use:format_srcjar",
            ),
        ),
    },
    outputs = {
        "_formatted_jar": "%{name}.srcjar",
        "_generated_jar": "%{name}_non_formatted.jar",
    },
    implementation = _jsinterop_generator_impl,
)

# Macro invoking the skylark rule
def jsinterop_generator(
        name,
        srcs = [],
        exports = [],
        deps = [],
        gwt_java_deps = [],
        extension_type_prefix = None,
        global_scope_class_name = None,
        name_mapping_files = [],
        integer_entities_files = [],
        wildcard_types_files = [],
        package_prefix = None,
        generate_j2cl_library = True,
        generate_j2cl_build_test = None,
        generate_j2wasm_library = False,
        generate_j2wasm_build_test = False,
        externs_deps = None,  # Auto-populated from srcs by default.
        runtime_deps = [],
        custom_preprocessing_pass = [],
        visibility = None,
        testonly = None):
    if not srcs and not exports:
        fail("Empty rule. Nothing to generate or import.")

    if not srcs and deps:
        fail("deps cannot be used without srcs.")

    exports_java = [_absolute_label(export) for export in exports]
    exports_j2cl = ["%s-j2cl" % export for export in exports_java]
    exports_j2wasm = ["%s-j2wasm" % export for export in exports_java]
    exports_js_interop_generator = [JS_INTEROP_RULE_NAME_PATTERN % export for export in exports_java]
    exports_js_interop_generator_j2wasm = [
        JS_INTEROP_J2WASM_RULE_NAME_PATTERN % export
        for export in exports_java
    ]

    deps_java = [_absolute_label(dep) for dep in deps]
    deps_j2cl = ["%s-j2cl" % dep for dep in deps_java]
    deps_j2wasm = ["%s-j2wasm" % dep for dep in deps_java]
    deps_js_interop_generator = [JS_INTEROP_RULE_NAME_PATTERN % dep for dep in deps_java]
    deps_js_interop_generator_j2wasm = [
        JS_INTEROP_J2WASM_RULE_NAME_PATTERN % dep
        for dep in deps_java
    ]

    deps_java += [_absolute_label(gwt_java_dep) for gwt_java_dep in gwt_java_deps]

    jsinterop_generator_rule_name = JS_INTEROP_RULE_NAME_PATTERN % name
    j2wasm_generator_rule_name = JS_INTEROP_J2WASM_RULE_NAME_PATTERN % name

    if srcs:
        generator_srcs = srcs[:]

        if not package_prefix:
            package_prefix = _get_java_package(native.package_name())

        if externs_deps == None:
            # Pass the extern files present in the srcs to j2cl_library / j2wasm_library
            externs_deps = srcs

        if externs_deps:
            externs_lib_name = "%s-externs" % name
            closure_js_library(
                name = externs_lib_name,
                srcs = externs_deps,
                deps = deps_j2cl,
                testonly = testonly,
            )
            deps_j2cl.append(":%s" % externs_lib_name)

        if not extension_type_prefix:
            extension_type_prefix = name[0].upper() + name[1:]

        if not global_scope_class_name:
            global_scope_class_name = "%sGlobal" % extension_type_prefix

        gwt_module_name = extension_type_prefix
        gwt_xml_file = "%s.gwt.xml" % gwt_module_name

        generated_jars = [":%s" % jsinterop_generator_rule_name]

        common_generator_args = dict(
            srcs = generator_srcs,
            package_prefix = package_prefix,
            extension_type_prefix = extension_type_prefix,
            global_scope_class_name = global_scope_class_name,
            name_mapping_files = name_mapping_files,
            integer_entities_files = integer_entities_files,
            wildcard_types_files = wildcard_types_files,
            # TODO(dramaix): replace it by a blaze flag
            debug = False,
            runtime_deps = runtime_deps,
            custom_preprocessing_pass = custom_preprocessing_pass,
            testonly = testonly,
            visibility = ["//visibility:public"],
        )

        _jsinterop_generator(
            name = jsinterop_generator_rule_name,
            deps = deps_js_interop_generator,
            gwt_module_name = gwt_module_name,
            gwt_xml_file = gwt_xml_file,
            **common_generator_args
        )

        if generate_j2wasm_library:
            _jsinterop_generator(
                name = j2wasm_generator_rule_name,
                deps = deps_js_interop_generator_j2wasm,
                enable_j2wasm = True,
                **common_generator_args
            )

            # Pass externs_deps directly in srcs rather than via :%s-externs, since
            # :%s-externs depends on deps_j2cl.
            j2wasm_srcs = [":%s.srcjar" % j2wasm_generator_rule_name] + externs_deps
        else:
            j2wasm_srcs = None

        deps_java += DEFAULT_JAVA_DEPS
        deps_j2cl += DEFAULT_J2CL_DEPS
        deps_j2wasm += DEFAULT_J2WASM_DEPS

        native.filegroup(
            name = name + "_srcjar",
            srcs = [":%s.srcjar" % jsinterop_generator_rule_name],
            visibility = visibility,
            testonly = testonly,
        )

    else:
        # exporting existing generated libraries.
        _jsinterop_generator_export(
            name = jsinterop_generator_rule_name,
            exports = exports_js_interop_generator,
        )

        if generate_j2wasm_library:
            _jsinterop_generator_export(
                name = j2wasm_generator_rule_name,
                exports = exports_js_interop_generator_j2wasm,
            )

        generated_jars = None
        j2wasm_srcs = None
        gwt_xml_file = None

    if not deps_java:
        # Passing an empty array to java_library fails when we define an exports attribute
        deps_java = None
        deps_j2cl = None
        deps_j2wasm = None

    if generate_j2wasm_library:
        # Declared before j2cl_library so it doesn't generate its own -j2wasm target.
        j2wasm_library(
            name = "%s-j2wasm" % name,
            srcs = j2wasm_srcs,
            generate_build_test = generate_j2wasm_build_test,
            deps = deps_j2wasm,
            exports = exports_j2wasm,
            tags = j2wasm_library_tags(generate_j2wasm_build_test),
            testonly = testonly,
            visibility = visibility,
        )

    if generate_j2cl_library:
        j2cl_library(
            name = "%s-j2cl" % name,
            srcs = generated_jars,
            generate_build_test = generate_j2cl_build_test,
            deps = deps_j2cl,
            exports = exports_j2cl,
            testonly = testonly,
            visibility = visibility,
        )

    # This target is required by the Elemental2 open-source release script to build Maven artifacts.
    # Do not remove it.
    java_library(
        name = name,
        srcs = generated_jars,
        deps = deps_java,
        exports = exports_java,
        resources = [":" + gwt_xml_file] if gwt_xml_file else [],
        visibility = visibility,
        testonly = testonly,
        # Keep compatibility with Java 11 for open source GWT.
        javacopts = ["-source 11 -target 11"],
    )

    _extract_srcjar(
        name = name + "_generated_files",
        srcjar = ":%s.srcjar" % jsinterop_generator_rule_name,
        tags = ["manual", "notap"],
        visibility = ["//visibility:private"],
    )

    javadoc_library(
        name = name + "-javadoc",
        srcs = [":" + name + "_generated_files"],
        tags = ["manual", "notap"],
        visibility = ["//visibility:private"],
        deps = deps_java,
    )

def _extract_srcjar_impl(ctx):
    """Extracts the generated java files from transpiled source jar.

    Returns tree artifact outputs of the extracted java sources.
    """

    output_dir = ctx.actions.declare_directory(ctx.label.name)

    ctx.actions.run_shell(
        command = "unzip -q %s *.java -d %s" % (ctx.file.srcjar.path, output_dir.path),
        inputs = [ctx.file.srcjar],
        outputs = [output_dir],
        mnemonic = "JsInteropExtractSrcjar",
    )

    return [DefaultInfo(files = depset([output_dir]))]

# TODO(b/266158209): Change the jsinterop_generator rule to directly output the tree artifact
_extract_srcjar = rule(
    attrs = {
        "srcjar": attr.label(
            allow_single_file = [".srcjar"],
            mandatory = True,
        ),
    },
    implementation = _extract_srcjar_impl,
)

def _absolute_label(label):
    """Expand a label to be of the full form //package:foo.

    Args:
      label: string in relative or absolute form.

    Returns:
      Absolute form of the label as a string.
    """
    if label.startswith("//"):
        label = label[2:]  # drop the leading //
        colon_split = label.split(":")
        if len(colon_split) == 1:  # no ":" in label
            pkg = label
            _, _, target = label.rpartition("/")
        else:
            pkg, target = colon_split  # fails if len(colon_split) != 2
    else:
        colon_split = label.split(":")
        if len(colon_split) == 1:  # no ":" in label
            pkg, target = native.package_name(), label
        else:
            pkg2, target = colon_split  # fails if len(colon_split) != 2
            pkg = native.package_name() + ("/" + pkg2 if pkg2 else "")

    return "//%s:%s" % (pkg, target)

def _get_java_package(path):
    """Extract the java package from path"""

    segments = path.split("/")

    # Find different root start indecies based on potential java roots
    java_root_start_indecies = [_find(segments, root) for root in ["java", "javatests"]]

    # Choose the root that starts earliest
    start_index = min(java_root_start_indecies)

    if start_index == len(segments):
        fail("Cannot find java root: " + path)

    return ".".join(segments[start_index + 1:])

def _find(segments, s):
    return segments.index(s) if s in segments else len(segments)
