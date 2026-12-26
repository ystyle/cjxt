// 客户端组件契约回归：@ClientComponent 生成的 props / render / actions 必须保持
// 与前端 window.CJXT.registerComponent / client:<name> 协议一致。
// 浏览器交互由 agent-browser 验证；这里锁服务端产物与 action handler 接线。
package cjxt.components

import cjxt.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.stream.JsonSerializable

class ClientContractProbe {
    var confirmed: Bool = false
    var cancelled: Bool = false
    var other: Bool = false
}

func clientContractCtx(): ActionContext {
    ActionContext("s-client", HashMap<String, String>(), HashMap<String, String>(), Router("s-client", { _ => () }))
}

@Test
public class ClientComponentContractTest {
    @TestCase
    public func testTooltipMacroPropsAndRender(): Unit {
        let tip = Tooltip("提示内容", "悬停")
        let node = tip.render()
        match (node) {
            case cc: ClientComponentNode =>
                @Expect(cc.getComponentName(), "Tooltip")
                @Expect(cc._props.size, 2)
                let json = serializeSubtree(cc, HashMap<String, ActionHandler>())
                @Expect(json.contains("\"type\":\"client:Tooltip\""), true)
                @Expect(json.contains("\"content\":\"提示内容\""), true)
                @Expect(json.contains("\"triggerText\":\"悬停\""), true)
            case _ => @Fail("Tooltip.render() 应返回 ClientComponentNode")
        }
    }

    @TestCase
    public func testClientPropsPreserveJsonTypes(): Unit {
        let tip = Tooltip("t", "x")
            .placement(Placement.BottomStart)
            .effect(TooltipEffect.Dark)
            .trigger(TooltipTrigger.Click)
            .showAfter(300)
            .hideAfter(100)
            .disabled(true)
        let node = tip.render()
        match (node) {
            case cc: ClientComponentNode =>
                let json = serializeSubtree(cc, HashMap<String, ActionHandler>())
                @Expect(json.contains("\"placement\":\"bottom-start\""), true)
                @Expect(json.contains("\"effect\":\"dark\""), true)
                @Expect(json.contains("\"trigger\":\"click\""), true)
                @Expect(json.contains("\"showAfter\":300"), true)
                @Expect(json.contains("\"hideAfter\":100"), true)
                @Expect(json.contains("\"disabled\":true"), true)
            case _ => @Fail("Tooltip.render() 应返回 ClientComponentNode")
        }
    }

    @TestCase
    public func testPopconfirmEventsUseStandardActions(): Unit {
        let probe = ClientContractProbe()
        let pc = Popconfirm("确认删除?", "删除")
            .confirmButtonText("删")
            .cancelButtonText("取消")
            .width(200)
            .onConfirm({ _ => probe.confirmed = true; PatchResult.ReRender })
            .onCancel({ _ => probe.cancelled = true; PatchResult.ReRender })
        let node = pc.render()
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(node, handlers)
        @Expect(json.contains("\"type\":\"client:Popconfirm\""), true)
        @Expect(json.contains("\"confirmButtonText\":\"删\""), true)
        @Expect(json.contains("\"cancelButtonText\":\"取消\""), true)
        @Expect(json.contains("\"width\":200"), true)
        @Expect(json.contains("\"actions\":{"), true)
        @Expect(json.contains("\"confirm\":"), true)
        @Expect(json.contains("\"cancel\":"), true)
        @Expect(handlers.size, 2)
        // 按标准 ActionContext 派发所有 handler，回调应被执行
        let ctx = clientContractCtx()
        for ((_, h) in handlers) {
            let _ = h(ctx)
        }
        @Expect(probe.confirmed, true)
        @Expect(probe.cancelled, true)
        match (node) {
            case cc: ClientComponentNode =>
                match (cc._actions.get("confirm")) {
                    case Some(id) => @Expect(handlers.contains(id), true)
                    case None => @Fail("Popconfirm 缺少 confirm action")
                }
                match (cc._actions.get("cancel")) {
                    case Some(id) => @Expect(handlers.contains(id), true)
                    case None => @Fail("Popconfirm 缺少 cancel action")
                }
            case _ => @Fail("Popconfirm.render() 应返回 ClientComponentNode")
        }
    }

    @TestCase
    public func testPopconfirmWithoutCallbacksHasEmptyActions(): Unit {
        let node = Popconfirm("确认?", "删除").render()
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(node, handlers)
        @Expect(json.contains("\"actions\":{}"), true)
        @Expect(handlers.size, 0)
    }

    @TestCase
    public func testClientNodeOnRegistersHandlersById(): Unit {
        let probe = ClientContractProbe()
        let props = HashMap<String, JsonSerializable>()
        props["label"] = "widget"
        let node = ClientComponentNode("Widget", props)
            .on("confirm", { _ => probe.confirmed = true; PatchResult.ReRender })
            .on("cancel", { _ => probe.cancelled = true; PatchResult.ReRender })
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(node, handlers)
        @Expect(json.contains("\"type\":\"client:Widget\""), true)
        @Expect(json.contains("\"actions\":{"), true)
        @Expect(handlers.size, 2)
        for ((id, _) in handlers) {
            @Expect(json.contains(id), true)
        }
        let ctx = clientContractCtx()
        for ((_, h) in handlers) {
            let _ = h(ctx)
        }
        @Expect(probe.confirmed, true)
        @Expect(probe.cancelled, true)
    }
}
