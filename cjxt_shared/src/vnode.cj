package cjxt_shared

import std.collection.HashMap
import std.io.{ByteBuffer, SeekPosition}
import stdx.encoding.json.stream.{JsonWriter, JsonSerializable, JsonReader, JsonDeserializable}

public type Attributes = HashMap<String, String>
public type ActionMap = HashMap<String, String>

let _hid = [0]
let _bid = [0]

public func nextHid(): String {
    _hid[0] = _hid[0] + 1
    "_h${_hid[0]}"
}

public func nextBid(): String {
    _bid[0] = _bid[0] + 1
    "_b${_bid[0]}"
}

// ============ VNode — HTML 元素 ============

public struct VNode <: IComponent {
    public let _tag: String
    public let _attrs: Option<Attributes>
    public let _children: Array<IComponent>
    public let _key: Option<String>
    public let _actions: Option<ActionMap>
    public let _handlers: Option<HashMap<String, ActionHandler>>

    public init(tag: String, children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None, handlers!: Option<HashMap<String, ActionHandler>> = None) {
        this._tag = tag
        this._attrs = attrs
        this._children = children
        this._key = key
        this._actions = actions
        this._handlers = handlers
    }

    public func render(): IComponent { this }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("type").writeValue(this._tag)
        w.writeName("attrs").writeValue(this._attrs)
        w.writeName("actions").writeValue(this._actions)
        w.writeName("children").writeValue(this._children)
        w.endObject()
    }

    // ---- 链式方法 ----

    public func attrs(m: HashMap<String, String>): VNode {
        VNode(this._tag, this._children, attrs: Some(m), key: this._key, actions: this._actions, handlers: this._handlers)
    }

    public func actions(m: HashMap<String, String>): VNode {
        VNode(this._tag, this._children, attrs: this._attrs, key: this._key, actions: Some(m), handlers: this._handlers)
    }

    public func children(c: Array<IComponent>): VNode {
        VNode(this._tag, c, attrs: this._attrs, key: this._key, actions: this._actions, handlers: this._handlers)
    }

    public func key(k: String): VNode {
        VNode(this._tag, this._children, attrs: this._attrs, key: Some(k), actions: this._actions, handlers: this._handlers)
    }

    public func onClick(name: String): VNode {
        let m = HashMap<String, String>()
        m["click"] = name
        this.actions(m)
    }

    public func onClick(h: Option<ActionHandler>): VNode {
        match (h) {
            case Some(hh) => this.onClick(hh)
            case None => this
        }
    }

    public func onClick(h: ActionHandler): VNode {
        let id = nextHid()
        let acts = HashMap<String, String>()
        acts["click"] = id
        let hmap = HashMap<String, ActionHandler>()
        hmap[id] = h
        VNode(this._tag, this._children, attrs: this._attrs, key: this._key, actions: Some(acts), handlers: Some(hmap))
    }

    // 泛用事件注册（合并已有 events/handlers）
    public func on(ev: String, h: ActionHandler): VNode {
        let id = nextHid()
        let acts = match (this._actions) {
            case Some(a) => doCloneActionMap(a)
            case None => HashMap<String, String>()
        }
        acts[ev] = id
        let hmap = match (this._handlers) {
            case Some(hh) => doCloneHandlerMap(hh)
            case None => HashMap<String, ActionHandler>()
        }
        hmap[id] = h
        VNode(this._tag, this._children, attrs: this._attrs, key: this._key, actions: Some(acts), handlers: Some(hmap))
    }

    // 按键事件便捷注册：任意键按下/抬起，handler 通过 ctx.keyEvent 读取按键信息
    public func onKeydown(h: ActionHandler): VNode {
        this.on("keydown", h)
    }

    public func onKeyup(h: ActionHandler): VNode {
        this.on("keyup", h)
    }

    public func bind<T>(signal: Signal<T>): VNode where T <: ToString & JsonDeserializable<T> {
        let id = nextBid()
        let attrs = addAttrItem(this._attrs, "data-bind-id", id)
        attrs["value"] = signal.get().toString()
        let handler: ActionHandler = { ctx =>
            let raw = match (ctx.params.get("value")) { case Some(v) => v case None => "" }
            let buf = ByteBuffer()
            let w = JsonWriter(buf)
            // writeValue 输出带引号的 JSON 字符串（jsonValue 是按 JSON 原文写入，
            // 干净字符串会被裸写导致 readValue 抛 Character not expected）
            w.writeValue(raw)
            w.flush()
            buf.flush()
            buf.seek(SeekPosition.Begin(0))
            let reader = JsonReader(buf)
            let parsed = reader.readValue<T>()
            signal.set(parsed)
            PatchResult.ReRender
        }
        let hmap = HashMap<String, ActionHandler>()
        hmap[id] = handler
        VNode(this._tag, this._children, attrs: Some(attrs), key: this._key, actions: this._actions, handlers: Some(hmap))
    }

    public func style(v: String): VNode {
        let m = HashMap<String, String>()
        m["style"] = v
        this.attrs(m)
    }

    public func className(v: String): VNode {
        let m = HashMap<String, String>()
        m["class"] = v
        this.attrs(m)
    }

    public func attr(k: String, v: String): VNode {
        let m = HashMap<String, String>()
        m[k] = v
        this.attrs(m)
    }

    // 命名引用：给元素起名（data-ref="<name>"），DOM 事务用 ref 名寻址（服务端解析为路径）
    // 注意：合并进现有 attrs（attr() 是整表替换，会丢掉原 class/type 等）
    public func ref(name: String): VNode {
        let m = HashMap<String, String>()
        match (this._attrs) {
            case Some(a) => for ((k, v) in a) { m[k] = v }
            case None => ()
        }
        m["data-ref"] = name
        this.attrs(m)
    }
    // （IComponent 接口的默认实现通过 match 转发到这些）
}

