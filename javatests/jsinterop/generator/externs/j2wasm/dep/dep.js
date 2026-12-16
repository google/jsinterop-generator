// Copyright 2026 Google Inc.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

/**
 * @fileoverview Upstream dependency externs for J2Wasm cleaner tests.
 * @externs
 */

// Shared helper types.

/** @constructor */
function NativeClass() {}

/** @enum {string} */
var NativeEnum = {A: 'a', B: 'b'};

/**
 * @constructor
 * @template T
 */
function GenericBase() {}

/**
 * @interface
 * @template T
 */
function GenericInterface() {}

/** @constructor */
function DepKeptClass() {}

/** @typedef {function(function(new:NativeClass)):undefined} */
var DepIncompatibleCallback;

