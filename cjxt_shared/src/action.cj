package cjxt_shared

import std.collection.{HashMap, ArrayList}
import std.convert.*
import stdx.encoding.json.stream.{JsonWriter, JsonSerializable}

public interface AppState {}

// 按键事件信息：由前端 keydown/keyup 委托捕获，随 action 消息回传服务端
public struct KeyEvent {
    public let key: String
    public let code: String
    public let keyCode: Int64
    public let ctrl: Bool
    public let shift: Bool
    public let alt: Bool
    public let meta: Bool

    public init(key: String, code: String, keyCode: Int64, ctrl: Bool, shift: Bool, alt: Bool, meta: Bool) {
        this.key = key
        this.code = code
        this.keyCode = keyCode
        this.ctrl = ctrl
        this.shift = shift
        this.alt = alt
        this.meta = meta
    }

    public func isEnter(): Bool { this.key == "Enter" || this.code == "Enter" }
    public func isEscape(): Bool { this.key == "Escape" || this.code == "Escape" }
    public func isTab(): Bool { this.key == "Tab" || this.code == "Tab" }
    public func isCtrlEnter(): Bool { this.ctrl && this.isEnter() }
}

// 从 action 的 params（前端回传的按键字段）解析 KeyEvent
// params 里没有 key 字段（普通点击/非按键 action）时返回 None
public func parseKeyEvent(params: HashMap<String, String>): Option<KeyEvent> {
    match (params.get("key")) {
        case Some(k) =>
            let code = match (params.get("code")) { case Some(c) => c case None => "" }
            let keyCode = match (params.get("keyCode")) {
                case Some(kc) => try { Int64.parse(kc) } catch (_) { 0 }
                case None => 0
            }
            let ctrl = match (params.get("ctrl")) { case Some(v) => v == "1" case None => false }
            let shift = match (params.get("shift")) { case Some(v) => v == "1" case None => false }
            let alt = match (params.get("alt")) { case Some(v) => v == "1" case None => false }
            let meta = match (params.get("meta")) { case Some(v) => v == "1" case None => false }
            Some(KeyEvent(k, code, keyCode, ctrl, shift, alt, meta))
        case None => None
    }
}

public func doGetState<T>(s: AppState): T where T <: AppState {
    match (s) {
        case t: T => t
        case _ => throw Exception("type mismatch for AppState")
    }
}

// 按注册顺序的 key（state#0、state#1…）选择同类型最后注册的实例：
// 旧实现用类型名做 key，HashMap.add 同 key 覆盖 = 后注册生效；这里保持 last-wins，
// 且不再需要每个 AppState 实现写静态 stateKey（也去掉了 std.reflect）。
public func findRegisteredState<T>(states: HashMap<String, AppState>): Option<T> where T <: AppState {
    var bestKey = ""
    var found: Option<T> = None
    for ((k, s) in states) {
        match (s) {
            case t: T =>
                if (bestKey == "" || k.size > bestKey.size || (k.size == bestKey.size && k > bestKey)) {
                    bestKey = k
                    found = Some(t)
                }
            case _ => ()
        }
    }
    found
}

public enum PatchResult {
    | ReRender
    | Patch(Array<PatchEntry>)
}

public struct PatchEntry {
    public let op: String
    public let path: String
    public let value: Option<String>
    public let from: Option<String>

    public init(op: String, path: String, value: Option<String>, from: Option<String>) {
        this.op = op
        this.path = path
        this.value = value
        this.from = from
    }
}

// 颗粒 patch

public struct TreePatchEntry <: JsonSerializable {
    public let op: String
    public let path: String
    public let tree: Option<IComponent>

    public init(op: String, path: String, tree: Option<IComponent>) {
        this.op = op
        this.path = path
        this.tree = tree
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("op").writeValue(this.op)
        w.writeName("path").writeValue(this.path)
        match (this.tree) {
            case Some(t) => w.writeName("tree"); t.toJson(w)
            case None => ()
        }
        w.endObject()
    }
}

public struct DummyPatchEntry <: JsonSerializable {
    public init() {}
    public func toJson(w: JsonWriter): Unit {}
}

public struct CombinedPatchMsg <: JsonSerializable {
    public let attrs: Array<DummyPatchEntry>
    public let trees: Array<TreePatchEntry>

