package poc

import cjxt_shared.*
import std.convert.*

// Phase 1 PoC：本地 Counter island。
// - 状态用 cjxt_shared.Signal / Effect（验证 wasm 运行时）
// - DOM 用 typed @JS 绑定（cjxt_dom 用户侧 API 形态）
// - 事件走 JS host 的 handlerId 表，不跨 FFI 传闭包

var activeInstance: Int32 = 0
let count = Signal<Int64>(0)
var valueEl: Option<Element> = None
var effect: Option<Effect> = None

func parseCount(propsJson: String): Int64 {
    let t = propsJson.trimAscii()
    var start = 0
    if (t.startsWith("{")) {
        let marker = "\"count\":"
        match (t.indexOf(marker)) {
            case Some(at) => start = at + marker.size
            case None => return 0
        }
    }
    let runes = t.toRuneArray()
    var digits = ""
    var i = start
    while (i < runes.size) {
        let c = UInt32(runes[i])
        if ((c >= 48 && c <= 57) || (c == 45 && digits.size == 0)) {
            digits = digits + String(runes[i])
            i += 1
        } else {
            break
        }
    }
    if (digits.size == 0) { return 0 }
    try {
        Int64.parse(digits, radix: 10)
    } catch (_: Exception) {
        0
    }
}

@JSExport
public func islandInit(instanceId: Int32, propsJson: String): Unit {
    activeInstance = instanceId
    let root = match (getDocument().querySelector("#island-root")) {
        case Some(el) => el
        case None => return
    }
    let title = getDocument().createElement("h3")
    title.textContent = "cjxt wasm island PoC"
    let value = getDocument().createElement("div")
    value.id = "island-count"
    value.className = "island-count"
    let btn = getDocument().createElement("button")
    btn.id = "island-inc"
    btn.textContent = "+1"
    let _ = root.appendChild(title)
    let _ = root.appendChild(value)
    let _ = root.appendChild(btn)
    valueEl = Some(value)
    hostListen(btn, "click", 1)
    count.set(parseCount(propsJson))
    // Effect 订阅 count，自动把值写回 DOM（验证 wasm 上 Signal/Effect 运行时）
    effect = Some(Effect({ =>
        match (valueEl) {
            case Some(el) => el.textContent = count.get().toString()
            case None => ()
        }
    }))
    hostLog("islandInit id=" + instanceId.toString() + " count=" + count.get().toString())
}

@JSExport
public func islandUpdate(instanceId: Int32, propsJson: String): Unit {
    if (instanceId != activeInstance) { return }
    count.set(parseCount(propsJson))
    hostLog("islandUpdate count=" + count.get().toString())
}

@JSExport
public func islandOnEvent(instanceId: Int32, handlerId: Int32, payloadJson: String): Int32 {
    if (instanceId != activeInstance) { return 0 }
    if (handlerId == 1) {
        count.update({ v => v + 1 })
        hostLog("island click payload=" + payloadJson)
    }
    0
}

@JSExport
public func islandDestroy(instanceId: Int32): Unit {
    if (instanceId != activeInstance) { return }
    match (effect) {
        case Some(e) => e.dispose()
        case None => ()
    }
    effect = None
    valueEl = None
    hostLog("islandDestroy id=" + instanceId.toString())
}
