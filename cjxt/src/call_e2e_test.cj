package cjxt

import cjxt.macros.*
import std.collection.ArrayList
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.url.URL
import stdx.net.http.{ClientBuilder, WebSocket, WebSocketFrame, WebSocketFrameType}

// 真实 WS 端到端：call / result 帧经 listenLoop 分发（不是脱离连接的 BufferSink）。

class CallE2EPage <: Component {
    public init() {}
    public func render(): IComponent {
        div([text("call e2e")])
    }
}

@ClientCallable["e2e.add"]
func callE2EAdd(ctx: ActionContext, a: Int64, b: Int64): Int64 {
    a + b
}

@ClientCallable["e2e.slow"]
func callE2ESlow(ctx: ActionContext, ms: Int64): String {
    sleep(Duration.millisecond * ms)
    "slept"
}

@Test
public class CallE2ETest {
    static var port: UInt16 = 18133

    @TestCase
    public func testWsCallResultAndCancel(): Unit {
        RouteRegistry.global().register("/", { => CallE2EPage() })
        let app = App().host("127.0.0.1").port(CallE2ETest.port)
        spawn {
            try {
                app.serve()
            } catch (e: Exception) {
                println("[call-e2e] serve error: " + e.message)
            }
        }
        sleep(Duration.millisecond * 300)
        let client = ClientBuilder().build()
        let (ws, _) = WebSocket.upgradeFromClient(client,
            URL.parse("ws://127.0.0.1:${CallE2ETest.port}/ws"))
        ws.write(WebSocketFrameType.TextWebFrame, "{\"sessionId\":\"call-e2e-1\"}".toArray())
        // 跳过 connected + 初始树
        var sawConnected = false
        while (!sawConnected) {
            let f = ws.read()
            if (f.frameType == WebSocketFrameType.TextWebFrame) {
                let raw = String.fromUtf8(f.payload)
                if (raw.contains("\"kind\":\"connected\"")) { sawConnected = true }
            }
        }
        // 1) 正常调用
        ws.write(WebSocketFrameType.TextWebFrame,
            "{\"type\":\"call\",\"id\":77,\"method\":\"e2e.add\",\"args\":[4,5]}".toArray())
        let okFrame = readUntilContains(ws, "\"kind\":\"result\",\"id\":77,")
        @Expect(okFrame.contains("\"ok\":true"), true)
        @Expect(okFrame.contains("\"value\":9"), true)
        // 2) 未知方法
        ws.write(WebSocketFrameType.TextWebFrame,
            "{\"type\":\"call\",\"id\":78,\"method\":\"e2e.nope\",\"args\":[]}".toArray())
        let unknown = readUntilContains(ws, "\"kind\":\"result\",\"id\":78,")
        @Expect(unknown.contains("\"code\":\"unknown_method\""), true)
        // 3) 取消：立刻回 cancelled，迟到的 ok 结果不得出现
        ws.write(WebSocketFrameType.TextWebFrame,
            "{\"type\":\"call\",\"id\":88,\"method\":\"e2e.slow\",\"args\":[500]}".toArray())
        ws.write(WebSocketFrameType.TextWebFrame, "{\"type\":\"cancel\",\"id\":88}".toArray())
        let cancelled = readUntilContains(ws, "\"kind\":\"result\",\"id\":88,")
        @Expect(cancelled.contains("\"code\":\"cancelled\""), true)
        // 等慢方法线程结束，再发一条正常调用；期间若出现 id=88 的 ok 结果即失败
        sleep(Duration.millisecond * 700)
        ws.write(WebSocketFrameType.TextWebFrame,
            "{\"type\":\"call\",\"id\":89,\"method\":\"e2e.add\",\"args\":[1,2]}".toArray())
        var lateOk = false
        var saw89 = false
        while (!saw89) {
            let f = ws.read()
            if (f.frameType == WebSocketFrameType.TextWebFrame) {
                let raw = String.fromUtf8(f.payload)
                if (raw.contains("\"kind\":\"result\",\"id\":88,\"ok\":true")) { lateOk = true }
                if (raw.contains("\"kind\":\"result\",\"id\":89,")) { saw89 = true }
            }
        }
        @Expect(lateOk, false)
        ws.closeConn()
        app.stop()
    }

    private func readUntilContains(ws: WebSocket, marker: String): String {
        var tries = 0
        while (tries < 20) {
            let f = ws.read()
            if (f.frameType == WebSocketFrameType.TextWebFrame) {
                let raw = String.fromUtf8(f.payload)
                if (raw.contains(marker)) { return raw }
            }
            tries += 1
        }
        ""
    }
}
