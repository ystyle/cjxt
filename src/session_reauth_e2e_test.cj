package cjxt

import std.collection.{ArrayList, HashMap}
import std.io.StringReader
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.url.URL
import stdx.net.http.{ClientBuilder, WebSocket, WebSocketFrameType}
import stdx.net.http.WebSocketFrame

/// 从 connected 帧里取服务端分配的会话 id。
/// 新契约：会话 id 一律服务端生成，客户端必须采纳（见 5.5）。
func sidFromConnectedFrame(raw: String): String {
    let marker = "\"sessionId\":\""
    match (raw.indexOf(marker, 0)) {
        case Some(i) =>
            let from = i + marker.size
            match (raw.indexOf("\"", from)) {
                case Some(j) => raw[from..j]
                case None => ""
            }
        case None => ""
    }
}

func reauthAdminGuard(ctx: HashMap<String, String>): Option<String> {
    match (ctx.get("isAdmin")) {
        case Some(v) => if (v == "1") { None } else { Some("/login") }
        case None => Some("/login")
    }
}

/**
 * 真实 HTTP + WS 的会话接管回归（报告 5.3）。
 *
 * 契约：恢复会话必须重新出示有效令牌。受害者（带 token）先建立登录态，
 * 攻击者拿同一个 sessionId、不带 token 连上来后，必须看到守卫拒绝，
 * 而不是继承受害者的 isAdmin。
 */
@Test
public class SessionReauthE2ETest {
    static var port: UInt16 = 18161

    @TestCase
    public func testResumeWithoutTokenLosesIdentity(): Unit {
        RouteRegistry.global().register("/", { => div([text("public-home")]) })
        RouteRegistry.global().register("/admin", { => div([text("admin-secret")]) }, "admin", reauthAdminGuard)
        RouteRegistry.global().register("/login", { => div([text("login-page")]) })
        let app = App().host("127.0.0.1").port(SessionReauthE2ETest.port).auth({ t =>
            if (t == "good-token") {
                let m = HashMap<String, String>()
                m["uid"] = "1"
                m["isAdmin"] = "1"
                Some(m)
            } else {
                None
            }
        })
        let serveErr = Box<Option<Exception>>(None)
        spawn {
            try {
                app.serve()
            } catch (e: Exception) {
                serveErr.value = Some(e)
            }
        }
        sleep(Duration.millisecond * 300)
        match (serveErr.value) {
            case Some(_) =>
                @Expect(false, true)
                return
            case None => ()
        }

        // 1) 受害者：HTTP 首屏拿 sid，再带 token 连 WS 建立登录态（连接保持打开）
        let html = fetchPage("/")
        let sid = extractShellSessionId(html)
        @Expect(sid != "", true)
        let victim = upgrade()
        victim.write(WebSocketFrameType.TextWebFrame, "{\"sessionId\":\"${sid}\",\"token\":\"good-token\"}".toArray())
        let vframes = readFrames(victim, 2)
        @Expect(vframes.size >= 1, true)

        // 2) 攻击者：同 sid、不带 token，导航到受保护页
        let attacker = upgrade()
        attacker.write(WebSocketFrameType.TextWebFrame, "{\"sessionId\":\"${sid}\"}".toArray())
        let _ = readFrames(attacker, 1)
        attacker.write(WebSocketFrameType.TextWebFrame,
            "{\"type\":\"navigate\",\"path\":\"/admin\",\"sessionId\":\"${sid}\"}".toArray())
        let frames = readFrames(attacker, 4)
        var sawAdmin = false
        var sawDeny = false
        for (f in frames) {
            if (f.contains("admin-secret")) { sawAdmin = true }
            if (f.contains("\"kind\":\"deny\"")) { sawDeny = true }
        }
        @Expect(sawAdmin, false)
        @Expect(sawDeny, true)

        attacker.closeConn()
        victim.closeConn()
        app.stop()
    }

    private func upgrade(): WebSocket {
        let client = ClientBuilder().build()
        let (w, _) = WebSocket.upgradeFromClient(client, URL.parse("ws://127.0.0.1:${SessionReauthE2ETest.port}/ws"))
        w
    }

    private func readFrames(ws: WebSocket, max: Int64): ArrayList<String> {
        let out = ArrayList<String>()
        for (_ in 0..max) {
            match (readWithTimeout(ws)) {
                case Some(f) => out.add(String.fromUtf8(f.payload))
                case None => break
            }
        }
        out
    }

    private func readWithTimeout(ws: WebSocket): Option<WebSocketFrame> {
        let done = Box<Bool>(false)
        let got = Box<Option<WebSocketFrame>>(None)
        spawn {
            try {
                let f = ws.read()
                got.value = Some(f)
            } catch (e: Exception) {
                got.value = None
            }
            done.value = true
        }
        var waited = 0
        while (waited < 3000 && !done.value) {
            sleep(Duration.millisecond * 20)
            waited += 20
        }
        got.value
    }

    private func fetchPage(path: String): String {
        let client = ClientBuilder().build()
        let resp = client.get("http://127.0.0.1:${SessionReauthE2ETest.port}${path}")
        let text = StringReader(resp.body).readToEnd()
        client.close()
        text
    }

    private func extractShellSessionId(html: String): String {
        let marker = "document.getElementById('app'), \""
        match (html.indexOf(marker, 0)) {
            case Some(i) =>
                let from = i + marker.size
                match (html.indexOf("\"", from)) {
                    case Some(j) => html[from..j]
                    case None => ""
                }
            case None => ""
        }
    }
}
