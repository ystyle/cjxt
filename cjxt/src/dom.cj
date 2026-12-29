package cjxt

import std.collection.{ArrayList, HashMap}
import std.convert.*
import std.io.{ByteBuffer, SeekPosition}
import stdx.encoding.json.stream.*

// ============ 回调式 DOM 事务（服务端实现） ============
// 协议结构 / DomApi 接口 / DomSeq 在 cjxt_shared；这里保留持有 App/Session/sink
// 的真实实现，以及只服务于服务端树遍历的辅助函数。

public class DomApiImpl <: DomApi {
    let app: App
    let sink: PageSink
    let session: Session

    public init(app: App, sink: PageSink, session: Session) {
        this.app = app
        this.sink = sink
        this.session = session
    }

    public func command(cmds: Array<DomCommand>): Unit {
        let resolved = ArrayList<DomCommand>()
        for (c in cmds) {
            let p = this.resolveRef(c)
            if (p != "") { resolved.add(c.resolved(p)) }
        }
        sinkSendJson(this.sink, DomCommandMsg("", resolved.toArray(), false))
    }

    public func query(refName: String, property: String, k: (HashMap<String, String>) -> PatchResult): Bool {
        let p = this.resolveRef(domGetProperty(refName, property, "r1"))
        if (p == "") { return false }
        let txId = nextDomTxId()
        this.session.pendingTx.add(txId, k)
        let cmd = domGetProperty(refName, property, "r1").resolved(p)
        sinkSendJson(this.sink, DomCommandMsg(txId, [cmd], true))
        true
    }

    public func queryAs<T>(refName: String, property: String, k: (T) -> PatchResult): Bool where T <: JsonDeserializable<T> {
        let p = this.resolveRef(domGetProperty(refName, property, "r1"))
        if (p == "") { return false }
        let txId = nextDomTxId()
        let wrapped: (HashMap<String, String>) -> PatchResult = { results =>
            let v = domParseResult<T>(results, "r1")
            k(v)
        }
        this.session.pendingTx.add(txId, wrapped)
        let cmd = domGetProperty(refName, property, "r1").resolved(p)
        sinkSendJson(this.sink, DomCommandMsg(txId, [cmd], true))
        true
    }

    public func queryInt64(refName: String, property: String, k: (Int64) -> PatchResult): Bool {
        let p = this.resolveRef(domGetProperty(refName, property, "r1"))
        if (p == "") { return false }
        let txId = nextDomTxId()
        let wrapped: (HashMap<String, String>) -> PatchResult = { results =>
            let raw = match (results.get("r1")) { case Some(v) => v case None => "0" }
            let v = if (raw == "") { 0 } else { Int64.parse(raw, radix: 10) }
            k(v)
        }
        this.session.pendingTx.add(txId, wrapped)
        let cmd = domGetProperty(refName, property, "r1").resolved(p)
        sinkSendJson(this.sink, DomCommandMsg(txId, [cmd], true))
        true
    }

    public func seq(): DomSeq {
        DomSeq(this)
    }

    public func timeout(ms: Int64, onTimeout: () -> PatchResult): Unit {
        let txId = nextDomTxId()
        let wrapped: (HashMap<String, String>) -> PatchResult = { _ => onTimeout() }
        this.session.pendingTx.add(txId, wrapped)
        let app = this.app
        let session = this.session
        spawn {
            sleep(Duration.millisecond * ms)
            let _ = app.dispatchDomTimeout(session, txId)
        }
    }

    public func cancel(onCancel: () -> PatchResult): Unit {
        let txId = nextDomTxId()
        let wrapped: (HashMap<String, String>) -> PatchResult = { _ => onCancel() }
        this.session.pendingTx.add(txId, wrapped)
        let _ = this.app.dispatchDomTimeout(this.session, txId)
    }

    private func resolveRef(c: DomCommand): String {
        if (c.refName != "") {
            match (this.session.refPaths.get(c.refName)) {
                case Some(p) => p
                case None => ""
            }
        } else {
            c.path
        }
    }
}

func domParseResult<T>(results: HashMap<String, String>, key: String): T where T <: JsonDeserializable<T> {
    let raw = match (results.get(key)) { case Some(v) => v case None => "" }
    let buf = ByteBuffer()
    let w = JsonWriter(buf)
    w.writeValue(raw)
    w.flush()
    buf.flush()
    buf.seek(SeekPosition.Begin(0))
    let reader = JsonReader(buf)
    reader.readValue<T>()
}

func collectRefsFromTree(node: IComponent, path: String, map: HashMap<String, String>): Unit {
    match (node) {
        case v: VNode =>
            match (v._attrs) {
                case Some(a) =>
                    match (a.get("data-ref")) {
                        case Some(name) => if (name != "") { map.add(name, path) }
                        case None => ()
                    }
                case None => ()
            }
            var i = 0
            for (c in v._children) {
                let childPath = if (path == "") { "children/${i}" } else { "${path}/children/${i}" }
                collectRefsFromTree(c, childPath, map)
                i += 1
            }
        case isl: IslandNode =>
            if (isl._refName != "") { map.add(isl._refName, path) }
        case _ => ()
    }
}