// ============ TextNode ============

public struct TextNode <: IComponent {
    public let _text: String

    public init(text: String) {
        this._text = text
    }

    public func render(): IComponent { this }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("type").writeValue("text")
        w.writeName("attrs")
        w.startObject()
        w.writeName("text").writeValue(this._text)
        w.endObject()
        w.endObject()
    }
}

// ============ FragmentNode ============

public struct FragmentNode <: IComponent {
    public let _children: Array<IComponent>

    public init(children: Array<IComponent>) {
        this._children = children
    }

    public func render(): IComponent { this }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("type").writeValue("fragment")
        w.writeName("children").writeValue(this._children)
        w.endObject()
    }
}

// ============ EmptyNode ============

public struct EmptyNode <: IComponent {
    public init() {}

    public func render(): IComponent { this }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("type").writeValue("empty")
        w.endObject()
    }
}

// ============ 辅助函数 ============

func addAttrItem(existing: Option<HashMap<String, String>>, k: String, v: String): HashMap<String, String> {
    let m = match (existing) {
        case Some(mm) => let c = HashMap<String, String>(); for ((kk, vv) in mm) { c[kk] = vv }; c
        case None => HashMap<String, String>()
    }
    m[k] = v
    m
}

// 标签辅助函数

public func div(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("div", children, attrs: attrs, key: key, actions: actions)
}

public func span(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("span", children, attrs: attrs, key: key, actions: actions)
}

public func button(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("button", children, attrs: attrs, key: key, actions: actions)
}

public func text(content: String): TextNode {
    TextNode(content)
}

public func input(attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("input", [], attrs: attrs, key: key, actions: actions)
}

public func h1(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("h1", children, attrs: attrs, key: key, actions: actions)
}

public func h2(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("h2", children, attrs: attrs, key: key, actions: actions)
}

public func h3(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("h3", children, attrs: attrs, key: key, actions: actions)
}

public func p(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("p", children, attrs: attrs, key: key, actions: actions)
}

public func form(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("form", children, attrs: attrs, key: key, actions: actions)
}

public func image(attrs!: Option<Attributes> = None, key!: Option<String> = None): VNode {
    VNode("image", [], attrs: attrs, key: key)
}

public func a(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("a", children, attrs: attrs, key: key, actions: actions)
}

public func ul(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("ul", children, attrs: attrs, key: key, actions: actions)
}

public func li(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("li", children, attrs: attrs, key: key, actions: actions)
}

public func Fragment(children: Array<IComponent>): FragmentNode {
    FragmentNode(children)
}

public func EmptyVNode(): EmptyNode {
    EmptyNode()
}

public func i(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode {
    VNode("i", children, attrs: attrs, key: key, actions: actions)
}

public func cssStyle(content: String): VNode {
    let a = HashMap<String, String>()
    a["text"] = content
    VNode("style", [], attrs: Some(a))
}

// ============ ClientComponentNode — 客户端组件节点 ============

public class ClientComponentNode <: IComponent {
    public let _componentName: String
    public var _props: HashMap<String, JsonSerializable>
    public var _actions: HashMap<String, String>
    public var _handlers: HashMap<String, ActionHandler>

    public init(componentName: String, props: HashMap<String, JsonSerializable>) {
        this._componentName = componentName
        this._props = props
        this._actions = HashMap<String, String>()
        this._handlers = HashMap<String, ActionHandler>()
    }

    public func getComponentName(): String { this._componentName }

    public func on(eventName: String, h: ActionHandler): ClientComponentNode {
        let id = nextHid()
        this._actions[eventName] = id
        this._handlers[id] = h
        this
    }

    public func render(): IComponent { this }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("type").writeValue("client:${this._componentName}")
        w.writeName("props").writeValue(this._props)
        w.writeName("actions").writeValue(this._actions)
        w.endObject()
    }

    public func collectHandlers(out: HashMap<String, ActionHandler>): Unit {
        for ((id, h) in this._handlers) { out[id] = h }
    }
}

