package cjxt_shared

import std.collection.{HashMap, ArrayList}
import std.sync.AtomicInt64
import stdx.encoding.json.stream.{JsonWriter, JsonSerializable, JsonDeserializable}

public type ActionHandler = (ActionContext) -> PatchResult

// 框架内部接口，match 用。自定义组件应继承 Component 类而非直接实现此接口
public interface IComponent <: JsonSerializable {
    func render(): IComponent
    func getComponentKey(): String { "" }

    // dirty 标记 + 路径追踪（默认空实现，Component 类覆写）
    func markDirty(): Unit {}
    func isDirty(): Bool { false }
    func clearDirty(): Unit {}
    func getPath(): String { "" }
    func setPath(p: String): Unit {}

    func reRender(): Unit {
    }

    // 渲染作用域进入/退出钩子（默认空实现）。Component 覆写它登记
    // 「本轮渲染出在哪个会话的页面树上」并收集信号依赖——依赖要能退订，
    // 否则组件离树后仍会因共享信号变化被标脏，进而污染新页面的补丁。
    func beginRenderScope(): Unit {}
    func endRenderScope(): Unit {}

    func renderWithScope(path: String): IComponent {
        this.setPath(path)
        this.beginRenderScope()
        SignalTracker.enterScope({ => this.markDirty() })
        // render 抛异常也必须退出作用域，否则 scope 栈残留、后续渲染全挂在错误作用域上
        let tree = try {
            this.render()
        } finally {
            this.endRenderScope()
            SignalTracker.exitScope()
        }
        tree
    }

    func renderWithScope(): IComponent {
        this.renderWithScope("")
    }

    func getActions(): HashMap<String, ActionHandler> {
        HashMap<String, ActionHandler>()
    }

    func onMount(ctx: LifecycleContext): Unit {}
    func onUpdate(ctx: LifecycleContext): Unit {}
    func onUnmount(ctx: LifecycleContext): Unit {}
    func onError(ctx: ErrorContext): Unit {}

    // 默认序列化 — 内部类型直接序列化
    func toJson(w: JsonWriter): Unit {
        match (this) {
            case v: VNode => v.toJson(w)
            case t: TextNode => t.toJson(w)
            case f: FragmentNode => f.toJson(w)
            case e: EmptyNode => e.toJson(w)
            case cc: ClientComponentNode => cc.toJson(w)
            case isl: IslandNode => isl.toJson(w)
            case _ => throw Exception("toJson on non-expanded component")
        }
    }

    // 收集 action handler
    func collectHandlers(out: HashMap<String, ActionHandler>): Unit {
        match (this) {
            case v: VNode => vnodeCollectHandlers(v, out)
            case f: FragmentNode => for (c in f._children) { c.collectHandlers(out) }
            case isl: IslandNode => isl.collectHandlers(out)
            case _ => ()
        }
    }
}

// 组件唯一 id：归属比对用（语言层没有引用相等算子，用自增 id 判"是不是同一个实例"）
private let componentUidSeq = AtomicInt64(1)

// 自定义组件的唯一基类。继承此类即可获得脏追踪、路径、事件注册等能力
public abstract class Component <: IComponent & DirtyNode {
    public var _dirty: Bool = false
    public var _path: String = ""
    public var _events = HashMap<String, ActionHandler>()
    public let _uid: Int64 = componentUidSeq.fetchAdd(1)
    // 本轮渲染建立在本组件上的信号订阅：重渲前退订重收，离树时一并解除
    public var _deps = ArrayList<DepEntry>()
    // 最后一次渲染归属的会话 id（空 = 不在任何会话页面上）
    public var _ownerSid: String = ""

    public init() {}

    public func markDirty(): Unit {
        if (!this._dirty) {
            this._dirty = true
            SignalTracker.addDirty(this)
        }
    }

    public func isDirty(): Bool { this._dirty }
    public func clearDirty(): Unit { this._dirty = false }
    public func getPath(): String { this._path }
    public func setPath(p: String): Unit { this._path = p }
    public func uid(): Int64 { this._uid }
    public func ownerSid(): String { this._ownerSid }
    public func setOwnerSid(sid: String): Unit { this._ownerSid = sid }

