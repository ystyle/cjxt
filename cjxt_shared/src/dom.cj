package cjxt_shared

import std.collection.{ArrayList, HashMap}
import stdx.encoding.json.stream.{JsonWriter, JsonSerializable, JsonDeserializable}

// ============ 回调式 DOM 事务（协议侧） ============
// 共享层只保留消息类型 / DomApi 接口 / 顺序步骤状态机；
// 真正的发送、续体注册、超时调度由 cjxt 的 DomApiImpl 实现。

let _domTxCounter = [0]

public func nextDomTxId(): String {
    _domTxCounter[0] += 1
    "dom_${_domTxCounter[0]}"
}

public struct DomCommand <: JsonSerializable {
    public let cmd: String
    public let refName: String
    public let path: String
    public let property: String
    public let value: String
    public let resultKey: String

    public init(cmd: String, refName: String, path: String, property: String, value: String, resultKey: String) {
        this.cmd = cmd
        this.refName = refName
        this.path = path
        this.property = property
        this.value = value
        this.resultKey = resultKey
    }

    public func resolved(path: String): DomCommand {
        DomCommand(this.cmd, this.refName, path, this.property, this.value, this.resultKey)
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("cmd").writeValue(this.cmd)
        w.writeName("refName").writeValue(this.refName)
        w.writeName("path").writeValue(this.path)
        w.writeName("property").writeValue(this.property)
        w.writeName("value").writeValue(this.value)
        w.writeName("resultKey").writeValue(this.resultKey)
        w.endObject()
    }
}

public func domFocus(refName: String): DomCommand {
    DomCommand("focus", refName, "", "", "", "")
}

public func domScrollIntoView(refName: String, behavior: String): DomCommand {
    DomCommand("scrollIntoView", refName, "", "", behavior, "")
}

public func domSetProperty(refName: String, property: String, value: String): DomCommand {
    DomCommand("setProperty", refName, "", property, value, "")
}

public func domGetProperty(refName: String, property: String, resultKey: String): DomCommand {
    DomCommand("getProperty", refName, "", property, "", resultKey)
}

public struct DomCommandMsg <: JsonSerializable {
    let txId: String
    let commands: Array<DomCommand>
    let needResult: Bool

    public init(txId: String, commands: Array<DomCommand>, needResult: Bool) {
        this.txId = txId
        this.commands = commands
        this.needResult = needResult
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("dom_command")
        w.writeName("txId").writeValue(this.txId)
        w.writeName("commands").writeValue(this.commands)
        w.writeName("needResult").writeValue(this.needResult)
        w.endObject()
    }
}

// 服务端 DOM 能力接口：cjxt 的 DomApiImpl 提供真实实现（持有 App/Session/sink）
public interface DomApi {
    func command(cmds: Array<DomCommand>): Unit
    func query(refName: String, property: String, k: (HashMap<String, String>) -> PatchResult): Bool
    func queryAs<T>(refName: String, property: String, k: (T) -> PatchResult): Bool where T <: JsonDeserializable<T>
    func queryInt64(refName: String, property: String, k: (Int64) -> PatchResult): Bool
    func seq(): DomSeq
    func timeout(ms: Int64, onTimeout: () -> PatchResult): Unit
    func cancel(onCancel: () -> PatchResult): Unit
}

public class DomSeq {
    let api: DomApi
    var pending: Int64 = 0
    var deferredThen: Option<() -> Unit> = None
    var finished: Bool = false

    public init(api: DomApi) {
        this.api = api
    }

    public func query(refName: String, property: String, k: (String) -> Unit): DomSeq {
        let self = this
        if (self.api.query(refName, property) { results =>
            self.pending -= 1
            let v = match (results.get("r1")) { case Some(x) => x case None => "" }
            k(v)
            self.maybeFireThen()
            PatchResult.Patch(Array<PatchEntry>())
        }) {
            self.pending += 1
        }
        this
    }

    public func queryInt64(refName: String, property: String, k: (Int64) -> Unit): DomSeq {
        let self = this
        if (self.api.queryInt64(refName, property) { v =>
            self.pending -= 1
            k(v)
            self.maybeFireThen()
            PatchResult.Patch(Array<PatchEntry>())
        }) {
            self.pending += 1
        }
        this
    }

    public func command(cmds: Array<DomCommand>): DomSeq {
        this.api.command(cmds)
        this
    }

    public func then(refName: String, property: String, k: (String) -> PatchResult): DomSeq {
        let self = this
        self.deferredThen = Some<() -> Unit>({ =>
            self.pending += 1
            self.api.query(refName, property) { results =>
                self.pending -= 1
                self.maybeFireThen()
                let v = match (results.get("r1")) { case Some(x) => x case None => "" }
                k(v)
            }
        })
        self.maybeFireThen()
        this
    }

    public func thenInt64(refName: String, property: String, k: (Int64) -> PatchResult): DomSeq {
        let self = this
        self.deferredThen = Some<() -> Unit>({ =>
            self.pending += 1
            self.api.queryInt64(refName, property) { v =>
                self.pending -= 1
                self.maybeFireThen()
                k(v)
            }
        })
        self.maybeFireThen()
        this
    }

    public func timeout(ms: Int64, onTimeout: () -> PatchResult): DomSeq {
        this.api.timeout(ms, onTimeout)
        this
    }

    public func cancel(onCancel: () -> PatchResult): DomSeq {
        this.api.cancel(onCancel)
        this
    }

    func maybeFireThen(): Unit {
        if (this.finished) { return }
        if (this.pending == 0) {
            match (this.deferredThen) {
                case Some(f) =>
                    this.deferredThen = None
                    this.finished = true
                    f()
                case None => ()
            }
        }
    }
}
