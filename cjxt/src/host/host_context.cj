package cjxt.host

import cjxt.*
import std.collection.{ArrayList, HashMap}
import std.sync.Mutex
import stdx.encoding.json.JsonValue

// 宿主上下文：per-session 注入的 AppState（在 onMount 里 lc.getState<HostContext>() 取）。
// 能力：invoke 转发、事件订阅、事件后触发 App.pushUpdate。
public class HostContext <: AppState {
    public static func stateKey(): String { "cjxt.host.HostContext" }
    let bridge: HostBridge
    let app: Option<App>
    let lock: Mutex = Mutex()
    var sessionId: String = ""
    var handlers: HashMap<String, (String, (JsonValue) -> Unit)> = HashMap<String, (String, (JsonValue) -> Unit)>()

    public init(bridge: HostBridge, app!: Option<App> = None) {
        this.bridge = bridge
        this.app = app
    }

    // 绑定当前会话；HostSignal.attach 会自动调用，页面也可在 onMount 里显式绑定
    public func bindSession(sid: String): Unit {
        this.sessionId = sid
    }

    public func getSessionId(): String {
        this.sessionId
    }

    // 原始调用（类型安全包装由页面或适配器按其 JSON 库提供）
    public func invoke(service: String, method: String, args: Array<JsonValue>): JsonValue {
        this.bridge.invoke(service, method, args)
    }

    public func subscribe(event: String, handler: (JsonValue) -> Unit): String {
        let id = this.bridge.subscribe(event, handler)
        synchronized(this.lock) {
            this.handlers[id] = (event, handler)
        }
        id
    }

    public func unsubscribe(subId: String): Unit {
        synchronized(this.lock) {
            if (this.handlers.contains(subId)) {
                this.handlers.remove(subId)
            }
        }
        this.bridge.unsubscribe(subId)
    }

    public func subscriptionCount(): Int64 {
        synchronized(this.lock) { this.handlers.size }
    }

    // 事件处理完更新 Signal 后，让宿主链路把本会话的脏组件补丁发出去。
    // 注意：状态更新由 HostSignal 完成（不在 pushUpdate 闭包里），未连接时不会丢状态。
    public func requestPush(): Bool {
        if (this.sessionId == "") { return false }
        match (this.app) {
            case Some(a) => a.pushUpdate(this.sessionId, { _ => PatchResult.ReRender })
            case None => false
        }
    }
}
