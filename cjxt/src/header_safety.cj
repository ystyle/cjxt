package cjxt

// ============ 请求头分类：哪些不能进 session.context ============
//
// servePage 会把请求头拷进 session.context["hdr.*"] 供页面判断 UA 等。
// 但 Cookie / Authorization 是**凭据**：context 会流经守卫、页面渲染与日志，
// 把它当普通头存进去，等于给下游一个「顺手序列化就泄密」的坑（报告 P2）。

/// 是否属于凭据类请求头（大小写不敏感，调用方传小写）。
public func isSensitiveRequestHeader(lowerName: String): Bool {
    match (lowerName) {
        case "cookie" => true
        case "authorization" => true
        case "proxy-authorization" => true
        case "x-api-key" => true
        case "x-auth-token" => true
        case "x-csrf-token" => true
        case _ => false
    }
}
