package cjxt

import std.fs.{Directory, File, OpenMode}
import std.io.StringReader
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*
import stdx.net.http.{ClientBuilder, HttpRequestBuilder, HttpResponse}

func headerOf(resp: HttpResponse, name: String): String {
    for ((k, vs) in resp.headers) {
        if (k.toAsciiLower() == name) {
            for (v in vs) {
                return v
            }
        }
    }
    ""
}

/**
 * 上传目录的呈现策略（报告 5.9）——真实 HTTP。
 *
 * 契约：上传的 HTML 只能以 text/plain 预览（源码），二进制一律 attachment 下载；
 * 两者都带 nosniff，预览额外带 CSP sandbox。绝不允许 text/html 或 image/svg+xml 内联。
 */
@Test
public class UploadServeE2ETest {
    static var port: UInt16 = 18175
    static let dir = "target/upload-e2e"

    @TestCase
    public func testUploadedHtmlIsPreviewedAsText(): Unit {
        // 目录可能已存在（同一用例重复跑）：存在就复用
        try {
            Directory.create(dir, recursive: true)
        } catch (_: Exception) {
            ()
        }
        let f = File(dir + "/pwn.html", OpenMode.Write)
        f.write("<script>document.body.dataset.pwn='1'</script>".toArray())
        f.close()
        let t = File(dir + "/note.txt", OpenMode.Write)
        t.write("hello upload".toArray())
        t.close()

        RouteRegistry.global().register("/", { => div([text("upload-e2e")]) })
        let app = App().host("127.0.0.1").port(UploadServeE2ETest.port)
            .serveUpload("/uploads", dir, authorize: { _ => true })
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
        // 1) HTML：只能当文本预览，不能按 text/html 渲染
        let r1 = client.send(HttpRequestBuilder().get()
            .url("http://127.0.0.1:${UploadServeE2ETest.port}/uploads/pwn.html").build())
        @Expect(r1.status, 200u16)
        @Expect(headerOf(r1, "content-type").startsWith("text/plain"), true)
        @Expect(headerOf(r1, "content-type").contains("text/html"), false)
        @Expect(headerOf(r1, "content-disposition").startsWith("inline"), true)
        @Expect(headerOf(r1, "x-content-type-options"), "nosniff")
        @Expect(headerOf(r1, "content-security-policy").contains("sandbox"), true)
        let _ = StringReader(r1.body).readToEnd()

        // 2) 文本：同样 text/plain + inline
        let r2 = client.send(HttpRequestBuilder().get()
            .url("http://127.0.0.1:${UploadServeE2ETest.port}/uploads/note.txt").build())
        @Expect(headerOf(r2, "content-type").startsWith("text/plain"), true)
        @Expect(headerOf(r2, "content-disposition").startsWith("inline"), true)
        let _ = StringReader(r2.body).readToEnd()

        // 3) ?download=1 强制下载
        let r3 = client.send(HttpRequestBuilder().get()
            .url("http://127.0.0.1:${UploadServeE2ETest.port}/uploads/note.txt?download=1").build())
        @Expect(headerOf(r3, "content-type"), "application/octet-stream")
        @Expect(headerOf(r3, "content-disposition").startsWith("attachment"), true)
        let _ = StringReader(r3.body).readToEnd()

        // 4) 穿越路径剥成文件名后找不到文件 → 404
        let r4 = client.send(HttpRequestBuilder().get()
            .url("http://127.0.0.1:${UploadServeE2ETest.port}/uploads/../../etc/passwd").build())
        @Expect(r4.status, 404u16)
        let _ = StringReader(r4.body).readToEnd()

        client.close()
        app.stop()
    }

    /// authorize 默认拒绝：不传钩子时，上传与预览都必须 403
    @TestCase
    public func testDefaultDeniesUploadAndPreview(): Unit {
        RouteRegistry.global().register("/", { => div([text("upload-deny")]) })
        let app = App().host("127.0.0.1").port(UploadServeE2ETest.port + 1)
            .serveUpload("/uploads", dir)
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
        let base = "http://127.0.0.1:${UploadServeE2ETest.port + 1}/uploads"
        let client = ClientBuilder().build()
        let r1 = client.send(HttpRequestBuilder().post().url(base)
            .header("Content-Type", "application/json")
            .body("{\"name\":\"a.txt\",\"data\":\"aGk=\"}").build())
        @Expect(r1.status, 403u16)
        let _ = StringReader(r1.body).readToEnd()
        let r2 = client.send(HttpRequestBuilder().get().url(base + "/note.txt").build())
        @Expect(r2.status, 403u16)
        let _ = StringReader(r2.body).readToEnd()
        client.close()
        app.stop()
    }
}
