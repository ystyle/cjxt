package cjxt

import std.collection.HashMap
import std.io.StringReader
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*
import stdx.net.http.{ClientBuilder, HttpRequestBuilder}

/**
 * 凭据头不得进入会话上下文（报告 P2）。
 *
 * 真 HTTP 请求带 Cookie / Authorization / User-Agent，然后看会话 context：
 * `hdr.cookie` / `hdr.authorization` 必须不存在，普通头（UA）必须保留。
 */
@Test
public class HeaderSafetyE2ETest {
    static var port: UInt16 = 18171

    @TestCase
    public func testCredentialHeadersNotCopiedIntoContext(): Unit {
        RouteRegistry.global().register("/", { => div([text("hdr-probe")]) })
        let app = App().host("127.0.0.1").port(HeaderSafetyE2ETest.port)
        let err = Box<Option<Exception>>(None)
        spawn {
            try {
                app.serve()
            } catch (e: Exception) {
                err.value = Some(e)
            }
        }
        sleep(Duration.millisecond * 300)
        match (err.value) {
            case Some(_) =>
                @Expect(false, true)
                return
            case None => ()
        }

        let client = ClientBuilder().build()
        let b = HttpRequestBuilder().get().url("http://127.0.0.1:${HeaderSafetyE2ETest.port}/")
            .header("Cookie", "sid=victim-session")
            .header("Authorization", "Bearer secret-token")
            .header("User-Agent", "hdr-probe-agent")
        let resp = client.send(b.build())
        let html = StringReader(resp.body).readToEnd()
        client.close()

        let sid = extractSid(html)
        @Expect(sid != "", true)
        match (app.sessions.get(sid)) {
            case Some(session) =>
                @Expect(session.context.contains("hdr.cookie"), false)
                @Expect(session.context.contains("hdr.authorization"), false)
                @Expect(session.context.contains("hdr.user-agent"), true)
            case None =>
                @Expect(false, true)
        }
        app.stop()
    }

    private func extractSid(html: String): String {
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
