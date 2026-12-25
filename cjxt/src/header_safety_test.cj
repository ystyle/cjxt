package cjxt

// 请求头分类的回归用例（报告 P2：凭据头不得进入 session.context["hdr.*"]）。

@Test
func testCredentialHeadersAreSensitive() {
    @Expect(isSensitiveRequestHeader("cookie"), true)
    @Expect(isSensitiveRequestHeader("authorization"), true)
    @Expect(isSensitiveRequestHeader("proxy-authorization"), true)
    @Expect(isSensitiveRequestHeader("x-api-key"), true)
}

@Test
func testNormalHeadersAreNotSensitive() {
    @Expect(isSensitiveRequestHeader("user-agent"), false)
    @Expect(isSensitiveRequestHeader("accept-language"), false)
    @Expect(isSensitiveRequestHeader("x-forwarded-for"), false)
}
