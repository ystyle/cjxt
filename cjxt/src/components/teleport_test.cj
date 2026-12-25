// 浮层 teleport 契约：服务端给需要 escape 祖先裁剪的浮层打 `data-cjxt-teleport` 标记，
// 客户端（cangjie-ui.js 的 setupTeleport）把真实节点挂到 body 下的 portal，原树位置留隐藏占位。
// 这里锁住「哪些服务端浮层打了标记、模式是什么」；浏览器行为由 agent-browser 实测验证。
package cjxt.components

import cjxt.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

func teleportRenderJson(node: IComponent): String {
    let expanded = RenderContext.expandTree(node, "")
    let handlerMap = HashMap<String, ActionHandler>()
    let json = serializeSubtree(expanded, handlerMap)
    RenderContext.clearDirty()
    json
}

@Test
public class TeleportMarkerTest {
    @TestCase
    public func testDropdownPopperTeleportsToAnchor(): Unit {
        let dd = Dropdown(text("更多")).menu([DropdownItem().content("编辑").command("edit")])
        let json = teleportRenderJson(dd)
        @Expect(json.contains("\"data-cjxt-teleport\":\"anchor\""), true)
    }

    @TestCase
    public func testMessageBoxOverlayTeleportsToBody(): Unit {
        let mb = MessageBox(Signal<Bool>(true)).kind(MessageBoxKind2.Alert).title("提示")
        let json = teleportRenderJson(mb)
        @Expect(json.contains("\"data-cjxt-teleport\":\"body\""), true)
    }

    @TestCase
    public func testTimePickerPopperTeleportsToAnchor(): Unit {
        let tp = TimePicker().bind(Signal<String>("09:30:45"))
        let json = teleportRenderJson(tp)
        @Expect(json.contains("\"data-cjxt-teleport\":\"anchor\""), true)
    }

    @TestCase
    public func testColorPickerPanelTeleportsToAnchor(): Unit {
        let open = Signal<Bool>(true)
        let cp = ColorPicker().bindOpen(open)
        let json = teleportRenderJson(cp)
        @Expect(json.contains("el-color-picker__panel"), true)
        @Expect(json.contains("\"data-cjxt-teleport\":\"anchor\""), true)
    }

    @TestCase
    public func testDatePickerPopperTeleportsToAnchor(): Unit {
        let dp = DatePicker()
        dp._open.set(true)
        let json = teleportRenderJson(dp)
        @Expect(json.contains("el-picker__popper"), true)
        @Expect(json.contains("\"data-cjxt-teleport\":\"anchor\""), true)
    }

    @TestCase
    public func testDateRangePickerPopperTeleportsToAnchor(): Unit {
        let dp = DateRangePicker()
        dp._open.set(true)
        let json = teleportRenderJson(dp)
        @Expect(json.contains("el-picker__popper"), true)
        @Expect(json.contains("\"data-cjxt-teleport\":\"anchor\""), true)
    }

    @TestCase
    public func testCascaderPopperTeleportsToAnchor(): Unit {
        let c = Cascader(ArrayList<CascaderNode>(), Signal<ArrayList<String>>(ArrayList<String>()))
        c._open.set(true)
        let json = teleportRenderJson(c)
        @Expect(json.contains("el-cascader__dropdown"), true)
        @Expect(json.contains("\"data-cjxt-teleport\":\"anchor\""), true)
    }
}