// ============ IslandNode — wasm island 占位节点 ============
//
// 服务端只渲染占位（名称/id/props/可选 fallback），容器内部 DOM 归 island 所有；
// JS 壳负责加载、挂载、props 更新与卸载。

public class IslandNode <: IComponent {
    public let _name: String
    public let _props: HashMap<String, JsonSerializable>
    public let _src: String
    public let _fallback: Option<IComponent>
    public let _instanceId: String
    public let _refName: String
    // 逻辑 action 名 → 稳定 handler id（expandTree 生成，随节点下发到前端）
    public let _actions: Option<HashMap<String, String>>
    // handler id → ActionHandler（expandTree 后为稳定 id；展开前 key 为逻辑 action 名）
    public let _handlers: Option<HashMap<String, ActionHandler>>

    public init(
        name: String,
        props!: HashMap<String, JsonSerializable> = HashMap<String, JsonSerializable>(),
        src!: String = "",
        fallback!: Option<IComponent> = None,
        instanceId!: String = "",
        refName!: String = "",
        actions!: Option<HashMap<String, String>> = None,
        handlers!: Option<HashMap<String, ActionHandler>> = None
    ) {
        this._name = name
        this._props = props
        this._src = src
        this._fallback = fallback
        this._instanceId = instanceId
        this._refName = refName
        this._actions = actions
        this._handlers = handlers
    }

    public func render(): IComponent { this }

    /// 返回带实例 id 的副本（expandTree 在路径确定后调用；空 id 时用路径派生）
    public func withInstanceId(id: String): IslandNode {
        IslandNode(this._name, props: this._props, src: this._src, fallback: this._fallback, instanceId: id, refName: this._refName,
            actions: this._actions, handlers: this._handlers)
    }

    public func ref(name: String): IslandNode {
        IslandNode(this._name, props: this._props, src: this._src, fallback: this._fallback, instanceId: this._instanceId, refName: name,
            actions: this._actions, handlers: this._handlers)
    }

    /// 注册一个逻辑 action：island 内 `bridge.action("name", params)` 会映射到服务端 ActionHandler。
    public func on(name: String, handler: ActionHandler): IslandNode {
        let hs = HashMap<String, ActionHandler>()
        match (this._handlers) {
            case Some(m) => for ((k, v) in m) { hs[k] = v }
            case None => ()
        }
        hs[name] = handler
        IslandNode(this._name, props: this._props, src: this._src, fallback: this._fallback, instanceId: this._instanceId, refName: this._refName,
            actions: this._actions, handlers: Some(hs))
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("type").writeValue("island:${this._name}")
        w.writeName("id").writeValue(this._instanceId)
        w.writeName("props").writeValue(this._props)
        if (this._src != "") { w.writeName("src").writeValue(this._src) }
        if (this._refName != "") { w.writeName("ref").writeValue(this._refName) }
        match (this._actions) {
            case Some(a) => if (a.size > 0) { w.writeName("actions").writeValue(a) }
            case None => ()
        }
        match (this._fallback) {
            case Some(fb) =>
                w.writeName("fallback")
                fb.toJson(w)
            case None => ()
        }
        w.endObject()
    }

    public func collectHandlers(out: HashMap<String, ActionHandler>): Unit {
        match (this._handlers) {
            case Some(m) => for ((k, v) in m) { out[k] = v }
            case None => ()
        }
        match (this._fallback) {
            case Some(fb) => fb.collectHandlers(out)
            case None => ()
        }
    }
}

public func island(
    name: String,
    props!: HashMap<String, JsonSerializable> = HashMap<String, JsonSerializable>(),
    src!: String = "",
    fallback!: Option<IComponent> = None,
    refName!: String = ""
): IslandNode {
    IslandNode(name, props: props, src: src, fallback: fallback, refName: refName)
}

func doCloneActionMap(m: HashMap<String, String>): HashMap<String, String> {
    let c = HashMap<String, String>()
    for ((k, v) in m) { c[k] = v }
    c
}

func doCloneHandlerMap(m: HashMap<String, ActionHandler>): HashMap<String, ActionHandler> {
    let c = HashMap<String, ActionHandler>()
    for ((k, v) in m) { c[k] = v }
    c
}
