package {{packageName}}

import std.unittest.*
import std.unittest.testmacro.*

@Test
class SmokeTest {
    @TestCase
    func projectNameIsNotEmpty() {
        @Expect("{{projectName}}".size > 0, true)
    }
}
