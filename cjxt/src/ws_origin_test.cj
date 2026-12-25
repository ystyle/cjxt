package cjxt

// WS Origin 校验的回归用例（报告 5.4）。
// 契约：默认同源；显式白名单按整串匹配；无 Origin 的非浏览器客户端放行。

@Test
func testOriginHostParsing() {
    @Expect(originHost("http://a.b:8080"), "a.b:8080")
    @Expect(originHost("https://a.b"), "a.b")
    @Expect(originHost("http://a.b/x/y"), "a.b")
    @Expect(originHost("null"), "null")
}

@Test
func testSameOriginAllowedByDefault() {
    @Expect(wsOriginAllowed("http://a.b:8080", "a.b:8080", []), true)
    @Expect(wsOriginAllowed("https://a.b", "a.b", []), true)
}

@Test
func testCrossOriginRejectedByDefault() {
    @Expect(wsOriginAllowed("http://evil.test", "a.b:8080", []), false)
    @Expect(wsOriginAllowed("null", "a.b:8080", []), false)
    @Expect(wsOriginAllowed("http://a.b:8080", "", []), false)
}

@Test
func testExplicitWhitelist() {
    @Expect(wsOriginAllowed("http://evil.test", "a.b", ["http://evil.test"]), true)
    @Expect(wsOriginAllowed("http://other.test", "a.b", ["http://evil.test"]), false)
    @Expect(wsOriginAllowed("http://other.test", "a.b", ["*"]), true)
}

@Test
func testNonBrowserClientWithoutOriginAllowed() {
    @Expect(wsOriginAllowed("", "a.b", []), true)
}