    public init(attrs: Array<DummyPatchEntry>, trees: Array<TreePatchEntry>) {
        this.attrs = attrs
        this.trees = trees
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("patch")
        w.writeName("attrs").writeValue(this.attrs)
        w.writeName("trees").writeValue(this.trees)
        w.endObject()
    }
}

public struct ActionContext {
    public let sessionId: String
    public let context: HashMap<String, String>
    public let params: HashMap<String, String>
    public let router: Router
    public let pushFn: (Array<PatchEntryMsg>) -> Unit
    public let sessionStates: HashMap<String, AppState>
    public let route: RouteContext
    public let keyEvent: Option<KeyEvent>
    // DOM 事务入口（事件驱动）：fire-and-forget 命令 + 查询续体。App 注入，None 表示不可用
    public let dom: Option<DomApi>
    // 会话上下文视图（默认实现或应用自定义实现）；handler 里要类型化访问时用
    public let sessionContext: Option<SessionContext>

    public init(sessionId: String, context: HashMap<String, String>, params: HashMap<String, String>, router: Router, pushFn!: (Array<PatchEntryMsg>) -> Unit = { _ => () }, sessionStates!: HashMap<String, AppState> = HashMap<String, AppState>(), keyEvent!: Option<KeyEvent> = None, dom!: Option<DomApi> = None, sessionContext!: Option<SessionContext> = None) {
        this.sessionId = sessionId
        this.context = context
        this.params = params
        this.router = router
        this.pushFn = pushFn
        this.sessionStates = sessionStates
        this.route = RouteContext(params: HashMap<String, String>(), pushFn: Some({ p => router.push(p) }))
        this.keyEvent = keyEvent
        this.dom = dom
        this.sessionContext = sessionContext
    }

    public func push(patches: Array<PatchEntryMsg>): Unit {
        (this.pushFn)(patches)
    }

    public func getState<T>(): T where T <: AppState {
        match (findRegisteredState<T>(this.sessionStates)) {
            case Some(s) => s
            case None => throw Exception("AppState not registered")
        }
    }

    /// 会话 id（服务端推送等场景用，如 App.pushUpdate 指定目标会话）
    public func getSessionId(): String {
        this.sessionId
    }

    /// 会话上下文视图（默认实现或应用自定义实现；未注入时 None）
    public func getSessionContext(): Option<SessionContext> {
        this.sessionContext
    }

    /// 会话上下文写入（守卫/鉴权用）。上下文与会话绑定，可跨 HTTP 恢复；
    /// 写入后额外通知响应式视图（SessionContext），使 render 期读过上下文的
    /// 页面被标脏 → 走标准重渲染/补丁链路（登录后入口出现即靠这条）
    public func setContext(key: String, value: String): Unit {
        this.context[key] = value
        notifySessionContext(this.sessionContext)
    }

    /// 会话上下文读取（守卫/鉴权用），返回与会话绑定的上下文 map
    public func getContext(): HashMap<String, String> {
        this.context
    }
}

public struct Router {
    public let sessionId: String
    public let navigateFn: (String) -> Unit

    public init(sessionId: String, navigateFn: (String) -> Unit) {
        this.sessionId = sessionId
        this.navigateFn = navigateFn
    }

    public func push(path: String): Unit {
        (this.navigateFn)(path)
    }
}

// ---- WS 协议消息类型 ----

public struct ConnectedMsg <: JsonSerializable {
    // 服务端分配的会话 id。客户端带了一个服务端不认识的 sid（会话已过期/被回收）时，
    // 服务端不再沿用客户端的值，而是新建并把新 id 回给前端 —— 客户端据此更新本地状态。
    public let sessionId: String

    public init(sessionId!: String = "") {
        this.sessionId = sessionId
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("connected")
        if (this.sessionId != "") {
            w.writeName("sessionId").writeValue(this.sessionId)
        }
        w.endObject()
    }
}

/// 协议层错误帧：客户端发来的消息解析不了/类型不认识/必填字段缺失时回一条，
/// 而不是静默丢弃（静默会让下游误判"消息丢了"，也无法区分"不支持"与"网络问题"）。
public struct ErrorMsg <: JsonSerializable {
    public let code: String
    public let message: String

    public init(code: String, message: String) {
        this.code = code
        this.message = message
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("error")
        w.writeName("code").writeValue(this.code)
        w.writeName("message").writeValue(this.message)
        w.endObject()
    }
}

public struct PatchEntryMsg <: JsonSerializable {
    public let op: String
    public let path: String
    public let value: IComponent

