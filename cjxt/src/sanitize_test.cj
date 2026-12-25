package cjxt

// HTML 白名单清洗的回归用例。
// 背景：markit 会原样输出原始 HTML，而前端对 innerhtml 直接赋值 ——
// 「包 README 里放 <img onerror> 就能读走管理员 token」。
// 这些用例钉住的是「默认入口 renderMarkdown 不再产出可执行 HTML」。

@Test
func testScriptTagDropped() {
    let html = sanitizeHtml("<p>a</p><script>alert(1)</script><p>b</p>")
    @Expect(html.contains("<script"), false)
    @Expect(html.contains("alert(1)"), false)
    @Expect(html.contains("<p>a</p>"), true)
    @Expect(html.contains("<p>b</p>"), true)
}

@Test
func testEventAttrStripped() {
    let html = sanitizeHtml("<img src=x onerror=\"document.body.dataset.x=1\">")
    @Expect(html.contains("onerror"), false)
    @Expect(html.contains("src=\"x\""), true)
    @Expect(html.contains("<img"), true)
}

@Test
func testJavascriptUrlDropped() {
    let html = sanitizeHtml("<a href=\"javascript:alert(1)\">x</a>")
    @Expect(html.contains("javascript"), false)
    @Expect(html.contains("<a>x</a>"), true)
}

@Test
func testObfuscatedJavascriptUrlDropped() {
    let html = sanitizeHtml("<a href=\"java\tscript:alert(1)\">x</a>")
    @Expect(html.contains("script:"), false)
}

@Test
func testDataSourceDropped() {
    let html = sanitizeHtml("<img src=\"data:text/html;base64,PHNjcmlwdD4=\">")
    @Expect(html.contains("data:"), false)
}

@Test
func testNormalMarkdownSurvives() {
    let html = renderMarkdown("**bold** and [link](https://example.com) and `code`")
    @Expect(html.contains("<strong>bold</strong>"), true)
    @Expect(html.contains("href=\"https://example.com\""), true)
    @Expect(html.contains("<code>code</code>"), true)
}

@Test
func testTableSurvives() {
    let html = renderMarkdown("| a | b |\n|---|---|\n| 1 | 2 |")
    @Expect(html.contains("<table>"), true)
    @Expect(html.contains("<td>1</td>"), true)
}

@Test
func testMarkdownXssPayloadNeutralized() {
    // 报告 5.1 的实际 payload
    let payload = "<img src=x onerror=\"document.body.setAttribute('data-leak',localStorage.getItem('cjxt_token'))\">"
    let html = renderMarkdown(payload)
    @Expect(html.contains("onerror"), false)
    @Expect(html.contains("localStorage"), false)
}

@Test
func testSafeUrlRules() {
    @Expect(isSafeUrl("https://example.com/a"), true)
    @Expect(isSafeUrl("/css/x.css"), true)
    @Expect(isSafeUrl("../x"), true)
    @Expect(isSafeUrl("#anchor"), true)
    @Expect(isSafeUrl("javascript:alert(1)"), false)
    @Expect(isSafeUrl("JaVaScRiPt:alert(1)"), false)
    @Expect(isSafeUrl("data:text/html,x"), false)
    @Expect(isSafeUrl("vbscript:x"), false)
}
