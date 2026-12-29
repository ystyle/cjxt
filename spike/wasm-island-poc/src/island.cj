package poc

import cjxt_shared.*
import std.convert.*
import std.io.ByteBuffer
import stdx.encoding.json.stream.JsonWriter

// Phase 2 PoC：本地 Counter + 服务端 call/result。
// - 状态用 cjxt_shared.Signal / Effect（验证 wasm 运行时）
// - DOM 用 typed @JS 绑定（cjxt_dom 用户侧 API 形态）
// - 事件走 JS host 的 handlerId 表，不跨 FFI 传闭包
// - 服务端调用走 hostCall → JS host WS call → islandOnCallResult 回调

var activeInstance: Int32 = 0
let count = Signal<Int64>(0)
let callResult = Signal<String>("")
var valueEl: Option<Element> = None
var resultEl: Option<Element> = None
var effect: Option<Effect> = None
var resultEffect: Option<Effect> = None
var nextRequestId: Int32 = 1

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

func nextId(): Int32 {
    let id = nextRequestId
    nextRequestId += 1
    id
}

func encodeStringArgs(v: String): String {
    let buf = ByteBuffer()
    let w = JsonWriter(buf)
    w.startArray()
    w.writeValue(v)
    w.endArray()
    w.flush()
    buf.flush()
    String.fromUtf8(buf.bytes())
}

func encodeIntArgs(a: Int64, b: Int64): String {
    let buf = ByteBuffer()
    let w = JsonWriter(buf)
    w.startArray()
    w.writeValue(a)
    w.writeValue(b)
    w.endArray()
    w.flush()
    buf.flush()
    String.fromUtf8(buf.bytes())
}

func encodeIntArg(a: Int64): String {
    let buf = ByteBuffer()
    let w = JsonWriter(buf)
    w.startArray()
    w.writeValue(a)
    w.endArray()
    w.flush()
    buf.flush()
    String.fromUtf8(buf.bytes())
}

func callGreet(name: String): Unit {
    let id = nextId()
    hostCall(activeInstance, id, "demo.greet", encodeStringArgs(name))
    hostLog("hostCall id=" + id.toString() + " method=demo.greet")
}

func callAdd(a: Int64, b: Int64): Unit {
    let id = nextId()
    hostCall(activeInstance, id, "demo.add", encodeIntArgs(a, b))
    hostLog("hostCall id=" + id.toString() + " method=demo.add")
}

func callForbidden(): Unit {
    let id = nextId()
    hostCall(activeInstance, id, "demo.forbidden", "[]")
    hostLog("hostCall id=" + id.toString() + " method=demo.forbidden")
}

func callSlow(ms: Int64): Unit {
    let id = nextId()
    hostCall(activeInstance, id, "demo.slow", encodeIntArg(ms))
    hostLog("hostCall id=" + id.toString() + " method=demo.slow")
}

@JSExport
public func islandInit(instanceId: Int32, containerId: String, propsJson: String): Unit {
    activeInstance = instanceId
    nextRequestId = 1
    callResult.set("")
    let root = match (getDocument().querySelector("#" + containerId)) {
        case Some(el) => el
        case None => return
    }
    let title = getDocument().createElement("h3")
    title.textContent = "cjxt wasm island PoC (Phase 2)"
    let value = getDocument().createElement("div")
    value.id = "island-count"
    value.className = "island-count"
    let btn = getDocument().createElement("button")
    btn.id = "island-inc"
    btn.textContent = "+1"
    let btnGreet = getDocument().createElement("button")
    btnGreet.id = "island-greet"
    btnGreet.textContent = "call demo.greet"
    let btnAdd = getDocument().createElement("button")
    btnAdd.id = "island-add"
    btnAdd.textContent = "call demo.add"
    let btnForbidden = getDocument().createElement("button")
    btnForbidden.id = "island-forbidden"
    btnForbidden.textContent = "call demo.forbidden"
    let btnSlow = getDocument().createElement("button")
    btnSlow.id = "island-slow"
    btnSlow.textContent = "call demo.slow"
    let result = getDocument().createElement("div")
    result.id = "island-call-result"
    result.className = "island-result"
    let _ = root.appendChild(title)
    let _ = root.appendChild(value)
    let _ = root.appendChild(btn)
    let _ = root.appendChild(btnGreet)
    let _ = root.appendChild(btnAdd)
    let _ = root.appendChild(btnForbidden)
    let _ = root.appendChild(btnSlow)
    let _ = root.appendChild(result)
    valueEl = Some(value)
    resultEl = Some(result)
    hostListen(activeInstance, btn, "click", 1)
    hostListen(activeInstance, btnGreet, "click", 2)
    hostListen(activeInstance, btnAdd, "click", 3)
    hostListen(activeInstance, btnForbidden, "click", 4)
    hostListen(activeInstance, btnSlow, "click", 5)
    count.set(parseCount(propsJson))
    // Effect 订阅 count，自动把值写回 DOM（验证 wasm 上 Signal/Effect 运行时）
    effect = Some(Effect({ =>
        match (valueEl) {
            case Some(el) => el.textContent = count.get().toString()
            case None => ()
        }
    }))
    resultEffect = Some(Effect({ =>
        match (resultEl) {
            case Some(el) => el.textContent = callResult.get()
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
    } else if (handlerId == 2) {
        callGreet("world")
    } else if (handlerId == 3) {
        callAdd(2, 3)
    } else if (handlerId == 4) {
        callForbidden()
    } else if (handlerId == 5) {
        callSlow(2000)
    }
    0
}

// JS host 收到 WS result 帧后回调；payloadJson 成功时是 value 的 JSON 文本，
// 失败时是 error 对象 JSON 文本。
@JSExport
public func islandOnCallResult(instanceId: Int32, requestId: Int32, ok: Bool, payloadJson: String): Unit {
    if (instanceId != activeInstance) { return }
    let status = if (ok) { "ok" } else { "error" }
    let text = "id=" + requestId.toString() + " " + status + " " + payloadJson
    callResult.set(text)
    hostLog("islandOnCallResult " + text)
}

@JSExport
public func islandDestroy(instanceId: Int32): Unit {
    if (instanceId != activeInstance) { return }
    match (effect) {
        case Some(e) => e.dispose()
        case None => ()
    }
    match (resultEffect) {
        case Some(e) => e.dispose()
        case None => ()
    }
    effect = None
    resultEffect = None
    valueEl = None
    resultEl = None
    callResult.set("")
    activeInstance = 0
    hostLog("islandDestroy id=" + instanceId.toString())
}
