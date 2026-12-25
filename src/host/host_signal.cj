package cjxt.host

import cjxt.*
import stdx.encoding.json.JsonValue

// 宿主事件 → cjxt Signal<T> 的响应式数据源（PluginSignal 的通用版）。
// 页面在 onMount 里 attach(ctx, lc.getSessionId())，onUnmount 里 detach()。
public class HostSignal<T> {
    let signal: Signal<T>
    let event: String
    let parse: (JsonValue) -> T
    var subId: String = ""
    var ctx: Option<HostContext> = None
    var sid: String = ""

    public init(event: String, parse: (JsonValue) -> T, initial: T) {
        this.event = event
        this.parse = parse
        this.signal = Signal<T>(initial)
    }

    public func get(): T {
        this.signal.get()
    }

    public func set(v: T): Unit {
        this.signal.set(v)
    }

    public func attach(ctx: HostContext, sessionId: String): Unit {
        if (this.subId != "") { return }
        ctx.bindSession(sessionId)
        this.ctx = Some(ctx)
        this.sid = sessionId
        this.subId = ctx.subscribe(this.event, { data => this.onEvent(data) })
    }

    public func detach(): Unit {
        match (this.ctx) {
            case Some(c) =>
                if (this.subId != "") {
                    c.unsubscribe(this.subId)
                    this.subId = ""
                }
            case None => ()
        }
        this.ctx = None
        this.sid = ""
    }

    public func isAttached(): Bool {
        this.subId != ""
    }

    func onEvent(data: JsonValue): Unit {
        // 先更新 Signal 并标脏（未连接时也保留状态），再请求推送
        this.signal.set(this.parse(data))
        match (this.ctx) {
            case Some(c) => c.requestPush()
            case None => ()
        }
    }
}
