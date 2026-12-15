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

import static org.junit.Assert.assertThrows;

import com.google.common.collect.ImmutableList;
import com.google.common.collect.ImmutableMap;
import java.util.List;
import jsinterop.generator.helper.AbortError;
import jsinterop.generator.helper.Problems;
import jsinterop.generator.model.Program;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.junit.runners.JUnit4;

@RunWith(JUnit4.class)
public class IntegerEntitiesConverterTest {

  @Test
  public void duplicateIntegerEntities_throwException() {
    Problems problems = runConverter(ImmutableList.of("foo.Bar.baz", "foo.Bar.qux", "foo.Bar.baz"));

    assertThrows(AbortError.class, problems::report);
  }

  @Test
  public void uniqueIntegerEntities_noError() {
    Problems problems = runConverter(ImmutableList.of("foo.Bar.baz", "foo.Bar.qux"));

    // Unused entities are only reported as warnings in non-strict mode.
    problems.report();
  }

  private static Problems runConverter(List<String> integerEntities) {
    Problems problems = new Problems(/* strict= */ false);
    new IntegerEntitiesConverter(integerEntities, problems).applyTo(new Program(ImmutableMap.of()));
    return problems;
  }
}
