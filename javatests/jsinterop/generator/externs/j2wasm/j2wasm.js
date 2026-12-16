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
 * @fileoverview Test stripping of J2Wasm-incompatible APIs.
 * @externs
 */

// Type referenced only by stripped members should still be kept.
/** @constructor */
function ReferencedOnlyByStrippedMembers() {}

// JsConstructorFn, Class overlays, and constants.

/** @constructor */
function CtorFnMembers() {}

/** @const {function(new:NativeClass)} */
CtorFnMembers.ctorConstant;

/** @const {string} */
CtorFnMembers.keptConstant;

/** @type {function(new:NativeClass)} */
CtorFnMembers.prototype.ctorField;

/** @return {function(new:NativeClass)} */
CtorFnMembers.prototype.returnCtorFn = function() {};

/**
 * @param {function(new:NativeClass)} c
 * @return {undefined}
 */
CtorFnMembers.prototype.acceptCtorFn = function(c) {};

/** @return {undefined} */
CtorFnMembers.prototype.keptMethod = function() {};

/** @record */
function DictionaryWithCtorFn() {}

/** @type {string} */
DictionaryWithCtorFn.prototype.keptProp;

/** @type {function(new:ReferencedOnlyByStrippedMembers)} */
DictionaryWithCtorFn.prototype.ctor;

// Only static constant is stripped, so no __Constants class should be emitted.
/** @constructor */
function ClassWithOnlyIncompatibleConstant() {}

/** @const {function(new:ClassWithOnlyIncompatibleConstant)} */
ClassWithOnlyIncompatibleConstant.CTOR;

// Java array overlays.

/** @constructor */
function ArrayOverlays() {}

/**
 * @param {!IArrayLike<!NativeClass>} a
 * @param {!IArrayLike<!IArrayLike<!NativeClass>>} matrix
 * @return {undefined}
 */
ArrayOverlays.prototype.nativeArray = function(a, matrix) {};

/**
 * @param {!IArrayLike<NativeEnum>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.nativeEnumArray = function(a) {};

/**
 * @param {!IArrayLike<!IObject<string, string>>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.nativePropertyMapArray = function(a) {};

/**
 * @param {!IArrayLike<bigint>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.nativeBigintArray = function(a) {};

/**
 * @param {!IArrayLike<!GenericInterface<string>>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.parametrizedNativeArray = function(a) {};

/**
 * @param {!IArrayLike<string>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.stringArray = function(a) {};

/**
 * @param {!Array<number>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.primitiveNumberArray = function(a) {};

/**
 * @param {!IArrayLike<function(string):boolean>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.jsFunctionArray = function(a) {};

/**
 * @param {!IArrayLike<!IncompatibleClass>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.removedTypeArray = function(a) {};

/**
 * @param {!IArrayLike<!GenericInterface<function(new:NativeClass)>>} a
 * @return {undefined}
 */
ArrayOverlays.prototype.parametrizedIncompatibleArray = function(a) {};

// Varargs.

/** @constructor */
function VarargsMethods() {}

/**
 * @param {...!NativeClass} a
 * @return {undefined}
 */
VarargsMethods.prototype.nativeVarargs = function(a) {};

/**
 * @param {...!IArrayLike<!NativeClass>} a
 * @return {undefined}
 */
VarargsMethods.prototype.nativeArrayVarargs = function(a) {};

/**
 * @param {...NativeEnum} a
 * @return {undefined}
 */
VarargsMethods.prototype.nativeEnumVarargs = function(a) {};

/**
 * @param {...!IObject<string, string>} a
 * @return {undefined}
 */
VarargsMethods.prototype.nativePropertyMapVarargs = function(a) {};

/**
 * @param {...bigint} a
 * @return {undefined}
 */
VarargsMethods.prototype.nativeBigintVarargs = function(a) {};

/**
 * @param {...!GenericInterface<string>} a
 * @return {undefined}
 */
VarargsMethods.prototype.parametrizedNativeVarargs = function(a) {};

/**
 * @param {...string} a
 * @return {undefined}
 */
VarargsMethods.prototype.stringVarargs = function(a) {};

/**
 * @param {...number} a
 * @return {undefined}
 */
VarargsMethods.prototype.primitiveNumberVarargs = function(a) {};

