package cjxt

import std.collection.{ArrayList, HashMap}

// ============ HTML 白名单清洗（Markdown / 富文本输出用） ============
//
// 为什么需要：markit 的 toHtml() 会把原始 HTML 原样输出（CommonMark 语义），
// 而 cjxt 前端对 innerhtml 属性直接 el.innerHTML = ...。两者叠加意味着
// 「任何能写 Markdown 的人都能在同源页面执行脚本」（README XSS 链，见安全测试报告 5.1）。
//
// 策略是**默认安全**：renderMarkdown 输出前过一遍白名单清洗；
// 需要渲染受信 HTML 的调用方走 renderMarkdownRaw。
//
// 不是通用 sanitizer：只覆盖 markit 会产出的标签与属性集合，
// 危险容器（script/style/iframe/...）连内容一起丢弃。

/// 允许保留的标签（小写）
let ALLOWED_TAGS: HashMap<String, Bool> = buildAllowedTags()

func buildAllowedTags(): HashMap<String, Bool> {
    let m = HashMap<String, Bool>()
    let tags = [
        "a", "p", "br", "hr", "strong", "em", "b", "i", "u", "s", "del", "code", "pre",
        "blockquote", "ul", "ol", "li", "h1", "h2", "h3", "h4", "h5", "h6",
        "table", "thead", "tbody", "tfoot", "tr", "td", "th", "img", "input",
        "span", "div", "details", "summary", "sup", "sub", "kbd", "mark", "abbr",
        "cite", "dl", "dt", "dd", "caption", "colgroup", "col",
    ]
    for (t in tags) {
        m[t] = true
    }
    m
}

/// 允许保留的属性（事件属性 on* 一律不在其中）
let ALLOWED_ATTRS: HashMap<String, Bool> = buildAllowedAttrs()

func buildAllowedAttrs(): HashMap<String, Bool> {
    let m = HashMap<String, Bool>()
    let attrs = [
        "href", "src", "alt", "title", "class", "id", "colspan", "rowspan",
        "align", "width", "height", "target", "rel", "open", "start", "datetime",
        "lang", "dir", "type", "checked", "disabled", "scope",
    ]
    for (a in attrs) {
        m[a] = true
    }
    m
}

/// 危险容器：标签与内容一起丢弃（不是只丢标签）
let DANGEROUS_CONTAINERS: HashMap<String, Bool> = buildDangerous()

func buildDangerous(): HashMap<String, Bool> {
    let m = HashMap<String, Bool>()
    for (t in ["script", "style", "iframe", "object", "embed", "template", "noscript", "svg", "math", "form", "textarea", "title"]) {
        m[t] = true
    }
    m
}

let VOID_TAGS: HashMap<String, Bool> = buildVoidTags()

func buildVoidTags(): HashMap<String, Bool> {
    let m = HashMap<String, Bool>()
    for (t in ["br", "hr", "img", "input", "col"]) {
        m[t] = true
    }
    m
}

class HtmlAttr {
    let name: String
    let value: String
    let hasValue: Bool

    init(name: String, value: String, hasValue: Bool) {
        this.name = name
        this.value = value
        this.hasValue = hasValue
    }
}

class HtmlTag {
    let name: String
    let closing: Bool
    let selfClosing: Bool
    let attrs: ArrayList<HtmlAttr>
    let end: Int64

    init(name: String, closing: Bool, selfClosing: Bool, attrs: ArrayList<HtmlAttr>, end: Int64) {
        this.name = name
        this.closing = closing
        this.selfClosing = selfClosing
        this.attrs = attrs
        this.end = end
    }
}

func isAsciiNameByte(b: UInt8): Bool {
    (b >= 97 && b <= 122) || (b >= 65 && b <= 90) || (b >= 48 && b <= 57) || b == 45 || b == 95 || b == 58
}

func isSpaceByte(b: UInt8): Bool {
    b == 32 || b == 9 || b == 10 || b == 13 || b == 12
}

func lowerByte(b: UInt8): UInt8 {
    if (b >= 65 && b <= 90) { b + 32 } else { b }
}

func bytesToLower(b: Array<UInt8>, from: Int64, to: Int64): String {
    let buf = Array<UInt8>(to - from, repeat: 0)
    var i = from
    var k: Int64 = 0
    while (i < to) {
        buf[k] = lowerByte(b[i])
        i += 1
        k += 1
    }
    String.fromUtf8(buf)
}

func sliceUtf8(b: Array<UInt8>, from: Int64, to: Int64): String {
    if (to <= from) { return "" }
    String.fromUtf8(b[from..to])
}

/// 解析从 '<' 开始的标签；不是合法标签返回 None
func parseHtmlTag(b: Array<UInt8>, start: Int64): Option<HtmlTag> {
    var j = start + 1
    if (j >= b.size) { return None }
    var closing = false
    if (b[j] == 47) {
        closing = true
        j += 1
    }
    let nameStart = j
    while (j < b.size && isAsciiNameByte(b[j])) {
        j += 1
    }
    if (j == nameStart) { return None }
    let name = bytesToLower(b, nameStart, j)
    let attrs = ArrayList<HtmlAttr>()
    var selfClosing = false
    var ended = false
    var end: Int64 = j
    while (j < b.size) {
        while (j < b.size && isSpaceByte(b[j])) {
            j += 1
        }
        if (j >= b.size) { break }
        if (b[j] == 62) {
            end = j + 1
            ended = true
            break
        }
        if (b[j] == 47) {
            if (j + 1 < b.size && b[j + 1] == 62) {
                selfClosing = true
                end = j + 2
                ended = true
                break
            }
            j += 1
            continue
        }
        let an = j
        while (j < b.size && isAsciiNameByte(b[j])) {
            j += 1
        }
        if (j == an) {
            j += 1
            continue
        }
        let attrName = bytesToLower(b, an, j)
        var k = j
        while (k < b.size && isSpaceByte(b[k])) {
            k += 1
        }
        var hasValue = false
        var value = ""
        if (k < b.size && b[k] == 61) {
            hasValue = true
            k += 1
            while (k < b.size && isSpaceByte(b[k])) {
                k += 1
            }
            if (k < b.size && (b[k] == 34 || b[k] == 39)) {
                let q = b[k]
                k += 1
                let vs = k
                while (k < b.size && b[k] != q) {
                    k += 1
                }
                value = sliceUtf8(b, vs, k)
                if (k < b.size) { k += 1 }
            } else {
                let vs = k
                while (k < b.size && !isSpaceByte(b[k]) && b[k] != 62) {
                    k += 1
                }
                value = sliceUtf8(b, vs, k)
            }
            j = k
        }
        attrs.add(HtmlAttr(attrName, value, hasValue))
    }
    if (!ended) { return None }
    Some(HtmlTag(name, closing, selfClosing, attrs, end))
}

