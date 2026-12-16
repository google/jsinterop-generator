/*
 * Copyright 2026 Google Inc.
 *
 * Licensed under the Apache License, Version 2.0 (the "License"); you may not
 * use this file except in compliance with the License. You may obtain a copy of
 * the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
 * WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
 * License for the specific language governing permissions and limitations under
 * the License.
 */
package jsinterop.generator.visitor;

import static com.google.common.base.Preconditions.checkState;
import static jsinterop.generator.model.AnnotationType.FUNCTIONAL_INTERFACE;
import static jsinterop.generator.model.AnnotationType.JS_FUNCTION;
import static jsinterop.generator.model.AnnotationType.JS_OVERLAY;
import static jsinterop.generator.model.PredefinedTypes.ARRAY_STAMPER;
import static jsinterop.generator.model.PredefinedTypes.CLASS;
import static jsinterop.generator.model.PredefinedTypes.JS;
import static jsinterop.generator.model.PredefinedTypes.JS_CONSTRUCTOR_FN;

import com.google.common.collect.Iterables;
import com.google.common.collect.Sets;
import java.util.List;
import java.util.Set;
import java.util.function.Predicate;
import jsinterop.generator.model.AbstractRewriter;
import jsinterop.generator.model.AbstractVisitor;
import jsinterop.generator.model.AccessModifier;
import jsinterop.generator.model.ArrayTypeReference;
import jsinterop.generator.model.Entity;
import jsinterop.generator.model.Field;
import jsinterop.generator.model.InstanceOfExpression;
import jsinterop.generator.model.LiteralExpression;
import jsinterop.generator.model.Method;
import jsinterop.generator.model.MethodInvocation;
import jsinterop.generator.model.ModelVisitor;
import jsinterop.generator.model.Parameter;
import jsinterop.generator.model.Program;
import jsinterop.generator.model.Type;
import jsinterop.generator.model.TypeQualifier;
import jsinterop.generator.model.TypeReference;
import jsinterop.generator.model.WildcardTypeReference;

/**
 * Removes the declarations that J2Wasm does not support:
 *
 * <ul>
 *   <li>Declarations that refer to {@code JsConstructorFn} or {@code Class} overlays delegating to
 *       {@code Js.asConstructorFn}. A Java class is not backed by a JavaScript constructor in
 *       J2Wasm and {@code JsConstructorFn} does not exist there.
 *   <li>Declarations that refer to {@code ArrayStamper} or plain (non-native) Java arrays. Only
 *       arrays of native JsTypes are JavaScript arrays in J2Wasm.
 *   <li>Methods that perform {@code instanceof} checks against a native JsType. Native JS values
 *       erase to {@code externref} in Wasm and cannot be checked with {@code instanceof}.
 *   <li>JsOverlay methods that cast a non-native varargs parameter to a native JsType varargs (e.g.
 *       {@code String...} to {@code StringOrDoubleUnionType...}).
 *   <li>Declarations that refer to a removed type.
 * </ul>
 *
 * <p>Types that are only referenced by removed declarations are kept.
 *
 * <p>When all constructors of a class are removed, a non-public no-arg constructor is added ({@code
 * protected}, or {@code private} if all removed constructors were {@code private}) so as to prevent
 * instantiation via an implicit default constructor. However, if there was a public varargs
 * constructor, the implicit default constructor is valid, and no new constructor is added.
 *
 * <p>When the only abstract method of a functional interface is removed, its {@code
 * FunctionalInterface} annotation is removed too. This pass must run after {@link
 * FunctionalInterfaceAnnotator} so that an interface does not become a functional interface in
 * J2Wasm only.
 */
public class J2wasmIncompatibleCleaner implements ModelVisitor {

  @Override
  public void applyTo(Program program) {
    Set<Type> incompatibleTypes = IncompatibleTypesCollector.collect(program);
    Set<Entity> incompatibleMembers =
        IncompatibleMembersCollector.collect(program, incompatibleTypes);
    IncompatibleEntitiesRemover.apply(program, incompatibleTypes, incompatibleMembers);
  }

