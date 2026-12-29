package cjxt

import cjxt.macros.*
import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.stream.JsonSerializable

@Page["/__island-probe", "island probe"]
class IslandProbePage <: Component {
    public init() {}
    public func render(): IComponent {
        let props = HashMap<String, JsonSerializable>()
        props["count"] = 7
        div([IslandNode("Counter", props: props, src: "/poc/adapter.js")])
    }
}

let islandActionProbeCount = Signal<Int64>(0)

@Page["/__island-action-probe", "island action probe"]
class IslandActionProbePage <: Component {
    public init() {}
    public func render(): IComponent {
        let props = HashMap<String, JsonSerializable>()
        props["count"] = islandActionProbeCount.get()
        div([IslandNode("Counter", props: props).on("inc", { _ =>
            islandActionProbeCount.set(islandActionProbeCount.get() + 1)
            PatchResult.ReRender
        })])
    }
}

// IslandNode 占位节点契约：wire 形状、路径派生实例 id、fallback 子树与 handler 收集、ref 寻址。
@Test
public class IslandNodeTest {
    @TestCase
    public func testIslandNodeWireShape(): Unit {
        let props = HashMap<String, JsonSerializable>()
        props["count"] = 3
        let node = IslandNode("Counter", props: props, src: "/poc/island-adapter.js", refName: "counter")
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(node, handlers)
        @Expect(json.contains("\"type\":\"island:Counter\""), true)
        @Expect(json.contains("\"props\":{\"count\":3}"), true)
        @Expect(json.contains("\"src\":\"/poc/island-adapter.js\""), true)
        @Expect(json.contains("\"ref\":\"counter\""), true)
        // 可选字段缺省不输出
        let plain = serializeSubtree(IslandNode("Plain"), handlers)
        @Expect(plain.contains("\"src\""), false)
        @Expect(plain.contains("\"fallback\""), false)
        @Expect(plain.contains("\"ref\""), false)
    }

    @TestCase
    public func testExpandTreeAssignsStablePathId(): Unit {
        let p1 = HashMap<String, JsonSerializable>()
        p1["count"] = 1
        let first = RenderContext.expandTree(div([IslandNode("Counter", props: p1)]), "")
        let h1 = HashMap<String, ActionHandler>()
        let json1 = serializeSubtree(first, h1)
        @Expect(json1.contains("\"id\":\"island:children/0\""), true)
        let p2 = HashMap<String, JsonSerializable>()
        p2["count"] = 2
        let second = RenderContext.expandTree(div([IslandNode("Counter", props: p2)]), "")
        let h2 = HashMap<String, ActionHandler>()
        let json2 = serializeSubtree(second, h2)
        @Expect(json2.contains("\"id\":\"island:children/0\""), true)
        @Expect(json2.contains("\"count\":2"), true)
    }

    @TestCase
    public func testExplicitInstanceIdPreserved(): Unit {
        let node = RenderContext.expandTree(div([IslandNode("Counter", instanceId: "my-island")]), "")
        let json = serializeSubtree(node, HashMap<String, ActionHandler>())
        @Expect(json.contains("\"id\":\"my-island\""), true)
    }

    @TestCase
    public func testFallbackSerializedAndHandlersCollected(): Unit {
        let fb = button([text("fallback")]).onClick({ _ => PatchResult.ReRender })
        let node = RenderContext.expandTree(IslandNode("Counter", fallback: Some(fb)), "")
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(node, handlers)
        @Expect(json.contains("\"fallback\":{"), true)
        @Expect(json.contains("fallback"), true)
        // fallback 的 handler id 已按合成路径稳定化，并进入 handlerMap
        @Expect(handlers.contains("h:island-fallback:click"), true)
        let all = HashMap<String, ActionHandler>()
        RenderContext.collectHandlersFromTree(node, all)
        @Expect(all.contains("h:island-fallback:click"), true)
    }

    @TestCase
    public func testIslandRefCollected(): Unit {
        let tree = RenderContext.expandTree(div([IslandNode("Counter", refName: "counter")]), "")
        let refs = HashMap<String, String>()
        collectRefsFromTree(tree, "", refs)
        @Expect(refs.get("counter") == Some("children/0"), true)
    }

    @TestCase
    public func testPageRendersIslandPlaceholder(): Unit {
        let app = App()
        let rendered = app.renderDetachedPage("/__island-probe")
        @Expect(rendered.isSome(), true)
        let (sid, html) = rendered.getOrThrow()
        @Expect(html.contains("island:Counter"), true)
        @Expect(html.contains("island:children/0"), true)
        @Expect(html.contains("\"count\":7"), true)
        let _ = app.closeDetachedSession(sid)
    }

    @TestCase
    public func testIslandActionsStabilizedAndCollected(): Unit {
        let called = Box<Bool>(false)
        let h: ActionHandler = { _ =>
            called.value = true
            PatchResult.ReRender
        }
        let tree = RenderContext.expandTree(div([IslandNode("Counter").on("inc", h)]), "")
        let handlers = HashMap<String, ActionHandler>()
        let json = serializeSubtree(tree, handlers)
        @Expect(json.contains("\"actions\":{\"inc\":\"h:children/0:island:inc\"}"), true)
        @Expect(handlers.contains("h:children/0:island:inc"), true)
        let fn = handlers.get("h:children/0:island:inc").getOrThrow()
        let ctx = ActionContext("s-island", HashMap<String, String>(), HashMap<String, String>(),
            Router("s-island", { _ => () }))
        let _ = fn(ctx)
        @Expect(called.value, true)
        // 重渲染后稳定 id 不变（island 端不需要同步 action id）
        let tree2 = RenderContext.expandTree(div([IslandNode("Counter").on("inc", h)]), "")
        let handlers2 = HashMap<String, ActionHandler>()
        let json2 = serializeSubtree(tree2, handlers2)
        @Expect(json2.contains("\"actions\":{\"inc\":\"h:children/0:island:inc\"}"), true)
    }

    @TestCase
    public func testIslandActionDispatchesThroughSession(): Unit {
        islandActionProbeCount.set(0)
        let app = App()
        let (sid, html) = app.renderDetachedPage("/__island-action-probe").getOrThrow()
        @Expect(html.contains("\"inc\":\"h:children/0:island:inc\""), true)
        let _ = app.drainDetachedFrames(sid)
        let ok = app.feedDetachedMessage(sid,
            "{\"type\":\"action\",\"name\":\"h:children/0:island:inc\",\"params\":{}}")
        @Expect(ok, true)
        let out = app.drainDetachedFrames(sid)
        var sawPatch = false
        for (item in out) {
            if (item.contains("\"count\":1")) { sawPatch = true }
        }
        @Expect(sawPatch, true)
        islandActionProbeCount.set(0)
        let _ = app.closeDetachedSession(sid)
    }
}
