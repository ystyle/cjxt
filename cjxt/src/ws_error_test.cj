package cjxt

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

/// 收集出站文本的测试 sink
class CollectSink <: PageSink {
    let texts = ArrayList<String>()

    public func sendText(text: String): Unit {
        this.texts.add(text)
    }

    public func sendBinary(bytes: Array<UInt8>): Unit {}

    public func close(): Unit {}
}

/// 协议层错误帧（报告 5.8）：
/// 解析不了 / 类型不认识的消息必须回 {kind:"error"}，不能静默丢弃。
@Test
public class WsErrorFrameTest {

    @TestCase
    public func testUnparseableMessageGetsErrorFrame(): Unit {
        let app = App()
        let session = Session("sid_err", div([]), div([]))
        let state = SessionState(div([]), "/")
        let sink = CollectSink()
        let ok = app.dispatchInbound(sink, state, session, "not json at all")
        @Expect(ok, false)
        @Expect(sink.texts.size, 1)
        @Expect(sink.texts[0].contains("\"kind\":\"error\""), true)
        @Expect(sink.texts[0].contains("unknown_message"), true)
    }

    @TestCase
    public func testUnknownTypeGetsErrorFrame(): Unit {
        let app = App()
        let session = Session("sid_err2", div([]), div([]))
        let state = SessionState(div([]), "/")
        let sink = CollectSink()
        let ok = app.dispatchInbound(sink, state, session, "{\"type\":\"nope\"}")
        @Expect(ok, false)
        @Expect(sink.texts.size, 1)
        @Expect(sink.texts[0].contains("unsupported message type"), true)
    }

    @TestCase
    public func testMissingFieldGetsErrorFrame(): Unit {
        let app = App()
        let session = Session("sid_err3", div([]), div([]))
        let state = SessionState(div([]), "/")
        let sink = CollectSink()
        let ok = app.dispatchInbound(sink, state, session, "{\"type\":\"navigate\"}")
        @Expect(ok, true)
        @Expect(sink.texts.size, 1)
        @Expect(sink.texts[0].contains("bad_navigate"), true)
    }
}