  /**
   * Collects all J2Wasm-incompatible types (including inner types of incompatible types) in a
   * single memoized pass, assuming no dependency cycles between distinct types.
   */
  private static final class IncompatibleTypesCollector extends AbstractVisitor {
    private final Set<Type> visitedTypes = Sets.newIdentityHashSet();
    private final Set<Type> incompatibleTypes = Sets.newIdentityHashSet();

    static Set<Type> collect(Program program) {
      IncompatibleTypesCollector collector = new IncompatibleTypesCollector();
      program.accept(collector);
      return collector.incompatibleTypes;
    }

    private IncompatibleTypesCollector() {}

    @Override
    public boolean enterType(Type type) {
      // Nothing left to visit inside an incompatible type; its inner types are already marked.
      return !checkTypeIncompatibility(type);
    }

    /**
     * Checks and memoizes whether {@code type} is incompatible, marking its inner types as well.
     */
    private boolean checkTypeIncompatibility(Type type) {
      Type enclosingType = type.getEnclosingType();
      // A type must be checked after its enclosing type. This holds for both ways a type is
      // reached:
      // - The traversal always visits an enclosing type before its inner types,
      // - through a reference: we assume inner types are not referenced outside their enclosing
      // type
      //   in supertypes, type parameter bounds, or @JsFunction methods (the only references
      //   traversed in this phase).
      checkState(
          enclosingType == null || visitedTypes.contains(enclosingType),
          "Enclosing type of %s must be visited first.",
          type.getName());

      if (visitedTypes.add(type) && hasIncompatibleDeclaration(type)) {
        markIncompatible(type);
      }
      return incompatibleTypes.contains(type);
    }

    private void markIncompatible(Type type) {
      incompatibleTypes.add(type);
      type.getInnerTypes().forEach(this::markIncompatible);
    }

    /**
     * Returns true if a supertype or a type parameter of {@code type} contains an incompatible
     * node, or if {@code type} is a {@code @JsFunction} whose function contains an incompatible
     * node.
     */
    private boolean hasIncompatibleDeclaration(Type type) {
      for (TypeReference typeReference :
          Iterables.concat(
              type.getExtendedTypes(), type.getImplementedTypes(), type.getTypeParameters())) {
        if (IncompatibleNodeFinder.hasIncompatibleNode(
            typeReference, this::checkTypeIncompatibility)) {
          return true;
        }
      }

      if (type.hasAnnotation(JS_FUNCTION)) {
        for (Method method : type.getMethods()) {
          if (!method.hasAnnotation(JS_OVERLAY)
              && IncompatibleNodeFinder.hasIncompatibleNode(
                  method, this::checkTypeIncompatibility)) {
            return true;
          }
        }
      }

      return false;
    }
  }

  /** Collects incompatible fields, methods, and constructors of compatible types. */
  private static final class IncompatibleMembersCollector extends AbstractVisitor {
    private final Set<Type> incompatibleTypes;
    private final Set<Entity> incompatibleMembers = Sets.newIdentityHashSet();

    static Set<Entity> collect(Program program, Set<Type> incompatibleTypes) {
      IncompatibleMembersCollector collector = new IncompatibleMembersCollector(incompatibleTypes);
      program.accept(collector);
      return collector.incompatibleMembers;
    }

    private IncompatibleMembersCollector(Set<Type> incompatibleTypes) {
      this.incompatibleTypes = incompatibleTypes;
    }

    @Override
    public boolean enterType(Type type) {
      // Do not visit incompatible types, they will be removed in full.
      return !incompatibleTypes.contains(type);
    }

    @Override
    public boolean enterField(Field field) {
      if (IncompatibleNodeFinder.hasIncompatibleNode(field, incompatibleTypes::contains)) {
        incompatibleMembers.add(field);
      }
      return false;
    }

    @Override
    public boolean enterMethod(Method method) {
      if (IncompatibleNodeFinder.hasIncompatibleNode(method, incompatibleTypes::contains)) {
        incompatibleMembers.add(method);
      }
      return false;
    }
  }

  /**
   * Removes incompatible types and members, and adds a non-public no-arg constructor to any
   * surviving class whose constructors were all removed.
   */
  private static final class IncompatibleEntitiesRemover extends AbstractRewriter {
    private final Set<Type> incompatibleTypes;
    private final Set<Entity> incompatibleMembers;

