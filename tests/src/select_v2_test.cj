package cjxt_tests

import cjxt.*
import cjxt.components.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class SelectV2Test {
    func json(node: IComponent): String {
        let expanded = RenderContext.expandTree(node, "")
        let handlerMap = HashMap<String, ActionHandler>()
        let out = serializeSubtree(expanded, handlerMap)
        RenderContext.clearDirty()
        out
    }

    func options(): ArrayList<SelectV2Option> {
        let out = ArrayList<SelectV2Option>()
        for (i in 0..200) { out.add(SelectV2Option("v${i}", "选项 ${i}")) }
        out
    }

    @TestCase
    public func testSelectV2RendersIslandDropdown(): Unit {
        let open = Signal<Bool>(true)
        let value = Signal<String>("v3")
        let out = this.json(SelectV2(this.options()).bindOpen(open).bind(value))
        @Expect(out.contains("\"type\":\"island:VirtualList\""), true)
        @Expect(out.contains("选项 0"), true)
        @Expect(out.contains("\"actions\":{\"select\":"), true)
        @Expect(out.contains("el-select-v2"), true)
        // 不再由服务端逐项渲染 el-select-dropdown__item；数据只通过 island props 下发
        @Expect(out.contains("el-select-dropdown__item"), false)
    }

    @TestCase
    public func testSelectV2MultipleSelectedRows(): Unit {
        let open = Signal<Bool>(true)
        let multi = Signal<ArrayList<String>>(ArrayList<String>(["v1", "v2"]))
        let out = this.json(SelectV2(this.options()).bindOpen(open).bindMulti(multi).multiple())
        @Expect(out.contains("\"selected\":true"), true)
        @Expect(out.contains("选项 1"), true)
        @Expect(out.contains("el-select-v2"), true)
    }
}
