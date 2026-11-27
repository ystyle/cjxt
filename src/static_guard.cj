package cjxt

import std.collection.ArrayList

// ============ 静态文件路径安全检查 ============
//
// 实测（安全测试报告 5.2）：裸 `../` 会被下游 FileServer 的 ".." 检查挡住，
// 但 **百分号编码** 的 `%2e%2e` 能穿过这层检查并在打开文件时被解码成上级目录，
// 于是 `GET /css/%2e%2e/%2e%2e/%2e%2e/etc/passwd` 返回 200。
//
// 这里做的是「解码到稳定形态再逐段判断」：最多解 3 轮（覆盖双重编码），
// 任何一段等于 ".." 就拒绝。放在框架侧是纵深防御 —— 不赌下游哪天修。

/// 路径是否危险（解码后含 .. 段 / NUL 字节）。
public func staticPathUnsafe(rawPath: String): Bool {
    var s = rawPath
    var round = 0
    while (round < 3) {
        let d = percentDecodeOnce(s)
        if (d == s) {
            break
        }
        s = d
        round += 1
    }
    for (b in s.toArray()) {
        if (b == 0) {
            return true
        }
    }
    let normalized = s.replace("\\", "/")
    for (seg in normalized.split("/")) {
        if (seg == "..") {
            return true
        }
    }
    false
}

func hexDigit(b: UInt8): Int64 {
    if (b >= 48 && b <= 57) {
        return Int64(b - 48)
    }
    if (b >= 97 && b <= 102) {
        return Int64(b - 97) + 10
    }
    if (b >= 65 && b <= 70) {
        return Int64(b - 65) + 10
    }
    -1
}

/// 百分号解码一轮；非合法转义原样保留。
func percentDecodeOnce(s: String): String {
    let b = s.toArray()
    let out = ArrayList<UInt8>()
    var i: Int64 = 0
    while (i < b.size) {
        if (b[i] == 37 && i + 2 < b.size) {
            let h = hexDigit(b[i + 1])
            let l = hexDigit(b[i + 2])
            if (h >= 0 && l >= 0) {
                out.add(UInt8(h * 16 + l))
                i += 3
                continue
            }
        }
        out.add(b[i])
        i += 1
    }
    String.fromUtf8(out.toArray())
}
