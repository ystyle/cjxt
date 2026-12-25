package cjxt.host

import cjxt.*
import std.collection.{ArrayList, HashMap}
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.JsonValue

class FakeHostBridge <: HostBridge {
    var nextId: Int64 = 0
    var subs: HashMap<String, (String, (JsonValue) -> Unit)> = HashMap<String, (String, (JsonValue) -> Unit)>()
    var pushed: ArrayList<(String, JsonValue)> = ArrayList<(String, JsonValue)>()
    var calls: ArrayList<String> = ArrayList<String>()

    public func invoke(service: String, method: String, args: Array<JsonValue>): JsonValue {
        this.calls.add("${service}.${method}")
        JsonValue.fromStr("42")
    }

    public func subscribe(event: String, handler: (JsonValue) -> Unit): String {
        this.nextId += 1
        let id = "sub-${this.nextId}"
        this.subs.add(id, (event, handler))
        id
    }

    public func unsubscribe(subId: String): Unit {
        this.subs.remove(subId)
    }

    public func push(event: String, payload: JsonValue): Unit {
        this.pushed.add((event, payload))
    }

    // 测试驱动：把事件分发给所有订阅者
    public func fire(event: String, payload: JsonValue): Unit {
        let list = ArrayList<(String, (JsonValue) -> Unit)>()
        for ((_, v) in this.subs) { list.add(v) }
        for ((e, h) in list) {
            if (e == event) { h(payload) }
        }
    }
}

@Test
public class HostBridgeTest {
    @TestCase
    public func testInvokeForwards(): Unit {
        let bridge = FakeHostBridge()
        let ctx = HostContext(bridge)
        let v = ctx.invoke("panel", "stats", Array<JsonValue>())
        @Expect(v.asInt().getValue(), 42)
        @Expect(bridge.calls.size, 1)
        @Expect(bridge.calls[0], "panel.stats")
    }

    @TestCase
    public func testSubscribeAndUnsubscribeByExactId(): Unit {
        let bridge = FakeHostBridge()
        let ctx = HostContext(bridge)
        let a = ctx.subscribe("panel/stats", { _ => () })
        let b = ctx.subscribe("panel/stats", { _ => () })
        @Expect(ctx.subscriptionCount(), 2)
        ctx.unsubscribe(a)
        @Expect(ctx.subscriptionCount(), 1)
        @Expect(bridge.subs.contains(a), false)
        @Expect(bridge.subs.contains(b), true)
    }

    @TestCase
    public func testHostSignalUpdatesEvenWithoutPushDelivery(): Unit {
        let bridge = FakeHostBridge()
        let ctx = HostContext(bridge)
        let sig = HostSignal<Int64>("panel/count", { v => v.asInt().getValue() }, 0)
        sig.attach(ctx, "sid-1")
        @Expect(sig.get(), 0)
        bridge.fire("panel/count", JsonValue.fromStr("7"))
        @Expect(sig.get(), 7)
        @Expect(ctx.getSessionId(), "sid-1")
        @Expect(sig.isAttached(), true)
        sig.detach()
        @Expect(sig.isAttached(), false)
        @Expect(ctx.subscriptionCount(), 0)
        bridge.fire("panel/count", JsonValue.fromStr("9"))
        @Expect(sig.get(), 7)
    }

    @TestCase
    public func testTwoSignalsSameEventDetachOneKeepsOther(): Unit {
        let bridge = FakeHostBridge()
        let ctx = HostContext(bridge)
        let a = HostSignal<Int64>("panel/count", { v => v.asInt().getValue() }, 0)
        let b = HostSignal<Int64>("panel/count", { v => v.asInt().getValue() }, 0)
        a.attach(ctx, "sid-2")
        b.attach(ctx, "sid-2")
        a.detach()
        bridge.fire("panel/count", JsonValue.fromStr("5"))
        @Expect(a.get(), 0)
        @Expect(b.get(), 5)
    }
}
