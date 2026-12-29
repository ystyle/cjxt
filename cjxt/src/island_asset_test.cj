package cjxt

import std.unittest.*
import std.unittest.testmacro.*

// 内置 island 资产注册：JS/wasm 进入 App，默认 CSP 自动允许 wasm。
@Test
public class IslandAssetTest {
    @TestCase
    public func testAddIslandStoresAssetsAndCspAllowsWasm(): Unit {
        let app = App()
        let js = "export async function mount() {}"
        let wasm = "asm".toArray()
        app.addIsland("demo", js, wasm, mjs: "export const x = 1;")
        @Expect(app.islandJS.contains("demo"), true)
        @Expect(app.islandWasm.contains("demo"), true)
        @Expect(app.islandMjs.contains("demo"), true)
        let csp = app.cspHeader("N1")
        @Expect(csp.contains("'wasm-unsafe-eval'"), true)
        @Expect(csp.contains("'nonce-N1'"), true)
        // 没有注册 island 的应用不额外放宽 CSP
        let plain = App().cspHeader("N2")
        @Expect(plain.contains("'wasm-unsafe-eval'"), false)
    }
}
