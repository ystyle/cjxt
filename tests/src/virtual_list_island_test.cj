package cjxt_tests

import cjxt.*
import cjxt.components.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class VirtualListIslandTest {
    @TestCase
    public func testRenderContainsIslandPropsAndFallback(): Unit {
        let rows = ArrayList<VirtualRow>()
        rows.add(VirtualRow("a", "Alpha", secondary: "A"))
        rows.add(VirtualRow("b", "Beta"))
        let list = VirtualListIsland(Signal<ArrayList<VirtualRow>>(rows))
            .itemHeight(30).height(120).buffer(2).selectedKey("a")
            .onSelect({ _ => PatchResult.ReRender })
        let expanded = RenderContext.expandTree(list, "")
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(expanded, handlers)
        @Expect(json.contains("\"type\":\"island:VirtualList\""), true)
        @Expect(json.contains("\"items\":["), true)
        @Expect(json.contains("\"key\":\"a\""), true)
        @Expect(json.contains("\"text\":\"Alpha\""), true)
        @Expect(json.contains("\"selectedKey\":\"a\""), true)
        @Expect(json.contains("\"actions\":{\"select\":"), true)
        @Expect(json.contains("\"fallback\":{"), true)
        @Expect(json.contains("cjxt-vlist"), true)
        RenderContext.clearDirty()
    }
}
