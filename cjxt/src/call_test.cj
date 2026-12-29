package cjxt

import cjxt.macros.*
import std.collection.ArrayList
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*

// ── @ClientCallable 注册的测试方法（全局唯一方法名，避免测试间互相影响）──

@ClientCallable["test.echo"]
func testCallableEcho(ctx: ActionContext, text: String, times: Int64): String {
    var out = ""
    var i = 0
    while (i < times) {
        out = out + text
        i += 1
    }
    out
}

@ClientCallable["test.add"]
func testCallableAdd(ctx: ActionContext, a: Int64, b: Int64): Int64 {
    a + b
}

@ClientCallable["test.negate"]
func testCallableNegate(ctx: ActionContext, v: Bool): Bool {
    !v
}

@ClientCallable["test.boom"]
func testCallableBoom(ctx: ActionContext, reason: String): String {
    throw CallException("forbidden", reason)
}

@ClientCallable["test.internal"]
func testCallableInternal(ctx: ActionContext): String {
    throw Exception("secret detail")
}

@ClientCallable["test.unit"]
func testCallableUnit(ctx: ActionContext): Unit {
    ()
}

@ClientCallable["test.slow"]
func testCallableSlow(ctx: ActionContext): String {
    sleep(Duration.millisecond * 250)
    "done"
}

@ClientCallable["test.who"]
func testCallableWho(ctx: ActionContext): String {
    match (ctx.getContext().get("username")) {
        case Some(v) => v
        case None => "anonymous"
    }
}

@ClientCallable["test.hasctx"]
func testCallableHasCtx(ctx: ActionContext): Bool {
    ctx.getSessionContext().isSome()
}

func callTestNowMs(): Int64 {
    DateTime.now().toUnixTimeStamp().toMilliseconds()
}

// 脱离连接会话的帧收集器：call 是异步执行的，必须按 deadline 轮询出站缓冲。
class CallFrames {
    let app: App
    let sid: String
    var seen: ArrayList<String> = ArrayList<String>()
    let start: Int64

    init(app: App, sid: String) {
        this.app = app
        this.sid = sid
        this.start = callTestNowMs()
        // 丢弃建会话时的 connected + 初始树帧
        let _ = app.drainDetachedFrames(sid)
    }

    func drainMore(): Unit {
        for (f in this.app.drainDetachedFrames(this.sid)) {
            this.seen.add(f)
        }
    }

    func waitFor(marker: String, timeoutMs: Int64): String {
        while (true) {
            this.drainMore()
            for (f in this.seen) {
                if (f.contains(marker)) { return f }
            }
            if (callTestNowMs() - this.start > timeoutMs) { return "" }
            sleep(Duration.millisecond * 10)
        }
        ""
    }

    func count(marker: String): Int64 {
        this.drainMore()
        var n: Int64 = 0
        for (f in this.seen) {
            if (f.contains(marker)) { n += 1 }
        }
        n
    }
}

@Test
public class ClientCallableTest {
    @TestCase
    public func testMacroRegistersTopLevelMethods(): Unit {
        let reg = CallRegistry.global()
        @Expect(reg.has("test.echo"), true)
        @Expect(reg.has("test.add"), true)
        @Expect(reg.has("test.negate"), true)
        @Expect(reg.has("test.boom"), true)
        @Expect(reg.has("test.internal"), true)
        @Expect(reg.has("test.unit"), true)
    }