    static void apply(
        Program program, Set<Type> incompatibleTypes, Set<Entity> incompatibleMembers) {
      program.accept(new IncompatibleEntitiesRemover(incompatibleTypes, incompatibleMembers));
    }

    private IncompatibleEntitiesRemover(
        Set<Type> incompatibleTypes, Set<Entity> incompatibleMembers) {
      this.incompatibleTypes = incompatibleTypes;
      this.incompatibleMembers = incompatibleMembers;
    }

    @Override
    public boolean shouldProcessType(Type type) {
      // A removed type takes its inner types and its members with it.
      return !incompatibleTypes.contains(type);
    }

    @Override
    public Type rewriteType(Type type) {
      if (incompatibleTypes.contains(type)) {
        return null;
      }

      for (Field field : type.getFields()) {
        if (incompatibleMembers.contains(field)) {
          type.removeField(field);
        }
      }

      List<Method> originalConstructors = type.getConstructors();
      for (Method method : Iterables.concat(type.getMethods(), originalConstructors)) {
        if (incompatibleMembers.contains(method)) {
          type.removeMethod(method);
        }
      }

      maybeAddNonPublicConstructor(type, originalConstructors);
      maybeRemoveFunctionalInterfaceAnnotation(type);

      return type;
    }

    private static void maybeRemoveFunctionalInterfaceAnnotation(Type type) {
      // If an interface marked as a functional interface no longer has a single abstract method
      // after the removal of incompatible members, its functional interface annotation is removed.
      if (type.hasAnnotation(FUNCTIONAL_INTERFACE)
          && !FunctionalInterfaceAnnotator.hasSingleAbstractMethod(type)) {
        type.removeAnnotation(FUNCTIONAL_INTERFACE);
      }
    }

    private static void maybeAddNonPublicConstructor(Type type, List<Method> originalConstructors) {
      // If all constructors were removed, add a non-public no-arg constructor so the class does not
      // become implicitly instantiable via a public default constructor.
      if (type.isClass() && !originalConstructors.isEmpty() && type.getConstructors().isEmpty()) {
        // If there was a public varargs constructor, the implicit default constructor is valid,
        // and no new constructor needs to be added.
        boolean hadPublicVarargsCtor =
            originalConstructors.stream()
                .anyMatch(c ->
                    c.getParameters().size() == 1
                        && c.hasVarargsParameter()
                        && c.getAccessModifier() == AccessModifier.PUBLIC);
        if (hadPublicVarargsCtor) {
          return;
        }

        // If all original constructors were private, the new constructor should also be private.
        // Otherwise, it can be protected.
        boolean allPrivate =
            originalConstructors.stream()
                .allMatch(c -> c.getAccessModifier() == AccessModifier.PRIVATE);
        Method constructor = Method.newConstructor();
        constructor.setAccessModifier(
            allPrivate ? AccessModifier.PRIVATE : AccessModifier.PROTECTED);
        type.addConstructor(constructor);
      }
    }
  }

  /**
   * Returns true if {@code typeReference} is a native JsType or an array whose leaf type is a
   * native JsType (matching J2Wasm's native JS array boundary check).
   */
  private static boolean isNativeJsTypeOrArray(TypeReference typeReference) {
    return typeReference instanceof ArrayTypeReference arrayType
        ? arrayType.getLeafType().isNativeJsType()
        : typeReference.isNativeJsType();
  }

  /**
   * Looks for references to J2Wasm-incompatible types ({@code JsConstructorFn}, {@code Class},
   * {@code ArrayStamper}, non-native Java arrays, or removed types), {@code instanceof} checks
   * against native JsTypes, or unchecked casts of an array to a non-native varargs parameter.
   *
   * <p>The {@code isIncompatibleType} predicate is evaluated on referenced type declarations:
   * during type collection it triggers recursive incompatibility checks, and during member
   * collection it performs a read-only lookup in the collected set.
   *
   * <p>Once it has found an incompatible node, it does not inspect any other node.
   */
  private static final class IncompatibleNodeFinder extends AbstractVisitor {
    private final Predicate<Type> isIncompatibleType;
    // The name of the varargs parameter of the visited method, if it is a non-native varargs.
    private String nonNativeVarargsName;
    private boolean hasIncompatibleNode;

