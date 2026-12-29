package cjxt

import std.collection.{ArrayList, HashMap}
import std.convert.*
import std.reflect.*

func doReplace(c: IComponent, parts: Array<String>, idx: Int64, newSubtree: IComponent): IComponent {
    if (idx >= parts.size) { return newSubtree }
    let childIdx = Int64.parse(parts[idx + 1], radix: 10)
    match (c) {
        case v: VNode =>
            let newChildren = ArrayList<IComponent>()
            for (i in 0..v._children.size) {
                if (i == childIdx) {
                    newChildren.add(doReplace(v._children[i], parts, idx + 2, newSubtree))
                } else {
                    newChildren.add(v._children[i])
                }
            }
            VNode(v._tag, newChildren.toArray(), attrs: v._attrs, key: v._key, actions: v._actions, handlers: v._handlers)
        case f: FragmentNode =>
            let newChildren = ArrayList<IComponent>()
            for (i in 0..f._children.size) {
                if (i == childIdx) {
                    newChildren.add(doReplace(f._children[i], parts, idx + 2, newSubtree))
                } else {
                    newChildren.add(f._children[i])
                }
            }
            FragmentNode(newChildren.toArray())
        case _ => newSubtree
    }
}

func doCollectMap(m: HashMap<String, ActionHandler>, out: HashMap<String, ActionHandler>): Unit {
    for ((k, v) in m) { out.add(k, v) }
}

// 把 VNode 的 handler id 从「全局计数」稳定化为「节点路径 + 事件」派生。
// 服务端每次重渲染都会重新调用 render()/nextHid() 生成全新 id，若前端 DOM
// 上的 data-action-* 属性持有旧 id，事件（点击/按键）就会因 handler 查不到而失效。
// 稳定 id 使重渲染后 id 不变，前端属性无需同步也不会过期。
func stabilizeVNodeHandlers(v: VNode, path: String): VNode {
    var newActions: Option<ActionMap> = None
    var newAttrs: Option<Attributes> = None
    let newHandlers = HashMap<String, ActionHandler>()
    // 记录已被稳定化重映射的原始 id（重映射后原始 id 不再保留）
    let consumed = ArrayList<String>()

    // 1) 重映射 actions：仅当该值在 _handlers 中存在（真 handler id）才稳定化；
    //    字面量命名 action（button(actions: {"click": "submit"})）保持原样。
    match (v._actions) {
        case Some(a) =>
            let na = HashMap<String, String>()
            for ((ev, val) in a) {
                match (v._handlers) {
                    case Some(h) => match (h.get(val)) {
                        case Some(fn) =>
                            let stable = makeStableHandlerId(path, ev)
                            na[ev] = stable
                            newHandlers[stable] = fn
                            consumed.add(val)
                        case None => na[ev] = val
                    }
                    case None => na[ev] = val
                }
            }
            newActions = Some(na)
        case None => ()
    }

    // 2) 重映射 bind handler：data-bind-id → "${path}:bind"
    match (v._attrs) {
        case Some(m) => match (m.get("data-bind-id")) {
            case Some(oldBid) =>
                match (v._handlers) {
                    case Some(h) => match (h.get(oldBid)) {
                        case Some(fn) =>
                            let stable = makeStableBindId(path)
                            newHandlers[stable] = fn
                            consumed.add(oldBid)
                            let na = doCloneAttrMap(m)
                            na["data-bind-id"] = stable
                            newAttrs = Some(na)
                        case None => newAttrs = Some(m)
                    }
                    case None => newAttrs = Some(m)
                }
            case None => newAttrs = Some(m)
        }
        case None => ()
    }

    // 3) 保留未被 actions/bind 引用的其他 handler（防御性，一般不存在）
    match (v._handlers) {
        case Some(h) =>
            for ((id, fn) in h) {
                if (!consumed.contains(id)) { newHandlers[id] = fn }
            }
        case None => ()
    }

    let finalHandlers = if (newHandlers.size > 0) { Some(newHandlers) } else { v._handlers }
    VNode(v._tag, v._children, attrs: newAttrs, key: v._key, actions: newActions, handlers: finalHandlers)
}

// 路径中的分隔符对 JS 属性名/服务端 map key 都是安全的（含 / : 字符）
func makeStableHandlerId(path: String, ev: String): String {
    if (path == "") { "h:${ev}" } else { "h:${path}:${ev}" }
}

func makeStableBindId(path: String): String {
    if (path == "") { "b:bind" } else { "b:${path}:bind" }
}

// island 实例 id：路径派生，跨 props 更新保持稳定（同一位置复用同一实例）；
// 显式 instanceId 优先（由 IslandNode 保留）。
func makeIslandInstanceId(path: String): String {
    if (path == "") { "island:root" } else { "island:${path}" }
}

