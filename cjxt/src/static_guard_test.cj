package cjxt

// 静态文件路径穿越的回归用例。
// 背景：`/css/%2e%2e/%2e%2e/%2e%2e/etc/passwd` 实测返回 200（报告 5.2）。

@Test
func testPlainDotDotRejected() {
    @Expect(staticPathUnsafe("/css/../data/cjreg.toml"), true)
}

@Test
func testEncodedDotDotRejected() {
    @Expect(staticPathUnsafe("/css/%2e%2e/%2e%2e/%2e%2e/etc/passwd"), true)
}

@Test
func testDoubleEncodedDotDotRejected() {
    @Expect(staticPathUnsafe("/css/%252e%252e/etc/passwd"), true)
}

@Test
func testEncodedSlashRejected() {
    @Expect(staticPathUnsafe("/css/..%2f..%2fetc%2fpasswd"), true)
}

@Test
func testBackslashVariantRejected() {
    @Expect(staticPathUnsafe("/css/..\\..\\etc"), true)
}

@Test
func testNormalPathsAllowed() {
    @Expect(staticPathUnsafe("/css/bundle.css"), false)
    @Expect(staticPathUnsafe("/css/element-plus.css"), false)
    @Expect(staticPathUnsafe("/assets/a..b/logo.png"), false)
    @Expect(staticPathUnsafe("/"), false)
}

@Test
func testEncodedNormalPathAllowed() {
    @Expect(staticPathUnsafe("/css/a%20b.css"), false)
}
