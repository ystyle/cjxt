package cjxt

import std.collection.ArrayList

// ============ 上传文件的呈现策略 ============
//
// 安全测试 5.9：serveUpload 原来把上传目录用 serveStatic 原样托管 ——
// 匿名传一个 .html/.svg，就是应用同源的存储型 XSS。
//
// 策略：**上传目录永远不按文件自带的类型渲染**。
//   · 文本类：以 text/plain 内联，等于「源码预览」，HTML 源码也只会显示成字；
//   · 其它：application/octet-stream + attachment，直接下载。
// 两者都带 nosniff；文本预览再加 CSP sandbox，浏览器没有任何解释成页面的机会。

let PREVIEW_TEXT_EXTS: ArrayList<String> = buildPreviewExts()

func buildPreviewExts(): ArrayList<String> {
    let out = ArrayList<String>()
    for (e in [
        "txt", "md", "markdown", "log", "csv", "tsv", "json", "yaml", "yml", "toml",
        "ini", "conf", "cfg", "xml", "html", "htm", "svg", "js", "mjs", "css", "scss",
        "sh", "bash", "zsh", "py", "cj", "go", "rs", "java", "kt", "c", "h", "cpp", "hpp",
        "sql", "patch", "diff", "env", "properties", "gradle", "lock",
    ]) {
        out.add(e)
    }
    out
}

/// 取路径最后一段并做安全校验；不合法返回 None。
/// 先解码（最多 2 轮，挡 %2e%2e / 双重编码），再拒绝 ..、斜杠、NUL。
public func uploadFileBaseName(rawRel: String): Option<String> {
    var s = rawRel
    var round = 0
    while (round < 2) {
        let d = percentDecodeOnce(s)
        if (d == s) { break }
        s = d
        round += 1
    }
    if (s.isEmpty()) { return None }
    for (b in s.toArray()) {
        if (b == 0) { return None }
    }
    let norm = s.replace("\\", "/")
    let parts = norm.split("/")
    if (parts.size == 0) { return None }
    let name = parts[parts.size - 1]
    if (name.isEmpty() || name == "." || name == "..") { return None }
    Some(name)
}

func uploadExtOf(name: String): String {
    match (name.lastIndexOf(".")) {
        case Some(i) =>
            if (i < 0 || i + 1 >= name.size) { "" } else { name[i + 1..name.size].toAsciiLower() }
        case None => ""
    }
}

/// 是否按「源码预览」（text/plain 内联）呈现。
public func isPreviewableText(name: String): Bool {
    let ext = uploadExtOf(name)
    for (e in PREVIEW_TEXT_EXTS) {
        if (e == ext) { return true }
    }
    false
}

/// 返回 (Content-Type, disposition 值)。forceDownload 时一律走下载。
public func uploadContentPolicy(name: String, forceDownload: Bool): (String, String) {
    if (!forceDownload && isPreviewableText(name)) {
        return ("text/plain; charset=utf-8", "inline")
    }
    ("application/octet-stream", "attachment")
}

func asciiFallbackFileName(name: String): String {
    var out = ""
    for (b in name.toArray()) {
        if (b >= 32 && b < 127 && b != 34 && b != 92) {
            out = out + String.fromUtf8([b])
        } else {
            out = out + "_"
        }
    }
    if (out.isEmpty()) { "download" } else { out }
}

func rfc5987Encode(name: String): String {
    var out = ""
    for (b in name.toArray()) {
        let unreserved = (b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122) ||
            b == 45 || b == 46 || b == 95 || b == 126
        if (unreserved) {
            out = out + String.fromUtf8([b])
        } else {
            out = out + "%" + hex2(b)
        }
    }
    out
}

func hex2(b: UInt8): String {
    let digits = "0123456789ABCDEF"
    let hi = Int64(b) / 16
    let lo = Int64(b) % 16
    digits[hi..hi + 1] + digits[lo..lo + 1]
}

/// Content-Disposition 头：ASCII 回退 + RFC 5987 的 UTF-8 文件名。
public func contentDisposition(kind: String, name: String): String {
    kind + "; filename=\"" + asciiFallbackFileName(name) + "\"; filename*=UTF-8''" + rfc5987Encode(name)
}