func doCloneAttrMap(m: HashMap<String, String>): HashMap<String, String> {
    let c = HashMap<String, String>()
    for ((k, v) in m) { c[k] = v }
    c
}

/// 组件级事件挂载：Component.on(ev, h) 注册的事件合并到渲染结果根 VNode。
/// id 用路径派生（h:${path}:${ev}），与 stabilizeVNodeHandlers 的稳定 id 一致，
/// 重渲染后不变。非 VNode 渲染结果（text/fragment 等）不支持挂事件，原样返回。
func attachComponentEvents(comp: Component, rendered: IComponent, path: String): IComponent {
    if (comp._events.size == 0) {
        return rendered
    }
    match (rendered) {
        case v: VNode =>
            var actions = match (v._actions) {
                case Some(a) => a
                case None => HashMap<String, String>()
            }
            var handlers = match (v._handlers) {
                case Some(h) => h
                case None => HashMap<String, ActionHandler>()
            }
            for ((ev, h) in comp._events) {
                let id = makeStableHandlerId(path, ev)
                actions[ev] = id
                handlers[id] = h
            }
            VNode(v._tag, v._children, attrs: v._attrs, key: v._key, actions: Some(actions), handlers: Some(handlers))
        case _ => rendered
    }
}

func hasDirtyParent(c: IComponent, all: ArrayList<IComponent>): Bool {
    let cp = c.getPath()
    for (other in all) {
        let op = other.getPath()
        if (op != "" && cp.indexOf("${op}/") == Some(0)) {
            return true
        }
    }
    false
}

public class RenderContext {
    // 本轮渲染归属：登记本会话页面树上渲染过的组件（换页时据此退订旧组件）。
    //
    // ⚠️ 用**线程局部**而非进程级静态：`sendPatch` 的 beginCapture → 渲染 →
    // endCapture 这段并不总在同一把锁内（HTTP 首渲、推送合并、各会话自己的
    // renderLock 都会进渲染，彼此并发）。
    // 两个会话并发渲染时，共享一份 capture 会互相覆盖：
    //   · 组件被打上**别的会话**的 ownerSid；
    //   · endCapture 取到对方的列表（或已被对方清空）→ 本会话捕获为空；
    //   · adopt 认为"本轮无组件"，把刚渲染的新组件当旧组件 dispose → 更新静默丢失。
    // 捕获是"本线程这一轮渲染产出了什么"，语义上就是线程局部的。
    public static func beginCapture(sid: String): Unit {
        RenderBridge.beginCapture(sid)
    }

    public static func endCapture(): ArrayList<Component> {
        RenderBridge.endCapture()
    }

    static func registerRendered(c: Component): Unit {
        RenderBridge.registerRendered(c)
    }

    // 遍历并展开整棵组件树，为 IComponent 分配路径
    // 返回展开后的纯 VNode/TextNode/FragmentNode/EmptyNode 树
    // 注意：该函数会调用 IComponent.renderWithScope()，适合用于初始展开
    public static func expandTree(c: IComponent, path: String): IComponent {
        match (c) {
            case v: VNode =>
                let expanded = ArrayList<IComponent>()
                for (i in 0..v._children.size) {
                    let cp = if (path == "") { "children/${i}" } else { "${path}/children/${i}" }
                    expanded.add(expandTree(v._children[i], cp))
                }
                // 稳定 handler id：重渲染后事件 id 不变，前端 DOM 不失效
                let stable = stabilizeVNodeHandlers(v, path)
                stable.children(expanded.toArray())
            case f: FragmentNode =>
                let expanded = ArrayList<IComponent>()
                for (i in 0..f._children.size) {
                    expanded.add(expandTree(f._children[i], path))
                }
                FragmentNode(expanded.toArray())
            case b: Component =>
                b.setPath(path)
                let rendered = b.renderWithScope(path)
                // 组件级事件（Component.on(ev, h)）挂到渲染结果根节点：
                // 用路径派生稳定 id（h:path:ev），重渲染后 id 不变
                expandTree(attachComponentEvents(b, rendered, path), path)
            case t: TextNode => t
            case e: EmptyNode => e
            case cc: ClientComponentNode => cc
            case isl: IslandNode =>
                let id = if (isl._instanceId != "") { isl._instanceId } else { makeIslandInstanceId(path) }
                let fb: Option<IComponent> = match (isl._fallback) {
                    case Some(f) =>
                        let fpath = if (path == "") { "island-fallback" } else { "${path}/island-fallback" }
                        Some(expandTree(f, fpath))
                    case None => None
                }
                // 逻辑 action 名 → 路径派生稳定 handler id；重渲染后 id 不变。
                // 已展开过的节点（_actions 非空）原样保留，避免二次展开把稳定 id 当逻辑名。
                var actions = isl._actions
                var handlers = isl._handlers
                if (actions.isNone()) {
                    match (isl._handlers) {
                        case Some(logical) =>
                            let acts = HashMap<String, String>()
                            let hs = HashMap<String, ActionHandler>()
                            for ((name, fn) in logical) {
                                let sid = makeStableHandlerId(path, "island:${name}")
                                acts[name] = sid
                                hs[sid] = fn
                            }
                            actions = Some(acts)
                            handlers = Some(hs)
                        case None => ()
                    }
                }
                IslandNode(isl._name, props: isl._props, src: isl._src, fallback: fb, instanceId: id, refName: isl._refName,
                    actions: actions, handlers: handlers)
            case other =>
                expandTree(other.render(), path)
        }
    }

