package cjxt_tests

import cjxt.*
import cjxt.components.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class TreeV2Test {
    @TestCase
    public func testTreeV2RendersIslandWithExpandableRows(): Unit {
        let nodes = ArrayList<TreeV2Node>([
            TreeV2Node("a", "根", children: ArrayList<TreeV2Node>([TreeV2Node("b", "子")])),
            TreeV2Node("c", "叶"),
        ])
        let expanded = RenderContext.expandTree(
            TreeV2(nodes).defaultExpandedKeys(ArrayList<String>(["a"])), "")
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(expanded, handlers)
        @Expect(json.contains("\"type\":\"island:VirtualList\""), true)
        @Expect(json.contains("\"key\":\"a\""), true)
        @Expect(json.contains("\"expandable\":true"), true)
        @Expect(json.contains("\"expanded\":true"), true)
        @Expect(json.contains("\"key\":\"b\""), true)
        @Expect(json.contains("\"actions\":{\"select\":"), true)
        @Expect(json.contains("\"toggle\":"), true)
        @Expect(json.contains("el-tree-v2"), true)
        RenderContext.clearDirty()
    }
}
