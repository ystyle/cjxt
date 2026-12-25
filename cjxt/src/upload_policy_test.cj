package cjxt

import std.unittest.*
import std.unittest.testmacro.*

// 上传呈现策略的回归用例（报告 5.9）。

@Test
func testHtmlAndSvgAreTextPreviewNotRendered() {
    @Expect(isPreviewableText("a.html"), true)
    @Expect(isPreviewableText("a.svg"), true)
    @Expect(isPreviewableText("a.md"), true)
    // 关键：预览类型必须回 text/plain，绝不能回 text/html
    let (ct, disp) = uploadContentPolicy("a.html", false)
    @Expect(ct.startsWith("text/plain"), true)
    @Expect(disp, "inline")
    let (ct2, disp2) = uploadContentPolicy("a.svg", false)
    @Expect(ct2.startsWith("text/plain"), true)
    @Expect(disp2, "inline")
}

@Test
func testBinaryGoesToDownload() {
    let (ct, disp) = uploadContentPolicy("a.png", false)
    @Expect(ct, "application/octet-stream")
    @Expect(disp, "attachment")
    let (ct2, disp2) = uploadContentPolicy("a.zip", false)
    @Expect(ct2, "application/octet-stream")
    @Expect(disp2, "attachment")
}

@Test
func testForceDownloadOverridesPreview() {
    let (ct, disp) = uploadContentPolicy("a.txt", true)
    @Expect(ct, "application/octet-stream")
    @Expect(disp, "attachment")
}

@Test
func testBaseNameStripsTraversal() {
    // 策略是「取最后一段」：穿越路径被剥成文件名，不会跑出目录
    match (uploadFileBaseName("../../etc/passwd")) {
        case Some(n) => @Expect(n, "passwd")
        case None => @Expect(false, true)
    }
    match (uploadFileBaseName("%2e%2e%2f%2e%2e%2fevil.txt")) {
        case Some(n) => @Expect(n, "evil.txt")
        case None => @Expect(false, true)
    }
    @Expect(uploadFileBaseName("..").isSome(), false)
    @Expect(uploadFileBaseName("").isSome(), false)
    match (uploadFileBaseName("01ABC-report.txt")) {
        case Some(n) => @Expect(n, "01ABC-report.txt")
        case None => @Expect(false, true)
    }
}

@Test
func testContentDispositionEncodesUtf8() {
    let h = contentDisposition("attachment", "报告 2026.pdf")
    @Expect(h.startsWith("attachment;"), true)
    @Expect(h.contains("filename*=UTF-8''"), true)
    @Expect(h.contains("%E6%8A%A5"), true)
}
