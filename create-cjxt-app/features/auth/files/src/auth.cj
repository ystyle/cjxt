package {{packageName}}

import std.collection.HashMap

/**
 * 令牌校验钩子：框架在 WS 连接时拿 token 调它，返回会话上下文（None = 拒绝）。
 *
 * 示例实现接受任意非空令牌并把它当作用户标识；接入真实登录时改成校验签名/查库。
 */
public func validateToken(token: String): Option<HashMap<String, String>> {
    if (token.isEmpty()) { return None }
    let ctx = HashMap<String, String>()
    ctx["uid"] = token
    Some(ctx)
}
