package ystyle::create_cjxt_app

import std.unittest.*
import std.unittest.testmacro.*

@Test
class ManifestTest {
    @TestCase
    func parsesTemplateManifest() {
        let m = parseTemplateManifest("""
name = "web"
title = "Web 应用"
description = "多页"
features = ["components", "docker"]
default_features = ["components"]
""")
        @Expect(m.name, "web")
        @Expect(m.title, "Web 应用")
        @Expect(m.features.size, 2)
        @Expect(m.features[0], "components")
        @Expect(m.defaultFeatures.size, 1)
        @Expect(m.defaultFeatures[0], "components")
    }

    @TestCase
    func parsesFeatureManifest() {
        let m = parseFeatureManifest("""
name = "components"
title = "组件库"
description = "内联 EP 样式"
templates = ["minimal", "web"]
wiring = [".UseComponent()"]
""")
        @Expect(m.name, "components")
        @Expect(m.title, "组件库")
        @Expect(m.wiring.size, 1)
        @Expect(m.wiring[0], ".UseComponent()")
        @Expect(m.templates.size, 2)
    }

    @TestCase
    func invalidTomlFallsBackToEmpty() {
        let m = parseTemplateManifest("this is not toml ====")
        @Expect(m.name, "")
        @Expect(m.features.size, 0)
    }

    @TestCase
    func missingKeysAreEmpty() {
        let m = parseFeatureManifest("name = \"x\"")
        @Expect(m.title, "")
        @Expect(m.templates.size, 0)
        @Expect(m.wiring.size, 0)
    }
}
