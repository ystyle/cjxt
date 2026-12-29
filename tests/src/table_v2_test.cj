package cjxt_tests

import cjxt.*
import cjxt.components.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

class V2Row {
    let name: String
    let age: String
    init(name: String, age: String) { this.name = name; this.age = age }
}

@Test
public class TableV2Test {
    func json(node: IComponent): String {
        let expanded = RenderContext.expandTree(node, "")
        let handlerMap = HashMap<String, ActionHandler>()
        let out = serializeSubtree(expanded, handlerMap)
        RenderContext.clearDirty()
        out
    }

    @TestCase
    public func testTableV2RendersIslandRows(): Unit {
        let rows = ArrayList<V2Row>()
        for (i in 0..100) { rows.add(V2Row("name-${i}", "${i}")) }
        let table = TableV2<V2Row>()
            .data(Signal<ArrayList<V2Row>>(rows))
            .height(400)
            .rowHeight(40)
            .headerHeight(40)
            .rowKey({ r => r.name })
            .add(TableV2Column<V2Row>().key("name").title("Name").accessor({ r => r.name }).width(120))
            .add(TableV2Column<V2Row>().key("age").title("Age").accessor({ r => r.age }).flexGrow(1))
        let out = this.json(table)
        @Expect(out.contains("\"type\":\"island:VirtualList\""), true)
        @Expect(out.contains("Name"), true)
        @Expect(out.contains("\"cells\""), true)
        @Expect(out.contains("\"actions\":{\"select\":"), true)
        @Expect(out.contains("el-table-v2"), true)
    }
}
