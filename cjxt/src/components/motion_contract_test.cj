// 动效契约：需要离开过渡的浮层必须在服务端根节点标记 data-cjxt-leave。
package cjxt.components

import cjxt.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

func motionRenderJson(node: IComponent): String {
    let expanded = RenderContext.expandTree(node, "")
    let handlers = HashMap<String, ActionHandler>()
    let json = serializeSubtree(expanded, handlers)
    RenderContext.clearDirty()
    json
}

@Test
public class MotionContractTest {
    @TestCase
    public func testOverlayLeaveMarkers(): Unit {
        let dialog = Dialog([text("内容")]).visible(Signal<Bool>(true)).title("Dialog")
        @Expect(motionRenderJson(dialog).contains("data-cjxt-leave"), true)
        let drawer = Drawer([text("内容")]).visible(Signal<Bool>(true)).title("Drawer")
        @Expect(motionRenderJson(drawer).contains("data-cjxt-leave"), true)
        let box = MessageBox(Signal<Bool>(true)).title("提示").message("内容")
        @Expect(motionRenderJson(box).contains("data-cjxt-leave"), true)
    }

    @TestCase
    public func testClientDurationProps(): Unit {
        let handlers = HashMap<String, ActionHandler>()
        let tip = serializeSubtree(Tooltip("t", "x").duration(450).render(), handlers)
        @Expect(tip.contains("\"duration\":450"), true)
        let pop = serializeSubtree(Popover("t", "x", "").duration(300).render(), handlers)
        @Expect(pop.contains("\"duration\":300"), true)
        let pc = serializeSubtree(Popconfirm("t", "x").duration(250).render(), handlers)
        @Expect(pc.contains("\"duration\":250"), true)
    }

    @TestCase
    public func testSelectLeaveMarker(): Unit {
        let select = Select([SelectOption([text("A")], "a")]).bindOpen(Signal<Bool>(true))
        @Expect(motionRenderJson(select).contains("data-cjxt-leave"), true)
    }
}