    static boolean hasIncompatibleNode(Field field, Predicate<Type> isIncompatibleType) {
      IncompatibleNodeFinder finder = new IncompatibleNodeFinder(isIncompatibleType);
      field.accept(finder);
      return finder.hasIncompatibleNode;
    }

    static boolean hasIncompatibleNode(Method method, Predicate<Type> isIncompatibleType) {
      IncompatibleNodeFinder finder = new IncompatibleNodeFinder(isIncompatibleType);
      method.accept(finder);
      return finder.hasIncompatibleNode;
    }

    static boolean hasIncompatibleNode(
        TypeReference typeReference, Predicate<Type> isIncompatibleType) {
      IncompatibleNodeFinder finder = new IncompatibleNodeFinder(isIncompatibleType);
      typeReference.accept(finder);
      return finder.hasIncompatibleNode;
    }

    private IncompatibleNodeFinder(Predicate<Type> isIncompatibleType) {
      this.isIncompatibleType = isIncompatibleType;
    }

    @Override
    public boolean enterTypeReference(TypeReference typeReference) {
      hasIncompatibleNode = hasIncompatibleNode || isIncompatible(typeReference);
      return !hasIncompatibleNode;
    }

    @Override
    public boolean enterWildcardTypeReference(WildcardTypeReference wildcard) {
      // upperBound and lowerBound are not @Visitable on WildcardTypeReference.
      if (!hasIncompatibleNode && wildcard.getUpperBound() != null) {
        wildcard.getUpperBound().accept(this);
      }
      if (!hasIncompatibleNode && wildcard.getLowerBound() != null) {
        wildcard.getLowerBound().accept(this);
      }
      return false;
    }

    @Override
    public boolean enterInstanceOfExpression(InstanceOfExpression expression) {
      hasIncompatibleNode =
          hasIncompatibleNode || isNativeJsTypeOrArray(expression.getRightOperand());
      // Continue into rightOperand so references to removed non-native types (e.g. @JsFunction) or
      // non-native arrays are still caught by enterTypeReference.
      return !hasIncompatibleNode;
    }

    @Override
    public boolean enterMethodInvocation(MethodInvocation invocation) {
      if (hasIncompatibleNode || nonNativeVarargsName == null) {
        return !hasIncompatibleNode;
      }
      // A non-native varargs (e.g. `String...`) is not a JavaScript array in J2Wasm. It is copied
      // into one when passed as is to a native method, but it cannot be cast to the native varargs
      // of the method a JsOverlay delegates to, e.g. `Js.<FooUnionType[]>uncheckedCast(varargs)`.
      hasIncompatibleNode =
          invocation.getInvocationTarget() instanceof TypeQualifier target
              && target.getType().isReferenceTo(JS)
              && invocation.getMethodName().equals("uncheckedCast")
              && invocation.getArguments().size() == 1
              && invocation.getArguments().get(0) instanceof LiteralExpression argument
              && nonNativeVarargsName.equals(argument.getLiteral());
      return !hasIncompatibleNode;
    }

    @Override
    public boolean enterMethod(Method method) {
      if (method.hasVarargsParameter()) {
        Parameter varargsParameter = Iterables.getLast(method.getParameters());
        if (!isNativeJsTypeOrArray(varargsParameter.getType())) {
          nonNativeVarargsName = varargsParameter.getName();
        }
      }

      // typeParameters is not @Visitable on Method.
      for (TypeReference typeParameter : method.getTypeParameters()) {
        if (hasIncompatibleNode) {
          break;
        }
        typeParameter.accept(this);
      }
      return !hasIncompatibleNode;
    }

    @Override
    public void exitMethod(Method method) {
      nonNativeVarargsName = null;
    }

    private boolean isIncompatible(TypeReference typeReference) {
      Type typeDeclaration = typeReference.getTypeDeclaration();
      return typeReference.isReferenceTo(JS_CONSTRUCTOR_FN)
          || typeReference.isReferenceTo(CLASS)
          || typeReference.isReferenceTo(ARRAY_STAMPER)
          || (typeReference instanceof ArrayTypeReference && !isNativeJsTypeOrArray(typeReference))
          || (typeDeclaration != null && isIncompatibleType.test(typeDeclaration));
    }
  }
}