    // 在展开树中替换指定路径的子树（不调用 render）
    // 用于增量更新 session.tree
    public static func replaceTreeAtPath(tree: IComponent, path: String, newSubtree: IComponent): IComponent {
        if (path == "") { return newSubtree }
        let parts = path.split("/")
        doReplace(tree, parts, 0, newSubtree)
    }

    // 从展开树重建 handler 映射
    public static func collectHandlersFromTree(c: IComponent, out: HashMap<String, ActionHandler>): Unit {
        match (c) {
            case v: VNode =>
                match (v._handlers) {
                    case Some(m) => doCollectMap(m, out)
                    case None => ()
                }
                for (child in v._children) {
                    collectHandlersFromTree(child, out)
                }
            case f: FragmentNode =>
                for (child in f._children) {
                    collectHandlersFromTree(child, out)
                }
            case cc: ClientComponentNode =>
                cc.collectHandlers(out)
            case isl: IslandNode =>
                isl.collectHandlers(out)
            case _ => ()
        }
    }

    // 收集脏组件（父覆盖子过滤：如果父组件也脏，子组件不单独处理）
    public static func collectDirty(): ArrayList<IComponent> {
        let all = SignalTracker.snapshotDirty()
        let dirtyList = ArrayList<IComponent>()
        for (d in all) {
            match (d) {
                case c: Component =>
                    if (c.isDirty()) {
                        dirtyList.add(c)
                    }
                case _ => ()
            }
        }
        // 父覆盖子过滤
        let result = ArrayList<IComponent>()
        for (c in dirtyList) {
            if (!hasDirtyParent(c, dirtyList)) {
                result.add(c)
            }
        }
        result
    }

    // 取出全局脏队列并清空（脏标记的清理由调用方按组件进行）
    public static func drainDirty(): ArrayList<Component> {
        let result = ArrayList<Component>()
        for (d in SignalTracker.drainDirtyAll()) {
            match (d) {
                case c: Component => result.add(c)
                case _ => ()
            }
        }
        result
    }

    // 挑出属于本会话**当前页面树**的脏组件：
    //   - 别的会话的组件 → 放回队列（补丁路径是会话树内的位置，跨会话套用会替换错节点）
    //   - 本会话已离树的旧页面组件 → 退订作废（否则按旧路径把旧页面内容补丁进新页面）
    //   - 父组件已脏时子组件不再单独补丁（父覆盖子，同一子树不下发多份补丁）
    public static func collectOwnedDirty(session: Session): ArrayList<IComponent> {
        let candidates = drainDirty()
        let owned = ArrayList<IComponent>()
        let otherSession = ArrayList<DirtyNode>()
        for (c in candidates) {
            if (!c.isDirty()) { continue }
            if (session.ownsComponent(c)) {
                owned.add(c)
            } else if (c.ownerSid() == session.id) {
                c.dispose()
            } else {
                otherSession.add(c)
            }
        }
        SignalTracker.putBackDirty(otherSession)
        let result = ArrayList<IComponent>()
        for (c in owned) {
            if (!hasDirtyParent(c, owned)) {
                result.add(c)
            }
        }
        result
    }

    // 清理所有脏标记
    public static func clearDirty(): Unit {
        for (c in SignalTracker.snapshotDirty()) {
            c.clearDirty()
        }
        SignalTracker.clearDirty()
    }

    // 清理本会话（以及无归属组件）的脏标记。
    // 别的会话的脏标记必须留着——它们的更新只会由自己会话的 sendPatch 处理，
    // 被这里顺手清掉就等于丢更新。
    public static func clearDirtyForSession(session: Session): Unit {
        let remain = ArrayList<DirtyNode>()
        for (c in SignalTracker.snapshotDirty()) {
            let sid = c.ownerSid()
            if (sid == "" || sid == session.id) {
                c.clearDirty()
            } else {
                remain.add(c)
            }
        }
        SignalTracker.replaceDirty(remain)
    }
}