    @TestCase
    public func testTypedArgsAndStringResult(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        @Expect(app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":1,\"method\":\"test.echo\",\"args\":[\"ab\",3]}"), true)
        let res = frames.waitFor("\"kind\":\"result\",\"id\":1,", 2000)
        @Expect(res != "", true)
        @Expect(res.contains("\"ok\":true"), true)
        @Expect(res.contains("\"value\":\"ababab\""), true)
    }

    @TestCase
    public func testIntAndBoolResults(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":2,\"method\":\"test.add\",\"args\":[2,3]}")
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":3,\"method\":\"test.negate\",\"args\":[true]}")
        let add = frames.waitFor("\"kind\":\"result\",\"id\":2,", 2000)
        @Expect(add.contains("\"value\":5"), true)
        let neg = frames.waitFor("\"kind\":\"result\",\"id\":3,", 2000)
        @Expect(neg.contains("\"value\":false"), true)
    }

    @TestCase
    public func testUnitResultSerializesNull(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":4,\"method\":\"test.unit\",\"args\":[]}")
        let res = frames.waitFor("\"kind\":\"result\",\"id\":4,", 2000)
        @Expect(res.contains("\"ok\":true"), true)
        @Expect(res.contains("\"value\":null"), true)
    }

    @TestCase
    public func testCallExceptionMapsToStructuredError(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":5,\"method\":\"test.boom\",\"args\":[\"no\"]}")
        let res = frames.waitFor("\"kind\":\"result\",\"id\":5,", 2000)
        @Expect(res.contains("\"ok\":false"), true)
        @Expect(res.contains("\"code\":\"forbidden\""), true)
        @Expect(res.contains("\"message\":\"no\""), true)
    }

    @TestCase
    public func testUnexpectedExceptionDoesNotLeakDetails(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":6,\"method\":\"test.internal\",\"args\":[]}")
        let res = frames.waitFor("\"kind\":\"result\",\"id\":6,", 2000)
        @Expect(res.contains("\"ok\":false"), true)
        @Expect(res.contains("\"code\":\"internal_error\""), true)
        @Expect(res.contains("secret detail"), false)
    }

    @TestCase
    public func testBadArgsAndUnknownMethod(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":7,\"method\":\"test.add\",\"args\":[\"x\",1]}")
        let bad = frames.waitFor("\"kind\":\"result\",\"id\":7,", 2000)
        @Expect(bad.contains("\"code\":\"bad_args\""), true)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":8,\"method\":\"test.nope\",\"args\":[]}")
        let unk = frames.waitFor("\"kind\":\"result\",\"id\":8,", 2000)
        @Expect(unk.contains("\"code\":\"unknown_method\""), true)
    }

    @TestCase
    public func testMalformedCallReturnsProtocolError(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":\"oops\",\"method\":\"test.echo\"}")
        let res = frames.waitFor("\"kind\":\"error\",\"code\":\"bad_call\"", 2000)
        @Expect(res != "", true)
    }

    @TestCase
    public func testDuplicateInFlightIdRejected(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":9,\"method\":\"test.slow\",\"args\":[]}")
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":9,\"method\":\"test.echo\",\"args\":[\"x\",1]}")
        let dup = frames.waitFor("\"code\":\"duplicate_id\"", 2000)
        @Expect(dup != "", true)
        let done = frames.waitFor("\"kind\":\"result\",\"id\":9,\"ok\":true", 2000)
        @Expect(done != "", true)
    }

    @TestCase
    public func testCancelSuppressesLateResult(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":10,\"method\":\"test.slow\",\"args\":[]}")
        let _ = app.feedDetachedMessage(sid, "{\"type\":\"cancel\",\"id\":10}")
        let cancelled = frames.waitFor("\"code\":\"cancelled\"", 2000)
        @Expect(cancelled != "", true)
        // 等方法线程跑完（约 250ms），确认迟到结果被丢弃
        sleep(Duration.millisecond * 500)
        frames.drainMore()
        @Expect(frames.count("\"kind\":\"result\",\"id\":10,"), 1)
    }

    @TestCase
    public func testRegistryRejectsDuplicateMethod(): Unit {
        let reg = CallRegistry.global()
        reg.register("test.dup", { ctx, args => "null" })
        var threw = false
        try {
            reg.register("test.dup", { ctx, args => "null" })
        } catch (e: Exception) {
            threw = true
        }
        @Expect(threw, true)
    }

    @TestCase
    public func testHandlerSeesSessionContext(): Unit {
        let app = App()
        let (sid, _) = app.renderDetachedPage("/inline-probe").getOrThrow()
        let session = app.sessions.get(sid).getOrThrow()
        session.context["username"] = "alice"
        let frames = CallFrames(app, sid)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":11,\"method\":\"test.who\",\"args\":[]}")
        let res = frames.waitFor("\"kind\":\"result\",\"id\":11,", 2000)
        @Expect(res.contains("\"value\":\"alice\""), true)
        let _ = app.feedDetachedMessage(sid,
            "{\"type\":\"call\",\"id\":12,\"method\":\"test.hasctx\",\"args\":[]}")
        let has = frames.waitFor("\"kind\":\"result\",\"id\":12,", 2000)
        @Expect(has.contains("\"value\":true"), true)
    }
}

@Test
public class CallRequestParsingTest {
    @TestCase
    public func testParsesNumericIdAndMixedArgs(): Unit {
        let req = parseCallRequest("{\"type\":\"call\",\"id\":42,\"method\":\"orders.search\",\"args\":[\"牛奶\",1,true]}")
        @Expect(req.isSome(), true)
        let r = req.getOrThrow()
        @Expect(r.id, 42)
        @Expect(r.method, "orders.search")
        @Expect(r.args.size, 3)
    }

    @TestCase
    public func testMissingArgsDefaultsToEmpty(): Unit {
        let req = parseCallRequest("{\"type\":\"call\",\"id\":1,\"method\":\"m\"}")
        @Expect(req.isSome(), true)
        @Expect(req.getOrThrow().args.size, 0)
    }

    @TestCase
    public func testInvalidShapesRejected(): Unit {
        @Expect(parseCallRequest("not json").isNone(), true)
        @Expect(parseCallRequest("{\"type\":\"call\",\"method\":\"m\"}").isNone(), true)
        @Expect(parseCallRequest("{\"type\":\"call\",\"id\":\"x\",\"method\":\"m\"}").isNone(), true)
        @Expect(parseCallRequest("{\"type\":\"call\",\"id\":1,\"method\":\"\"}").isNone(), true)
        @Expect(parseCallRequest("{\"type\":\"call\",\"id\":1,\"method\":\"m\",\"args\":1}").isNone(), true)
    }

    @TestCase
    public func testCancelIdParsing(): Unit {
        @Expect(parseCancelId("{\"type\":\"cancel\",\"id\":7}").getOrThrow(), 7)
        @Expect(parseCancelId("{\"type\":\"cancel\"}").isNone(), true)
        @Expect(parseCancelId("nope").isNone(), true)
    }
}