/// URL 白名单：只放行相对路径、锚点与常见安全协议。
/// 挡住 javascript:/vbscript:/data: 以及插入控制字符的绕过写法。
public func isSafeUrl(raw: String): Bool {
    let buf = ArrayList<UInt8>()
    for (b in raw.toArray()) {
        if (b <= 32 || b == 127) { continue }
        buf.add(lowerByte(b))
    }
    let s = String.fromUtf8(buf.toArray())
    if (s.isEmpty()) { return false }
    if (s.startsWith("/") || s.startsWith("#") || s.startsWith("./") || s.startsWith("../")) { return true }
    if (s.startsWith("http://") || s.startsWith("https://") || s.startsWith("mailto:") || s.startsWith("tel:")) { return true }
    if (!s.contains(":")) { return true }
    false
}

func escapeAttr(v: String): String {
    // 按字节遍历：String 的 for-in 拿到的是 UInt8，逐字节 fromUtf8 会切坏多字节字符。
    let buf = ArrayList<UInt8>()
    for (b in v.toArray()) {
        if (b == 34) {
            for (x in "&quot;".toArray()) { buf.add(x) }
        } else if (b == 38) {
            for (x in "&amp;".toArray()) { buf.add(x) }
        } else if (b == 60) {
            for (x in "&lt;".toArray()) { buf.add(x) }
        } else if (b == 62) {
            for (x in "&gt;".toArray()) { buf.add(x) }
        } else {
            buf.add(b)
        }
    }
    String.fromUtf8(buf.toArray())
}

func renderSanitizedTag(t: HtmlTag): String {
    if (t.closing) {
        if (VOID_TAGS.contains(t.name)) { return "" }
        return "</" + t.name + ">"
    }
    var out = "<" + t.name
    for (a in t.attrs) {
        if (!ALLOWED_ATTRS.contains(a.name)) { continue }
        if (!a.hasValue) {
            out = out + " " + a.name
            continue
        }
        if ((a.name == "href" || a.name == "src") && !isSafeUrl(a.value)) { continue }
        out = out + " " + a.name + "=\"" + escapeAttr(a.value) + "\""
    }
    out + ">"
}

func skipDangerousContent(b: Array<UInt8>, from: Int64, name: String): Int64 {
    let needle = ("</" + name).toArray()
    var i = from
    while (i + needle.size <= b.size) {
        var k: Int64 = 0
        var hit = true
        while (k < needle.size) {
            if (lowerByte(b[i + k]) != lowerByte(needle[k])) {
                hit = false
                break
            }
            k += 1
        }
        if (hit) {
            var j = i + needle.size
            while (j < b.size && b[j] != 62) {
                j += 1
            }
            if (j < b.size) { return j + 1 }
            return j
        }
        i += 1
    }
    b.size
}

/// 把一段 HTML 清洗到安全子集：只保留白名单标签/属性，剥离脚本、事件属性、危险 URL。
public func sanitizeHtml(html: String): String {
    if (html.isEmpty()) { return "" }
    let b = html.toArray()
    var out = ""
    var i: Int64 = 0
    var textStart: Int64 = 0
    while (i < b.size) {
        if (b[i] != 60) {
            i += 1
            continue
        }
        if (i > textStart) {
            out = out + sliceUtf8(b, textStart, i)
        }
        if (i + 3 < b.size && b[i + 1] == 33 && b[i + 2] == 45 && b[i + 3] == 45) {
            var j = i + 4
            var done = false
            while (j + 2 < b.size) {
                if (b[j] == 45 && b[j + 1] == 45 && b[j + 2] == 62) {
                    j += 3
                    done = true
                    break
                }
                j += 1
            }
            i = if (done) { j } else { b.size }
            textStart = i
            continue
        }
        if (i + 1 < b.size && (b[i + 1] == 33 || b[i + 1] == 63)) {
            var j = i + 2
            while (j < b.size && b[j] != 62) {
                j += 1
            }
            i = if (j < b.size) { j + 1 } else { b.size }
            textStart = i
            continue
        }
        match (parseHtmlTag(b, i)) {
            case Some(t) =>
                i = t.end
                textStart = i
                if (!t.closing && DANGEROUS_CONTAINERS.contains(t.name)) {
                    i = skipDangerousContent(b, i, t.name)
                    textStart = i
                    continue
                }
                if (ALLOWED_TAGS.contains(t.name)) {
                    out = out + renderSanitizedTag(t)
                }
            case None =>
                out = out + "&lt;"
                i += 1
                textStart = i
        }
    }
    if (textStart < b.size) {
        out = out + sliceUtf8(b, textStart, b.size)
    }
    out
}