/**
 * @param {...V} a
 * @return {undefined}
 * @template V
 */
VarargsMethods.prototype.typeVariableVarargs = function(a) {};

/**
 * @param {...function(string):boolean} a
 * @return {undefined}
 */
VarargsMethods.prototype.jsFunctionVarargs = function(a) {};

/**
 * @param {...!IncompatibleClass} a
 * @return {undefined}
 */
VarargsMethods.prototype.removedTypeVarargs = function(a) {};

/**
 * @param {...!GenericInterface<function(new:NativeClass)>} a
 * @return {undefined}
 */
VarargsMethods.prototype.parametrizedIncompatibleVarargs = function(a) {};

/**
 * @param {string} s
 * @param {number=} d
 * @param {...string} a
 * @return {undefined}
 */
VarargsMethods.prototype.optionalAndStringVarargs = function(s, d, a) {};

/**
 * @param {string} s
 * @param {number=} d
 * @param {...!NativeClass} a
 * @return {undefined}
 */
VarargsMethods.prototype.optionalAndNativeVarargs = function(s, d, a) {};

// The overlays that cast a non-native varargs array to the varargs array of the
// native method are stripped.
/**
 * @param {...(string|number|!NativeClass)} a
 * @return {undefined}
 */
VarargsMethods.prototype.unionVarargs = function(a) {};

/**
 * @param {...Object} a
 * @return {undefined}
 */
VarargsMethods.prototype.objectVarargs = function(a) {};

// @JsFunction interfaces.

/** @typedef {function(...string):undefined} */
var VarargsJsFunction;

/** @typedef {function(function(new:NativeClass)):undefined} */
var IncompatibleJsFunction;

/** @constructor */
function JsFunctionMembers() {}

/** @type {VarargsJsFunction} */
JsFunctionMembers.prototype.varargsTypedefField;

/**
 * @param {VarargsJsFunction} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptVarargsTypedef = function(cb) {};

/** @type {IncompatibleJsFunction} */
JsFunctionMembers.prototype.incompatibleTypedefField;

/**
 * @param {IncompatibleJsFunction} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptIncompatibleTypedef = function(cb) {};

/**
 * @param {function(function(new:NativeClass)):undefined} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptCtorFnParamCallback = function(cb) {};

/**
 * @param {function():function(new:NativeClass)} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptCtorFnReturnCallback = function(cb) {};

/**
 * @param {function(...!NativeClass):undefined} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptNativeVarargsCallback = function(cb) {};

/**
 * @param {function(...string):undefined} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptStringVarargsCallback = function(cb) {};

/**
 * @param {function(function(...string):undefined):undefined} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptNestedVarargsCallback = function(cb) {};

/**
 * @param {function(!IArrayLike<!NativeClass>):undefined} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptNativeArrayOverlayCallback = function(cb) {};

/**
 * @param {function(!IArrayLike<string>):undefined} cb
 * @return {undefined}
 */
JsFunctionMembers.prototype.acceptStringArrayOverlayCallback = function(cb) {};

// Union types and instanceof checks.

/** @constructor */
function UnionTypes() {}

/**
 * @param {(function(function(new:NativeClass)):undefined|string)} cb
 * @return {undefined}
 */
UnionTypes.prototype.partialUnsupportedUnion = function(cb) {};

/**
 * @param {(function(function(new:NativeClass)):undefined|!IncompatibleClass)} v
 * @return {undefined}
 */
UnionTypes.prototype.allUnsupportedUnion = function(v) {};

/**
 * @param {(!NativeClass|!Array<string>|string|number|boolean|
 *     function():undefined)} v
 * @return {undefined}
 */
UnionTypes.prototype.instanceOfUnion = function(v) {};

/**
 * @interface
 * @extends {GenericInterface<function(new:NativeClass)>}
 */
function IncompatibleInterface() {}

/**
 * @constructor
 * @implements {IncompatibleInterface}
 */
function IncompatibleClass() {}

/**
 * @constructor
 * @extends {IncompatibleClass}
 */
function SubIncompatibleClass() {}

// References its own synthetic inner union type while implementing a removed
// interface; both the class and its inner union are stripped.
/**
 * @constructor
 * @extends {GenericBase<(string|number)>}
 * @implements {IncompatibleInterface}
 */
