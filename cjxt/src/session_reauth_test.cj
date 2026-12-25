package cjxt

import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*

// 会话接管的回归用例（报告 5.3）：
// 恢复会话必须有凭据 —— 没有令牌/令牌无效时必须撤销上一次写入的身份，
// 否则任何拿到 sessionId 的连接都会继承前一个用户的 uid/isAdmin。

@Test
public class SessionReauthUnitTest {

    @TestCase
    public func testRevokeClearsIdentityKeepsHeaders(): Unit {
        let s = Session("sid_x", div([]), div([]))
        s.context["uid"] = "1"
        s.context["isAdmin"] = "1"
        s.context["token"] = "t"
        s.context["hdr.user-agent"] = "UA"
        let app = App()
        @Expect(app.revokeRestoredContext(s), true)
        @Expect(s.context.contains("uid"), false)
        @Expect(s.context.contains("isAdmin"), false)
        @Expect(s.context.contains("token"), false)
        // 请求头是页面渲染要用的，不属身份，撤销时必须保留
        @Expect(s.context.contains("hdr.user-agent"), true)
        // 没有可撤销的东西时返回 false：调用方据此跳过重渲
        @Expect(app.revokeRestoredContext(s), false)
    }

    @TestCase
    public func testMaskSessionId(): Unit {
        @Expect(maskSessionId("0123456789abcdef"), "01234567…")
        @Expect(maskSessionId("short"), "short")
    }
}