    // 渲染前：退订上一次渲染的依赖（订阅不随重渲累积），并登记本轮归属
    public func beginRenderScope(): Unit {
        this.unbindDeps()
        RenderBridge.registerRendered(this)
        SignalTracker.pushCollector({ src, id => this._deps.add(DepEntry(src, id)) })
    }

    public func endRenderScope(): Unit {
        SignalTracker.popCollector()
    }

    // 组件已离开页面树：退订全部信号 + 清脏标记 + 移出脏队列。
    // 不退订的后果：旧页面组件仍监听共享信号，被标脏后按**旧路径**把旧页面内容
    // 补丁进新页面（同路径节点被覆盖）。
    public func dispose(): Unit {
        this.unbindDeps()
        this.clearDirty()
        SignalTracker.removeDirty(this)
    }

    func unbindDeps(): Unit {
        for (d in this._deps) {
            d.source.unsubscribe(d.id)
        }
        this._deps.clear()
    }

    // 注册事件回调
    public func on(ev: String, h: ActionHandler): Component {
        this._events[ev] = h
        this
    }
}

public struct RouteContext {
    public let params: HashMap<String, String>
    public let pushFn: Option<(String) -> Unit>

    public init(params!: HashMap<String, String>, pushFn!: Option<(String) -> Unit> = None) {
        this.params = params
        this.pushFn = pushFn
    }

    public func push(path: String): Unit {
        match (this.pushFn) {
            case Some(fn) => fn(path)
            case None => ()
        }
    }
}

public struct LifecycleContext {
    public let sessionId: String
    public let route: RouteContext
    public let componentKey: Option<String>
    public let triggerAction: Option<String>
    public let states: HashMap<String, AppState>
    // 会话上下文视图（uid/isAdmin/… 或应用自定义实现）。渲染期读登录态用它，
    // 且必须在 render() 里读（令牌恢复后的就地重渲不重跑 onMount）
    public let sessionContext: Option<SessionContext>

    public init(sessionId: String, routeParams: HashMap<String, String>, componentKey: Option<String>, triggerAction: Option<String>, states!: HashMap<String, AppState> = HashMap<String, AppState>(), sessionContext!: Option<SessionContext> = None) {
        this.sessionId = sessionId
        this.route = RouteContext(params: routeParams)
        this.componentKey = componentKey
        this.triggerAction = triggerAction
        this.states = states
        this.sessionContext = sessionContext
    }

    public func getState<T>(): T where T <: AppState {
        match (findRegisteredState<T>(this.states)) {
            case Some(s) => s
            case None => throw Exception("AppState not registered")
        }
    }

    /**
     * 会话上下文视图（页面在 onMount 取引用、render 里读属性）。
     * 未注入（如 onUnmount 的空上下文）时返回 None。
     */
    public func getSessionContext(): Option<SessionContext> {
        this.sessionContext
    }

    /**
     * 会话 id（外部模块访问用，如 harness 聊天页以 UI 会话 id 作为 agent 会话 id）
     */
    public func getSessionId(): String {
        this.sessionId
    }
}

public struct ErrorContext {
    // 字段必须 public：onError 钩子已导出，字段包内可见时**包外实现只能拿到空壳**
    // （应用实现 onError 想打日志 / 上报，读 actionName 与 error 都会编译不过）
    public let sessionId: String
    public let actionName: String
    public let error: Exception

    public init(sessionId: String, actionName: String, error: Exception) {
        this.sessionId = sessionId
        this.actionName = actionName
        this.error = error
    }
}

func vnodeCollectHandlers(v: VNode, out: HashMap<String, ActionHandler>): Unit {
    match (v._handlers) {
        case Some(m) => doCollect(m, out)
        case None => ()
    }
    for (c in v._children) { c.collectHandlers(out) }
}

func doCollect(m: HashMap<String, ActionHandler>, out: HashMap<String, ActionHandler>): Unit {
    for ((k, v) in m) { out.add(k, v) }
}