    public init(op: String, path: String, value: IComponent) {
        this.op = op
        this.path = path
        this.value = value
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("op").writeValue(this.op)
        w.writeName("path").writeValue(this.path)
        w.writeName("value").writeValue(this.value)
        w.endObject()
    }
}

public struct PatchMsg <: JsonSerializable {
    public let patches: Array<PatchEntryMsg>

    public init(patches: Array<PatchEntryMsg>) {
        this.patches = patches
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("patch")
        w.writeName("patches").writeValue(this.patches)
        w.endObject()
    }
}

public struct FullTreeMsg <: JsonSerializable {
    public let tree: IComponent
    public let path: String

    public init(tree: IComponent, path!: String = "") {
        this.tree = tree
        this.path = path
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("fullTree")
        w.writeName("tree")
        this.tree.toJson(w)
        if (this.path != "") {
            w.writeName("path").writeValue(this.path)
        }
        w.endObject()
    }
}

public struct PushMsg <: JsonSerializable {
    public let patches: Array<PatchEntryMsg>

    public init(patches: Array<PatchEntryMsg>) {
        this.patches = patches
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("push")
        w.writeName("patches").writeValue(this.patches)
        w.endObject()
    }
}

public struct TitleMsg <: JsonSerializable {
    public let title: String

    public init(title: String) {
        this.title = title
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("title")
        w.writeName("title").writeValue(this.title)
        w.endObject()
    }
}

public struct DenyMsg <: JsonSerializable {
    public let reason: String
    public let path: String

    public init(reason: String, path!: String = "") {
        this.reason = reason
        this.path = path
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("deny")
        w.writeName("reason").writeValue(this.reason)
        if (this.path != "") {
            w.writeName("path").writeValue(this.path)
        }
        w.endObject()
    }
}

/// 令牌同步消息：会话上下文 token 变化时发给前端（前端存 localStorage）
public struct AuthMsg <: JsonSerializable {
    public let token: String

    public init(token: String) {
        this.token = token
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("auth")
        w.writeName("token").writeValue(this.token)
        w.endObject()
    }
}

// ---- WS call / result（岛/客户端 → 服务端具名方法调用）----
//
// 入站沿用既有约定 type（与 action/bind/navigate 一致）；出站沿用既有约定 kind
// （与 connected/patch/push 一致）。旧客户端 switch 忽略未知 kind，因此新增帧向后兼容。

/// 客户端 → 服务端的方法调用帧。
/// argsJson 是 JSON 数组的原始文本，避免共享层对参数类型做额外约束。
public struct CallMsg <: JsonSerializable {
    public let id: Int64
    public let method: String
    public let argsJson: String

    public init(id: Int64, method: String, argsJson!: String = "[]") {
        this.id = id
        this.method = method
        this.argsJson = argsJson
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("type").writeValue("call")
        w.writeName("id").writeValue(this.id)
        w.writeName("method").writeValue(this.method)
        w.writeName("args").jsonValue(this.argsJson)
        w.endObject()
    }
}

/// 服务端 → 客户端的调用结果帧。
/// 成功：{"kind":"result","id":42,"ok":true,"value":...}
/// 失败：{"kind":"result","id":42,"ok":false,"error":{"code":"...","message":"..."}}
public struct ResultMsg <: JsonSerializable {
    public let id: Int64
    public let ok: Bool
    public let valueJson: String
    public let errorCode: String
    public let errorMessage: String

    public init(id: Int64, ok: Bool, valueJson: String, errorCode: String, errorMessage: String) {
        this.id = id
        this.ok = ok
        this.valueJson = valueJson
        this.errorCode = errorCode
        this.errorMessage = errorMessage
    }

    public static func success(id: Int64, valueJson: String): ResultMsg {
        ResultMsg(id, true, valueJson, "", "")
    }

    public static func failure(id: Int64, code: String, message: String): ResultMsg {
        ResultMsg(id, false, "null", code, message)
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("kind").writeValue("result")
        w.writeName("id").writeValue(this.id)
        w.writeName("ok").writeValue(this.ok)
        if (this.ok) {
            w.writeName("value").jsonValue(this.valueJson)
        } else {
            w.writeName("error").startObject()
            w.writeName("code").writeValue(this.errorCode)
            w.writeName("message").writeValue(this.errorMessage)
            w.endObject()
        }
        w.endObject()
    }
}