function IncompatibleWithInnerUnion() {}

// Constructors, non-public constructor synthesis, and super() resolution.

/**
 * @constructor
 * @param {function(new:NativeClass)} c
 */
function ClassWithIncompatibleCtorFnCtor(c) {}

/**
 * @constructor
 * @extends {ClassWithIncompatibleCtorFnCtor}
 */
function SubClassOfIncompatibleCtor() {}

/**
 * @constructor
 * @private
 * @param {function(new:NativeClass)} c
 */
function PrivateClassWithIncompatibleCtor(c) {}

/**
 * @constructor
 * @param {string} name
 * @param {function(new:NativeClass)=} opt_ctor
 */
function ParentWithOptionalIncompatibleCtor(name, opt_ctor) {}

/**
 * @constructor
 * @extends {ParentWithOptionalIncompatibleCtor}
 */
function ChildOfOptionalIncompatibleCtor() {}

/**
 * @constructor
 * @extends {ParentWithOptionalIncompatibleCtor}
 * @param {function(new:NativeClass)} c
 */
function ChildWithIncompatibleCtor(c) {}

/**
 * @constructor
 * @param {...Object} args
 */
function ClassWithObjectVarargsCtor(args) {}

/**
 * @constructor
 * @param {!IArrayLike<!NativeClass>} items
 * @param {!IArrayLike<string>=} names
 */
function ClassWithMixedArrayLikeCtor(items, names) {}

// FunctionalInterface annotation after method stripping.

/** @interface */
function InterfaceWithOneIncompatibleMethod() {}

/**
 * @param {!IncompatibleClass} c
 * @return {undefined}
 */
InterfaceWithOneIncompatibleMethod.prototype.foo = function(c) {};

/** @interface */
function InterfaceWithOneCompatibleAndOneIncompatibleMethod() {}

/** @return {undefined} */
InterfaceWithOneCompatibleAndOneIncompatibleMethod.prototype.foo =
    function() {};

/**
 * @param {!IncompatibleClass} c
 * @return {undefined}
 */
InterfaceWithOneCompatibleAndOneIncompatibleMethod.prototype.bar =
    function(c) {};

// Members referencing removed types, wildcard bounds (wildcardtypes.txt), and
// types stripped in an upstream library.

/** @constructor */
function TypeReferenceUsage() {}

/** @return {undefined} */
TypeReferenceUsage.prototype.keptMethod = function() {};

/**
 * @param {!IncompatibleClass} c
 * @return {undefined}
 */
TypeReferenceUsage.prototype.acceptIncompatibleClass = function(c) {};

/**
 * @param {!GenericInterface<!NativeClass>} s
 * @return {undefined}
 */
TypeReferenceUsage.prototype.methodWithExtendsNativeWildcard = function(s) {};

/**
 * @param {!GenericInterface<!NativeClass>} s
 * @param {function(new:NativeClass)} c
 * @return {undefined}
 */
TypeReferenceUsage.prototype.methodWithWildcardAndCtorFn = function(s, c) {};

/**
 * @param {!GenericInterface<function(new:NativeClass)>} s
 * @return {undefined}
 */
TypeReferenceUsage.prototype.methodWithExtendsCtorFnWildcard = function(s) {};

/**
 * @param {!GenericInterface<function(new:NativeClass)>} s
 * @return {undefined}
 */
TypeReferenceUsage.prototype.methodWithSuperCtorFnWildcard = function(s) {};

/**
 * @param {!DepKeptClass} kept
 * @return {undefined}
 */
TypeReferenceUsage.prototype.acceptDepKeptClass = function(kept) {};

/**
 * @param {DepIncompatibleCallback} callback
 * @return {undefined}
 */
TypeReferenceUsage.prototype.acceptDepIncompatibleCallback = function(
    callback) {};

// The removed constructor already accepted zero arguments, so the implicit
// public default constructor is valid and no constructor is added.
/**
 * @constructor
 * @param {...!IncompatibleClass} args
 */
function ClassWithIncompatibleVarargsCtor(args) {}

// The removed constructor required an argument, so a protected no-arg
// constructor is added.
/**
 * @constructor
 * @param {string} name
 * @param {...!IncompatibleClass} rest
 */
function ClassWithRequiredParamAndIncompatibleVarargsCtor(name, rest) {}
