// 动效基础契约：复用 EP transition 资产 + prefers-reduced-motion 降级。
package cjxt

import std.unittest.*
import std.unittest.testmacro.*

@Test
public class MotionCssTest {
    @TestCase
    public func testEpTransitionAssetsAndReducedMotion() {
        @Expect(_componentCSS.contains(".el-fade-in-enter-active"), true)
        @Expect(_componentCSS.contains(".el-fade-in-leave-active"), true)
        @Expect(_componentCSS.contains(".el-zoom-in-center-enter-active"), true)
        @Expect(_componentCSS.contains("prefers-reduced-motion: reduce"), true)
        @Expect(_componentCSS.contains("transition-duration: 0.01ms !important"), true)
        @Expect(_componentCSS.contains(".el-dropdown__popper"), true)
        @Expect(_componentCSS.contains(".el-dropdown__popper.is-open"), true)
        @Expect(_componentCSS.contains("@keyframes cjxt-pop-in"), true)
        @Expect(_componentCSS.contains(".el-select__popper"), true)
        @Expect(_componentCSS.contains("data-cjxt-time-panel"), true)
        @Expect(_islandCSS.contains(".cjxt-vlist-row"), true)
        @Expect(_islandCSS.contains("transition: background-color"), true)
        @Expect(_islandCSS.contains("@keyframes cjxt-vlist-row-in"), true)
        @Expect(_componentCSS.contains(".el-input-number__increase"), true)
        @Expect(_componentCSS.contains(".el-tag"), true)
        @Expect(_componentCSS.contains(".el-pagination"), true)
        @Expect(_componentCSS.contains(".el-dropdown-menu__item"), true)
        @Expect(_componentCSS.contains(".el-select-dropdown__item"), true)
        @Expect(_componentCSS.contains("::view-transition-old(root)"), true)
        @Expect(_componentCSS.contains(".cjxt-collapse-wrap"), true)
        @Expect(_componentCSS.contains("[data-cjxt-motion=off]"), true)
        @Expect(generateHtmlShell("sid", config: AppConfig(motion: false)).contains("data-cjxt-motion=\"off\""), true)
        @Expect(generateHtmlShell("sid", config: AppConfig()).contains("data-cjxt-motion=\"off\""), false)
    }
}
