# Copyright 2024 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
"""Regenerates all golden files.

Builds all extern tests, unzips the generated
corresponding files into the directories.
"""

import glob
import os
import subprocess
import sys
import zipfile

_TARGETS = "//javatests/jsinterop/generator/externs/%s:%s__jsinterop_generator__internal_src_generated.srcjar"
_J2WASM_TARGETS = "//javatests/jsinterop/generator/externs/%s:%s__jsinterop_generator__internal_j2wasm_src_generated.srcjar"
_GOLDEN_FILES_BASE_DIR = "javatests/jsinterop/generator/externs/"
_OUTPUT_BASE_PATH = "blaze-bin/javatests/jsinterop/generator/externs/%s/%s__jsinterop_generator__internal_src_generated.srcjar"
_J2WASM_GOLDEN_TEST_PATTERN = "//javatests/jsinterop/generator/externs/%s:%s-j2wasm"
_J2WASM_OUTPUT_BASE_PATH = "blaze-bin/javatests/jsinterop/generator/externs/%s/%s__jsinterop_generator__internal_j2wasm_src_generated.srcjar"
_INCOMPATIBLE_J2WASM_MARKER = "<incompatible j2wasm class>\n"


def _get_j2wasm_golden_test_targets():
  """Returns the set of targets that have j2wasm golden tests."""
  output = subprocess.check_output(
      [
          "blaze",
          "--blazerc=/dev/null",
          "query",
          (
              'filter("-j2wasm$",'
              ' kind("sh_test",'
              " //javatests/jsinterop/generator/externs/...))"
          ),
      ],
      text=True,
  )
  return set(output.splitlines())


def _build_extern_test(test_name, include_j2wasm):
  targets = [_TARGETS % (test_name, test_name)]
  if include_j2wasm:
    targets.append(_J2WASM_TARGETS % (test_name, test_name))
  code = subprocess.call(["blaze", "--blazerc=/dev/null", "build"] + targets)
  if code != 0:
    print("Blaze build of extern test failed")
    sys.exit(-1)


def _read_jar_java_files(jar_path):
  java_files = {}
  with zipfile.ZipFile(jar_path) as jar_file:
    for entry in jar_file.namelist():
      if entry.endswith(".java"):
        java_files[os.path.basename(entry)] = jar_file.read(entry).decode(
            "utf-8"
        )
  return java_files


def _delete_files(directory):
  for pattern in ("*.java.txt", "*.java.j2wasm.txt"):
    for path in glob.glob(os.path.join(directory, pattern)):
      os.remove(path)


def _g4(op, files):
  if os.path.exists("../.hg") or os.path.exists("../.jj"):
    # Don't attempt g4 operations in fig or jj clients
    return
  code = subprocess.call(["g4", op] + files)
  if code != 0:
    print("Cannot g4 %s" % op)
    sys.exit(-1)


def _update_golden(test_name, include_j2wasm):
  """Regenerates all golden files of the given test name."""
  _build_extern_test(test_name, include_j2wasm)
  golden_base = _GOLDEN_FILES_BASE_DIR + test_name

  default_files = _read_jar_java_files(
      _OUTPUT_BASE_PATH % (test_name, test_name)
  )
  j2wasm_files = (
      _read_jar_java_files(_J2WASM_OUTPUT_BASE_PATH % (test_name, test_name))
      if include_j2wasm
      else None
  )

  _delete_files(golden_base)

  for name, content in default_files.items():
    with open(
        os.path.join(golden_base, name + ".txt"), "w", encoding="utf-8"
    ) as f:
      f.write(content)

  if j2wasm_files is not None:
    for name in sorted(set(default_files) | set(j2wasm_files)):
      j2wasm_path = os.path.join(golden_base, name + ".j2wasm.txt")
      if name not in j2wasm_files:
        with open(j2wasm_path, "w", encoding="utf-8") as f:
          f.write(_INCOMPATIBLE_J2WASM_MARKER)
      elif (
          name not in default_files or default_files[name] != j2wasm_files[name]
      ):
        with open(j2wasm_path, "w", encoding="utf-8") as f:
          f.write(j2wasm_files[name])

  _g4("revert", ["-a"])


def main():
  test_name = sys.argv[1]
  # `natives` directory does not contain test but a shared library used
  # by all tests.
  all_tests = sorted(
      [test for test in os.listdir(_GOLDEN_FILES_BASE_DIR) if test != "natives"]
  )

  if test_name == "all":
    tests = all_tests
  else:
    if test_name not in all_tests:
      print("invalid test name %s" % test_name)
      sys.exit(-1)
    tests = [test_name]

  j2wasm_golden_targets = _get_j2wasm_golden_test_targets()
  for test in tests:
    print("Updating golden for %s" % test)
    include_j2wasm = (
        _J2WASM_GOLDEN_TEST_PATTERN % (test, test) in j2wasm_golden_targets
    )
    _update_golden(test, include_j2wasm)


if __name__ == "__main__":
  main()
