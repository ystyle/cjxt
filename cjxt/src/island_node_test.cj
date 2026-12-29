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
}
