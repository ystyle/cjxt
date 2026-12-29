package ystyle::create_cjxt_app

import std.unittest.*
import std.unittest.testmacro.*

@Test
class CliTest {
    @TestCase
    func derivesPackageName() {
        @Expect(derivePackageName("my-app"), "my_app")
        @Expect(derivePackageName("MyApp"), "myapp")
        @Expect(derivePackageName("apps/My-App"), "my_app")
        @Expect(derivePackageName("123app"), "app_123app")
        @Expect(derivePackageName(""), "app")
    }

    @TestCase
    func validatesProjectPath() {
        @Expect(validateProjectPath("my-app").isNone(), true)
        @Expect(validateProjectPath("apps/my-app").isNone(), true)
        @Expect(validateProjectPath("").isSome(), true)
        @Expect(validateProjectPath("../evil").isSome(), true)
        @Expect(validateProjectPath("/abs").isSome(), true)
        @Expect(validateProjectPath("C:\\abs").isSome(), true)
    }

    @TestCase
    func helpAndVersionReturnZero() {
        @Expect(runCli(["--help"]), 0)
        @Expect(runCli(["-V"]), 0)
    }

    @TestCase
    func listCommandsReturnZero() {
        @Expect(runCli(["list-templates"]), 0)
        @Expect(runCli(["list-features"]), 0)
    }

    @TestCase
    func dryRunSucceedsWithoutWriting() {
        @Expect(runCli(["my-app", "--template", "minimal", "--yes", "--dry-run"]), 0)
        @Expect(runCli(["my-app", "--template", "web", "--features", "components,docker", "--yes", "--dry-run"]), 0)
    }

    @TestCase
    func nonInteractiveNeedsTemplateOrYes() {
        @Expect(runCli(["my-app"]), 1)
    }

    @TestCase
    func unknownTemplateFails() {
        @Expect(runCli(["my-app", "--template", "nope", "--yes", "--dry-run"]), 1)
    }

    @TestCase
    func unsupportedFeatureFails() {
        @Expect(runCli(["my-app", "--template", "minimal", "--features", "nope", "--yes", "--dry-run"]), 1)
    }

    @TestCase
    func invalidProjectPathFails() {
        @Expect(runCli(["../evil", "--template", "minimal", "--yes", "--dry-run"]), 1)
    }
}
