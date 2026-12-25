package cjxt

import markit.*
import markit.bundles.*

// ============ Markdown 渲染（markit 解析 → HTML 字符串） ============

// 服务端把 markdown 文本渲染为 HTML 片段（供 Markdown 组件 innerHTML 输出）
// 用 GFM bundle：支持表格、任务列表、删除线、自动链接等扩展
/// Markdown → **安全** HTML（默认入口）。
///
/// 输出前过白名单清洗：markit 按 CommonMark 语义会把原始 HTML 原样输出，
/// 而前端对 `innerhtml` 属性直接赋值 —— 用户可控内容（如包 README）
/// 必须走这里，否则等于给发布者一个同源脚本执行点。
public func renderMarkdown(text: String): String {
    sanitizeHtml(renderMarkdownRaw(text))
}

/// Markdown → **原始** HTML（不清洗）。
///
/// 只用于内容本身受信的场景（内置文档、服务端常量）。名字带 Raw 是刻意的：
/// 调用点必须能说清「这段 HTML 为什么可信」，用户输入一律用 renderMarkdown。
public func renderMarkdownRaw(text: String): String {
    if (text == "") { return "" }
    let parser = Markit().use(GFMBundle())
    let result = parser.parse(text)
    if (result.hasErrors()) {
        // 解析失败回退为转义纯文本，保证内容可见
        escapeHtmlText(text)
    } else {
        result.document.toHtml()
    }
}

// 将 HTML 特殊字符转义（回退用）
public func escapeHtmlText(text: String): String {
    var out = ""
    for (ch in text) {
        match (ch) {
            case '<' => out = "${out}&lt;"
            case '>' => out = "${out}&gt;"
            case '&' => out = "${out}&amp;"
            case '"' => out = "${out}&quot;"
            case _ => out = "${out}${ch}"
        }
    }
    out
}
