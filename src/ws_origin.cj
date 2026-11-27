package cjxt

// ============ WebSocket 握手的 Origin 校验 ============
//
// stdx 的 upgrade 不限制 Origin，运行时自己会打 WARN：
//   "No origin restrictions configured. This enables Cross-Site WebSocket Hijacking (CSWSH)"
// cjxt 的 sessionId 目前在 HTML 里（不在 cookie），经典 CSWSH 打不进来；
// 但只要下游把 sid 放进 cookie/URL，缺了这层就是现成的洞 —— 所以默认收紧到同源。

/// 从 Origin 取 host[:port]：`http://a.b:8080` → `a.b:8080`；无法解析返回空串。
public func originHost(origin: String): String {
    var s = origin
    match (s.indexOf("://", 0)) {
        case Some(i) => s = s[i + 3..s.size]
        case None => ()
    }
    match (s.indexOf("/", 0)) {
        case Some(i) => s = s[0..i]
        case None => ()
    }
    s
}

/// 是否允许这次握手。
///
/// - `allow` 为空：只允许同源（Origin 的 host[:port] == 请求 Host）。
/// - `allow` 含 "*"：全放行（仅测试/内网）。
/// - `origin` 为空：非浏览器客户端（curl/CLI/探针）不会带 Origin —— 放行，
///   因为它本来就可以伪造任意头，拦它没有安全收益，只会误伤工具链。
public func wsOriginAllowed(origin: String, host: String, allow: Array<String>): Bool {
    if (origin.isEmpty()) {
        return true
    }
    if (allow.size > 0) {
        for (a in allow) {
            if (a == "*" || a == origin) {
                return true
            }
        }
        return false
    }
    if (host.isEmpty()) {
        return false
    }
    originHost(origin) == host
}
