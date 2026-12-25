# 仓颉全栈框架设计文档 —— 企业级服务端驱动 UI 系统

> v1 方向与范围见 [v1-design.md](v1-design.md)；宿主桥与共享层见 [host-bridge-design.md](host-bridge-design.md)。

## 1. 背景与目标

### 1.1 背景
企业级管理端应用通常具有以下特点：
- 业务逻辑复杂，数据敏感性高，需要严格的权限控制。
- 首屏速度和 SEO 不是核心关注点。
- 交互密集（表单、列表、审批流程），但并发量不高。
- 传统方案（如 SPA）将大量逻辑放在前端，导致前端代码臃肿、安全风险大、维护成本高。

### 1.2 目标
设计并实现一个**纯仓颉服务端驱动的 UI 框架**，核心目标：
- 所有 UI 组件渲染、业务逻辑、状态管理全部在仓颉服务端完成。
- 前端仅作为轻量级渲染终端（接收组件树 JSON -> 渲染 DOM，发送 action -> 更新局部 DOM）。
- 不依赖任何 JavaScript 引擎，不使用 Node.js 生态。
- 提供类似 Next.js 的开发体验（`@Page` 宏路由、Server Actions）。
- 支持 Sass/CSS 预处理器，通过仓颉宏 + 外部二进制编译器实现编译时处理。
- 支持实时推送能力（WebSocket）。

## 2. 整体架构

```text
┌──────────────────────────────────────────────────────────────┐
│                         浏览器                                │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  轻量渲染器 (~2.5KB JS)                                 │  │
│  │  - 首屏：HTTP GET 获取完整 HTML + 初始组件树 JSON        │  │
│  │  - 交互：WebSocket 发送 action，接收 patch               │  │
│  │  - 绑定事件，发送 action 到服务端                        │  │
│  │  - 接收 patch 并更新 DOM                                 │  │
│  │  - 发送 mount/unmount ACK                                │  │
│  └──────────────────────────┬─────────────────────────────┘  │
└─────────────────────────────┼────────────────────────────────┘
                    ┌──────────┴──────────┐
                    │ HTTP (首屏)          │ WS (交互/推送)
                    └──────────┬──────────┘
┌─────────────────────────────▼────────────────────────────────┐
│                     仓颉 HTTP/WS 服务                         │
│  ┌─────────────┐  ┌──────────────┐  ┌──────────────────────┐ │
│  │  路由管理器    │  │  WS 会话     │  │  会话管理器           │ │
│  │  (@Page 宏)   │  │  - 升级/消息  │  │  - Session 生命周期   │ │
│  │  编译时注册    │  │  - action 路由│  │  - 组件树缓存          │ │
│  └──────┬──────┘  │  - patch 发送 │  │  - TTL 淘汰           │ │
│         │         └──────┬───────┘  └───────────┬──────────┘ │
│         ▼                ▼                      ▼            │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │              页面组件 & 服务端组件库                      │ │
│  │  - 组件实现 Component 接口                              │ │
│  │  - render() 返回 Component 树（VNode/TextNode 等）     │ │
│  │  - 生命周期：onMount / onUpdate / onUnmount             │ │
│  │  - 样式通过 @importCSS 宏处理                           │ │
│  └─────────────────────────────────────────────────────────┘ │
│                              │                                │
│                              ▼                                │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │  Signal 响应式状态 + Diff & Patch 引擎                   │ │
│  │  - Signal 自动追踪依赖，变更时触发 reRender               │ │
│  │  - GranularPatch 强类型 patch（AttrPatch/SubtreePatch）  │ │
│  │  - 前端颗粒 diff + subtree replaceChild                  │ │
│  │  - AppState 跨页面 session 级状态                        │ │
│  │  - patch 通过 WS 推送到前端                              │ │
│  └─────────────────────────────────────────────────────────┘ │
└──────────────────────────────────────────────────────────────┘
```

## 3. 核心模块设计

### 3.0 设计理念：路由·状态·UI 一体化

仓颉没有现有框架生态，因此不采用前端领域"路由库 + 状态管理库 + UI 框架"的分层拼装模式，而是将三者合并为一套语言层级的统一抽象。

**为什么可以一体化**：
- 服务端驱动的模式下，"前端三件套"在后端没有物理分层的必要——路由是组件注册，状态是类字段，Action 是 lambda 型回调，它们天然属于同一个 class。
- 一体化后，一个页面就是一个 `@Page` class，所有逻辑集中在一个地方，降低认知负担，提升重构安全。

**设计原则**：

| 传统前端范式 | 本框架方案 | 优势 |
|-------------|-----------|------|
| React Router | `@Page` 宏 | 编译时校验，无运行时路由匹配开销 |
| Redux / Pinia | `var` 字段 + `ReRender` | 零样板代码，类型天然安全 |
| React Component | `Component` 接口 | 生命周期服务端可控，前后端时序一致 |
| API Route / Handler | `getActions()` + lambda | 无需反射，显式注册，编译安全 |

### 3.1 组件契约 —— `Component` 接口

所有树节点的统一抽象。`struct` 和 `class` 均可实现此接口。

```cangjie
public interface Component <: JsonSerializable {
    // ——— 用户必须实现 ———
    func render(): Component

    // ——— 生命周期，默认空实现 ———
    func onMount(ctx: LifecycleContext): Unit {}
    func onUpdate(ctx: LifecycleContext): Unit {}
    func onUnmount(ctx: LifecycleContext): Unit {}
    func onError(ctx: ErrorContext): Unit {}

    // ——— 框架内部方法 ———
    func reRender(): Unit {
        SignalTracker.pendingRender = true
    }

    func renderWithScope(): Component {
        SignalTracker.enterScope({ => this.reRender() })
        let tree = this.render()
        SignalTracker.exitScope()
        tree
    }

    func getActions(): HashMap<String, ActionHandler> {
        HashMap<String, ActionHandler>()
    }

    // ——— 默认序列化（内部类型各自覆盖） ———
    func toJson(w: JsonWriter): Unit {
        match (this) {
            case v: VNode => vnodeToJson(v, w)
            case t: TextNode => textNodeToJson(t, w)
            case f: FragmentNode => fragmentNodeToJson(f, w)
            case e: EmptyNode => emptyNodeToJson(e, w)
            case _ => ()
        }
    }

    // ——— 收集 action handler（递归遍历子节点） ———
    func collectHandlers(out: HashMap<String, ActionHandler>): Unit {
        match (this) {
            case v: VNode => vnodeCollectHandlers(v, out)
            case _ => ()
        }
    }
}
```

**设计说明**：
- `render()` 是唯一必须实现的方法。
- 所有生命周期方法提供默认空实现，最小化样板代码。
- `renderWithScope()` 包装 render，自动注册 Signal 依赖追踪。
- `reRender()` 设置 pendingRender 标志，延迟到 `sendPatch` 统一处理。
- `toJson` 默认实现通过 match 分发到具体类型的序列化逻辑。
- `collectHandlers` 默认实现处理 VNode，其他类型无 handler。

### 3.2 虚树类型体系

采用**一个 `Component` 接口涵盖所有树节点**的设计。内部具体类型（VNode、TextNode、FragmentNode、EmptyNode）都是 `Component` 的实现，用户通过标签辅助函数使用，不直接接触。

```text
Component (interface)     ← 唯一的树节点接口
├── VNode                 ← HTML 元素（div/span/button…）
├── TextNode              ← 文本
├── FragmentNode          ← 多子节点平铺展开
├── EmptyNode             ← 不渲染占位
└── UserPage (class)      ← 用户实现
```

```cangjie
public struct VNode <: Component {
    _tag: String                                    // "div" / "span" / "button"
    _attrs: Option<HashMap<String, String>>
    _children: Array<Component>                      // 子节点可以是任何 Component
    _key: Option<String>
    _actions: Option<HashMap<String, String>>        // action 名到 handler ID 的映射
    _handlers: Option<HashMap<String, ActionHandler>> // handler ID 到 lambda 的映射

    public func render(): Component { this }
    // toJson: {type, attrs, actions, children}
    // collectHandlers: 遍历自身 _handlers + 递归子节点
    // 链式方法：onClick / className / bind / style / attr / children / key
}
```

```cangjie
public struct TextNode <: Component {
    _text: String
    public func render(): Component { this }
    // toJson → {"type":"text","attrs":{"text":"..."}}（兼容前端）
}
```

```cangjie
public struct FragmentNode <: Component {
    _children: Array<Component>
    public func render(): Component { this }
    // toJson → {"type":"fragment","children":[...]}
    // 前端展开 children，不产生自身 DOM
}
```

```cangjie
public struct EmptyNode <: Component {
    public func render(): Component { this }
    // toJson → {"type":"empty"}
    // 前端跳过
}
```

**类型演变**（相对于旧版 `ComponentNode` struct）：
- `ComponentType` 枚举 → `VNode._tag: String`
- `ComponentType.Text` hack → `TextNode`
- 新增 `FragmentNode`（多子节点平铺）
- 新增 `EmptyNode`（条件渲染占位）
- `_children` 类型从 `Array<ComponentNode>` 改为 `Array<Component>`

### 3.3 页面与组件定义

页面通过 `@Page` 宏声明路由路径。所有组件实现 `Component` 接口。

```cangjie
// 无状态组件
public struct Card <: Component {
    let title: String
    let content: String
    public func render(): Component { ... }
}

// 有状态业务页面
@Page["/order/[id]"]
public class OrderPage <: Component {
    var order: OrderData
    public func render(): Component { ... }
    public func getActions(): HashMap<String, ActionHandler> { ... }
}

// 组件库组件
public func Button(label: String, kind: String, …): Component {
    // 内部通过 button() / text() 等辅助函数构建
}
```

**标签辅助函数**（全部通过命名参数 `!` 支持默认值）：

```cangjie
public func div(children: Array<Component>, attrs!: Option<Attributes> = None, …): Component
public func button(children: Array<Component>, …): Component
public func text(content: String): Component
public func span(children: Array<Component>, …): Component
public func input(attrs!: Option<Attributes> = None, …): Component
// … h1 / h2 / h3 / p / form / a / ul / li / image / cssStyle
```

所有辅助函数返回 `Component`（内部是 VNode/TextNode），调用方无需关心具体类型。

### 3.4 路由与导航

采用 **`@Page` 宏声明 + 编译时注册**，替代文件路径映射。宏在每个 `@Page` class 定义后追加 Token 序列，生成 `RouteRegistry.global().register(path, factory)` 调用。

`RouteRegistry` 是全局单例，提供 `register` 和 `create` 方法。动态路由使用 `[id]` 语法，`RouteEntry.doMatch()` 解析参数。

#### 3.4.1 路由守卫

**守卫声明**：`@Page` 宏第三个参数传守卫函数，守卫签名 `(HashMap<String, String>) -> Bool`，`context` 来自 Session。

```cangjie
@Page["/admin", "管理后台", { ctx => ctx.get("role") == Some("admin") }]
class AdminPage <: Component { ... }
```

### 3.5 Diff & Patch 引擎

采用 **GranularPatch 强类型系统**：diffTree 根据节点类型分发，生成 `AttrPatch`（字符串值变更）或 `SubtreePatch`（子树结构变更）。

#### 3.5.1 GranularPatch 枚举

```cangjie
public enum GranularPatch {
    | AttrPatch(AttrPatchEntry)      // 属性/文本内容变更
    | SubtreePatch(TreePatchEntry)   // 子树结构变更（add/replace/remove）
}

public struct AttrPatchEntry {
    let op: String       // "replace" | "remove"
    let path: String     // JSON Pointer，如 "/children/0/attrs/class"
    let value: Option<String>
}

public struct TreePatchEntry {
    let op: String       // "replace" | "add" | "remove"
    let path: String     // JSON Pointer，如 "/children/2/children/0"
    let tree: Option<Component>  // 子树（add/replace 时携带）
}
```

#### 3.5.2 diffTree 算法

```cangjie
func diffTree(old: Component, new: Component, path: String): ArrayList<GranularPatch>
    match (old, new):
        case (o: VNode, n: VNode) =>
            if (o._tag != n._tag || o._key != n._key) =>
                SubtreePatch("replace", path, Some(new))
            // attrs diff
            // children diff（递归）
        case (o: TextNode, n: TextNode) =>
            AttrPatch("replace", "${path}/attrs/text", Some(n._text))
        case (o: FragmentNode, n: FragmentNode) =>
            diffChildren(o._children, n._children, path)
        case (_, _) =>
            SubtreePatch("replace", path, Some(new))
```

diff 跳过 `_actions` 比较——handler ID 每次 render 重新生成，但不需要通知前端变更。

#### 3.5.3 消息序列化

```cangjie
public struct CombinedPatchMsg <: JsonSerializable {
    let attrs: Array<AttrPatchEntry>     // 属性/文本变更
    let trees: Array<TreePatchEntry>     // 子树结构变更
    // kind: "patch"
}
```

```json
{"kind":"patch","attrs":[{"op":"replace","path":"/children/0/attrs/text","value":"2"}],"trees":[{"op":"add","path":"/children/1/children/0","tree":{...}}]}
```

前端分两条路径处理：`applyStrPatches`（attrs）和 `applyTreePatches`（trees），结构变更用 `replaceChild` 保留焦点。

#### 3.5.4 结构变更 fallback

`SubtreePatch` 中 `tree` 字段携带完整子树，前端直接用 `renderSubtree` 创建 DOM 后 `replaceChild`。无需 fallback 到全树替换。

### 3.6 Server Actions

Action 通过 WS 消息传输。组件通过 `getActions()` 注册 action 回调，或通过 `onClick` 链式方法在渲染时注册 handler。

```cangjie
public type ActionHandler = (ActionContext) -> PatchResult

public struct ActionContext {
    let sessionId: String
    let context: HashMap<String, String>
    let params: HashMap<String, String>
    let router: Router
    let pushFn: (Array<PatchEntryMsg>) -> Unit     // 主动推送
    let sessionStates: HashMap<String, AppState>
}
```

**action handler 注册流程**：
1. `onClick(h: ActionHandler)` 在 `_handlers` 中注册 handler
2. 首次渲染时 `collectHandlers` 收集到 `state.handlers`
3. 前端点击按钮后发送 action name（即 handler ID）
4. 服务器 `dispatchAction` 在 `state.actions` / `state.handlers` 中查找
5. 执行 handler，返回 `PatchResult.ReRender` → `sendPatch`

**双向数据绑定**通过 `WS bind` 消息走同一套 handler 系统：
- `bind<T>(signal)` → 生成 bind ID → 在 `_handlers` 中注册 setter handler
- 前端 `input` 事件 → debounce 300ms → WS bind → handler 执行 `signal.set()`

### 3.7 实时推送 (WebSocket)

#### WS 交互流程

```
客户端 → 服务端: {"type":"connect","sessionId":"..."}
服务端 → 客户端: {"kind":"connected"}
服务端 → 客户端: {"kind":"patch","attrs":[],"trees":[{"op":"replace","path":"","tree":<tree>}]}
客户端 → 服务端: {"type":"ack","event":"mount"}
客户端 → 服务端: {"type":"action","name":"_h5","params":{}}
服务端 → 客户端: {"kind":"patch","attrs":[{"op":"replace","path":"/children/0/attrs/text","value":"1"}],"trees":[]}
```

**协议消息类型**：

| kind | 方向 | 用途 |
|------|------|------|
| `connected` | 服务端→客户端 | WS 连接确认 |
| `patch` | 服务端→客户端 | 增量更新（attrs + trees） |
| `fullTree` | 服务端→客户端 | 页面导航整树替换 |
| `push` | 服务端→客户端 | action 内 `ctx.push` 主动推送 |
| `title` | 服务端→客户端 | 更新 document.title |
| `deny` | 服务端→客户端 | 导航被守卫拒绝 |

### 3.8 样式系统：`@importCSS`

#### 核心类型

```cangjie
public struct CssModule {
    let map: HashMap<String, String>
    // map: {"card": "card_a1b2c3", "title": "title_a1b2c3"}
    public func get(name: String): String
}
```

#### 使用方法

```cangjie
let css = @importCSS("style.css")
func cls(name: String): String { css.get(name) }

div([], attrs: Some(HashMap([("class", cls("card"))])))
```

`@importCSS` 宏在编译时读取外部 CSS/SCSS 文件，sass 编译（.scss），类名 hash scope 后：① 追加写入编译期汇总文件 `public/css/bundle.css`；② 随返回值给出 `"_css"` 全文。业务侧把全文交给 `App.addCSS` 即可，框架按承载方式自动交付（HTTP 走 `/_cjxt/css/{hash}.css` 路由，无 HTTP 则内联 `<style>`）。`@sass` 宏已废弃，统一使用 `@importCSS`。

Element Plus 组件库样式走**同一条通道**：EP 原始 SCSS 由 `scripts/build-css.sh` 编译成 `public/css/element-plus.css`，再经 `@EmbedString` 在编译期嵌入二进制，`UseComponent()` 把它交给 `addCSS`。EP 使用全局 BEM 类名（不走 `@importCSS` 的 hash 流程）。

**不要用 `config.cssBundle` / `config.componentsCss` + `serveStatic` 加载样式**：那条通道与 `addCSS` 重复，且只在 HTTP 下成立（`file://` 承载时绝对路径资源取不到，样式静默全丢）。

### 3.9 前端轻量渲染器

原生 JavaScript（约 2.5KB），支持 HTTP 首屏 + WS patch 双通道。

**核心方法**：
- `renderTree(node, parentEl)` — 递归创建 DOM
- `renderSubtree(node)` — 创建单个子树的 DOM（用于 `replaceChild`）
- `navigateTo(parts, parent)` — 按 path 导航到目标元素
- `applyStrPatches(attrs)` — 应用属性/文本变更到 DOM
- `applyTreePatches(trees)` — 应用子树结构变更（`replaceChild`/`insertBefore`/`removeChild`）
- `attachBind(el)` — 绑定 input/blur/enter 事件
- `handleMsg(msg)` — 按 kind 分发消息
- `loadNewPage(msg)` — 导航整树替换

**节点类型处理**：

| type | 处理 |
|------|------|
| `text` | `createTextNode` |
| `fragment` | 递归展开 children，不创建自身 DOM |
| `empty` | 跳过 |
| `style` | `createElement('style')` + `textContent` |
| 其他（div/span/…） | `createElement(type)` + 属性 + 事件 + 子节点 |

### 3.10 生命周期管理

| 方法 | 触发条件 |
|------|---------|
| `render()` | 首次加载 / action 返回 `ReRender` |
| `onMount` | `startSession` / `servePage` / `applyNav` 时在 render 前调用 |
| `onUpdate` | patch 推送到前端后，前端 ack 触发 |
| `onUnmount` | 页面跳转 / WS 断开 |
| `onError` | action 方法抛出异常 |

**注意**：
- `onMount` 在 HTTP 首屏 + WS 导航时均调用，确保组件状态一致性
- mount ack 不再触发 `onMount`（防止状态覆盖）
- 导航时先 `onUnmount` 旧页面，再 `onMount` 新页面

### 3.11 响应式状态管理（Signal / AppState）

框架提供四层状态管理。**先看这张表再选类型** —— 选错层级的典型后果是
「状态莫名其妙串了」或「改了界面不动」（两者都是作用域选错，不是框架故障）。

| 层级 | 类型 | 作用域 | 谁管生命周期 | 适合场景 |
|------|------|--------|--------------|----------|
| 局部状态 | `var` 字段 | Component 实例 | 组件 | 表单输入、临时变量 |
| 响应式状态 | `Signal<T>` | 由定义位置决定（见 §3.11.1 的生存期表） | **你** | 需要自动追踪变更的状态 |
| Session 级状态 | `AppState` 接口 | Session（跨导航持久、跨会话隔离） | **框架** | 用户信息、每会话购物车 |
| 会话上下文 | `SessionContext` 接口（默认实现 `SessionContextState`） | 每会话唯一 | 框架 | 渲染期判断登录态/角色（鉴权权威仍是 `Session.context`） |

#### 3.11.1 Signal\<T\>

```cangjie
public class Signal<T> {
    func get(): T         // 读取 + 自动追踪（render 中调用时发现依赖）
    func set(v: T)        // 写入 + 触发所有订阅者
    func update(fn: (T) -> T)  // 函数式更新
    func subscribe(fn: () -> Unit)
}
```

**自动依赖追踪**（`SignalTracker`）：

```cangjie
public class SignalTracker {
    static var scopeStack = ArrayList<() -> Unit>()
    static var pendingRender: Bool = false
    static var execMutex = Mutex()

    static func enterScope(cb: () -> Unit): Unit    // push 到 scopeStack
    static func exitScope(): Unit                      // pop
    static func currentSub(): Option<() -> Unit>       // scopeStack 栈顶
}
```

`renderWithScope()` 包装了 scope 生命周期：

```cangjie
func renderWithScope(): Component {
    SignalTracker.enterScope({ => this.reRender() })
    let tree = this.render()           // Signal.get() 将 this.reRender 注册到 Signal
    SignalTracker.exitScope()
    tree
}
```

- `Signal.get()` 检查 `currentSub()`，存在则添加到订阅列表
- `Signal.set(v)` 更新值 + 遍历调用所有订阅者
- 订阅者 `reRender()` 只设 `pendingRender = true`，不做其他操作
- `sendPatch()` 清 `pendingRender` + 重新 render + diff + 发送

##### ⚠️ Signal 的生存期：由**定义位置**决定，不是由类型决定

这是最容易踩错的地方。`Signal<T>` 本身没有生命周期管理，它能活多久完全看
它被存在什么对象上。

| 定义位置 | 实际存活 | 说明 |
|---|---|---|
| 页面组件的**实例字段** | **整个 WS 会话** | 看似只有一次请求，实际不是：HTTP 首渲建的 session 会被随后的 WS 连接沿用，页面实例是同一个。只有当页面**整页重新加载**（新 HTTP 请求 → `sessions.create` 新实例）才重置 |
| `AppState` 的字段 | 整个 session（跨导航、跨整页刷新） | 框架按会话注入，`statesInitialized` 守卫保证不重建 |
| 函数内局部变量 / `render()` 里 new | **一次渲染** | 下一帧就是新对象，值必然丢 |
| **包级 `let`** | **进程存活期** | 所有会话共享 —— 这是"全局"的唯一写法 |

**关键结论**：把 Signal 放在页面实例字段上**是有效的**（WS 交互能持续累加），
不需要为了"跨请求"就一律塞进 AppState。判据是：

> **这个状态该不该跨浏览器标签页共享？**
> 该 → 包级 `let`（配 `Computed` 做派生）；不该、但要跨导航 → `AppState`；
> 只在本页面内、刷新可丢 → 页面实例字段。

**反例（会让人误判为"框架 bug"）**：用原生 `<form method="post">` 做整页提交时，
每次请求都会 `sessions.create` 新建页面实例 —— 页面字段上的 Signal 必然重置。
这时不是 Signal 不能用，而是**那条路径本来就会换实例**。要保留状态就得改走 WS action。

#### 3.11.2 并发与线程模型

**完整分类见 [`docs/concurrency-model.md`](concurrency-model.md)（单一出处）**，这里只给索引。

cjxt 的并发执行体：HTTP 请求协程（stdx 协程池）、WS 连接协程、推送 flush 协程、
巡检协程、业务自起协程。它们可能同时访问同一份框架状态，故按「该串行化还是该隔离」
分成四类：

| 类 | 名称 | 状态 | 机制 |
|---|---|---|---|
| **A** | 执行上下文 | scope/collector/batch/untracked 栈、渲染捕获 | `ThreadLocal` |
| **B** | 共享可变状态 | `ReactiveNode.subs`、`dirtyComponents`、`PushCoalescer` | 每实例一把 `Mutex` |
| **C** | 会话拓扑 | `SessionManager` 的会话表 | 16 分片 + 每片 `ReadWriteLock` |
| **D** | 会话执行序 | `Session.renderLock`（handler 执行与渲染） | 每会话一把 `Mutex` |

判据一句话：**回答「我这一轮在干什么」→ A；一份被多方共享的数据 → B；
「哪些会话存在」→ C；「某会话内部的执行顺序」→ D**。

##### 曾经的缺陷（2026-10 修复，值得记住）

1. **执行上下文被放进静态变量**（原 A 类不该共享的）：A 执行体 `enterScope` 后、
   B 执行体 `exitScope` 弹掉 A 的栈帧 → 组件登记到**错误的会话** → `notify`
   调空指针 → **SIGSEGV**。
2. **订阅表无保护**：`get()` 订阅与 `set()` 通知跨线程并发 → `ArrayList`
   内部结构改坏 → **SIGSEGV**。
3. **渲染捕获被覆盖**：`sendPatch` 的捕获三步不总在同一把锁内
   （HTTP 首渲、推送合并、各会话 renderLock 并发）→ 本会话捕获为空 →
   adopt 把刚渲染的新组件当旧组件 dispose → 该会话更新**静默丢失**。
4. **会话表裸 HashMap**：一边遍历一边增删 → 进程**卡死**（迭代器迷路）。

修复要点：前两类第 1/3 条改 `ThreadLocal`；第 2 条加锁；第 4 条分片加读写锁。
`notify` 一律「锁内取快照、锁外回调」——回调里会再进来 subscribe，持锁会自锁。

**回归用例**：`src/concurrency_race_test.cj`（3 例）、
`src/session_manager_concurrency_test.cj`（2 例）。都做过变异验证
（回退修复即红），确认不是空转。

**对使用者的影响**：不需要自己加锁，框架已保证 `Signal` 的读写与订阅管理线程安全。
但**写进 Signal 的业务对象**若被多线程改写，其内部一致性仍由调用方负责。

##### 关于 `Store<S>`（已移除）

早期有一个 `Store<S>`（`Signal` 的薄封装，只提供 `set(updater)`）。它的问题是
**能力被 `Signal` 完全覆盖且更弱**：未实现 `Readable`，因此**传不进任何组件的
`bind()`**；也没有 `compare`（相等性去重）、`unsubscribe`、直接 `set(值)`。
全仓仅 4 处单测引用、零业务使用，已于 2026-10 移除。

跨组件共享状态直接用**包级 `Signal`**（要派生就配 `Computed`）：

```cangjie
let globalCount = Signal<Int64>(0)              // 包级 → 所有会话共享
let globalDouble = Computed<Int64>({ => globalCount.get() * 2 })
// 任意组件 render 里读，set 后自动标脏
```

#### 3.11.3 AppState 接口

```cangjie
public interface AppState {}    // 空标记接口
```

**注册**：通过 `App.state<T>()` 编译时注册工厂，每个 session 独立实例。

```cangjie
App()
    .state<CartState>({ => CartState() })
    .host("0.0.0.0").port(8080).serve()
```

**访问**：Action handler / onMount 中 `ctx.getState<T>()`。

#### 3.11.4 SessionContext（会话上下文的响应式视图：接口 + 默认实现）

`Session.context`（uid/username/isAdmin/token）是**鉴权权威存储**：路由守卫
（`resolveGuard(path, HashMap)`）与 `ActionContext.getContext()` 读的都是它。但它
本身是裸 HashMap——渲染期读不到、变化也订阅不到。框架用一个**接口 + 默认实现**
把这层视图接出来：

```cangjie
public interface SessionContext {              // 框架契约，应用可实现替换
    func get(key: String): Option<String>      // render 作用域内读 → 订阅上下文变化
    prop raw: HashMap<String, String>          // 权威 map（框架持有，约定只读）
    func onContextChanged(): Unit              // 框架在 登录/登出/令牌恢复 后调用
    func subscribe(fn: () -> Unit): Int64

    // 默认实现：按需覆写
    func has(key: String): Bool
    func snapshot(): HashMap<String, String>   // 副本，不订阅
    prop isAdmin: Bool
    prop uid: Int64
    prop username: String
    prop token: String
}

public class SessionContextState <: SessionContext { /* 默认实现：共享 map + 版本信号 */ }
```

- **每会话唯一 → 按接口类型持有**：`Session.sessionContext: Option[SessionContext]`。
  不像一般 `AppState` 需要按类型名索引，因此**不需要反射**——注册用泛型约束
  `App.sessionContext<T>(factory) where T <: SessionContext`，工厂被收窄成接口类型。
- **取用**：`LifecycleContext.getSessionContext()`（页面 onMount 取引用）、
  `ActionContext.getSessionContext()`（handler 里类型化访问）。
- **写入方**：`ActionContext.setContext`（登录/登出）与令牌恢复（`App.restoreToken`），
  写完后调 `onContextChanged()` → 订阅它的页面组件被标脏 → 走标准重渲染/补丁链路。
- **恢复后重渲**：WS 带 token 重连时，`resumeSession` 在守卫 deferred 分支之外**再**
  补一次就地重渲（`rerenderInPlace`），否则公开页首屏「未登录」版本会被原样沿用。
- **页面写法**（如 cjreg「登录后才显示管理入口」）：`onMount` 取
  `ctx.getSessionContext()`，**在 `render()` 里**读 `isAdmin`（属性，无括号）——
  就地重渲不重跑 `onMount`，不要只在 onMount 缓存快照。
- **换实现**：`.sessionContext<MyContext>({ m => MyContext(m) })`。自定义实现可加
  类型化访问器、审计钩子等；**响应式要自己保证**（`get()` 读信号、`onContextChanged()`
  写信号），只做纯读实现则登录/恢复后不自动重渲。
- **边界**：抽象的是**视图与通知**，不是存储——权威存储始终是 `Session.context`
  （守卫签名 / `ActionContext.getContext()` / `AuthHooks` 都是 HashMap）。
- **外部模块**：`App.getSession(sid).getContext()` 返回上下文副本（防越权篡改）。

### 3.12 数据绑定

#### 核心 API

```cangjie
public func bind<T>(signal: Signal<T>): Component where T <: ToString & JsonDeserializable<T>
```

`bind()` 链式方法：
1. 生成 bind ID（`_b1`, `_b2` …）
2. 在 VNode `_attrs` 中添加 `data-bind-id` 属性和 `value` 属性
3. 在 `_handlers` 中注册 setter handler：
   - 从 `ctx.params["value"]` 取 JSON 字符串
   - `JsonReader` 反序列化为 `T`
   - `signal.set(parsed)` 更新状态
   - 返回 `ReRender`

#### 前端行为

- 渲染时设 `value="${signal.get()}"` + `data-bind-id` 属性
- 监听 `input` 事件（debounce 300ms）→ WS bind
- `blur` / `Enter` 立即发送
- patch 阶段不覆盖编辑中的 input（`data-bind-dirty` 标记）

**注意**：当前使用 `el.value = value` 而非 `setAttribute("value", value)` 更新 input 的 value，确保 property 同步。

### 3.13 组件库

**源码位置**：`src/components/`（包 `cjxt.components`）

**风格**：Element Plus BEM 类名，样式通过 Element Plus 原始 SCSS 编译为独立 CSS 文件提供，不走 `@importCSS` hash。

**阶段划分**：

| Stage | 组件 | 状态 |
|-------|------|------|
| Stage 1 | Button | ✅ 完成 |
| Stage 1 | Row/Col/Card/Divider/Tag/Badge/Space/Icon/Link/Text/ButtonGroup | ❌ |
| Stage 2 | Input/InputNumber/Switch/Radio/Checkbox/Select/Slider/Rate + Form | ❌ |
| Stage 3 | Table/Progress/Avatar/Empty/Descriptions/Statistic/Result | ❌ |
| Stage 4 | Dialog/Drawer/Tooltip/Popover/Dropdown/Tabs/Collapse/Pagination… | ❌ |

详见 `docs/component-library-plan.md`。

## 4. 技术选型

| 模块 | 技术方案 |
|------|----------|
| HTTP 服务 | `tang` 框架（内置 WS 支持） |
| WebSocket | tang `ctx.upgrade()` + 自研 WS 循环 |
| 路由 | `@Page` 宏 + 编译时 `RouteRegistry` 注册 |
| JSON 序列化 | `stdx.encoding.json.stream` |
| 响应式系统 | `Signal<T>` + `SignalTracker` 自动追踪 |
| Session 级状态 | `AppState` 接口 + `TypeInfo.of<T>()` 反射注册 |
| Diff & Patch | `GranularPatch` 强类型 + `CombinedPatchMsg` 双数组 |
| 样式预处理 | `@importCSS` 宏（支持 Sass），EP 样式单独编译 |
| 前端渲染器 | 原生 JS (~2.5KB) |
| 会话存储 | 内存 `HashMap` + TTL 淘汰 |

## 5. 实施路线图

### Phase 1: 最小可行产品（MVP）✅
- [x] 定义 `Component` 接口及生命周期方法
- [x] 实现 `ComponentNode` 定义及序列化（旧 struct，已演进为 `Component` 接口体系）
- [x] 实现 `@Page` 宏
- [x] 实现 HTTP + WebSocket 服务（tang）
- [x] 实现前端渲染器

### Phase 2: Action 与 Patch ✅
- [x] WebSocket 全链路
- [x] Server Actions
- [x] 后端 diff 算法（已演进为 `GranularPatch` 强类型）
- [x] 会话基础管理

### Phase 3: 生命周期与导航 ✅
- [x] 生命周期事件触发
- [x] 导航机制
- [x] CSS 宏

### Phase 4: 增强特性 ✅
- [x] `@importCSS` 宏 + CssModule
- [x] WS 主动推送（`ctx.push`）
- [x] 路由守卫
- [x] WS 断线重连与 session 恢复
- [x] 应用配置（title、favicon、cssBundle、componentsCss）

### Phase 5: 响应式系统 ✅
- [x] `Signal<T>`（`Store<S>` 已于 2026-10 移除：能力被 Signal 覆盖且接不进 bind）
- [x] SignalTracker 自动依赖追踪 + `renderWithScope`
- [x] `AppState` 接口 + `ctx.getState<T>()`
- [x] 数据绑定 `bind<T>()`

### Phase 6: 颗粒 Diff 与 Patch ✅
- [x] `GranularPatch` 强类型枚举（AttrPatch / SubtreePatch）
- [x] `CombinedPatchMsg` 双数组序列化
- [x] 前端 applyStrPatches + applyTreePatches
- [x] subtree replaceChild 保焦点

### Phase 7: 组件库（进行中）
- [ ] Stage 1 布局组件（Button 已完成）
- [ ] Stage 2 表单组件
- [ ] Stage 3 数据展示组件
- [ ] Stage 4 交互组件

### Known Issues
- [ ] `readField` 多遍字符串解析统一为单次 JSON 解析（#7）
- [ ] Component-level 脏标记跳过不变子树 diff（#8）
- [ ] execMutex / scopeStack session-local 改造（#9）
- [ ] 前端颗粒 diff 时 attachBind 事件解绑/重绑（#10）

## 6. 风险与应对

| 风险 | 影响 | 应对措施 |
|------|------|----------|
| 仓颉宏 I/O 限制 | 无法在宏中安全读写文件 | 采用构建脚本分离方案 |
| `dart-sass` 二进制依赖 | 部署需携带额外文件 | 提供下载脚本，容器化时打包 |
| 会话内存占用 | 活跃会话多导致 OOM | TTL 淘汰 |
| handlers map 累积 | 长期运行 handler 数量增长 | 后续实现 LRU 淘汰或弱引用 |

## 7. 总结

本框架的核心创新点：
- **全栈仓颉**：从后端逻辑、组件渲染、样式编译到构建工具，统一使用仓颉语言。
- **Signal 响应式 + 颗粒 patch**：自动依赖追踪 + 强类型 patch 枚举 + 前端子树替换。
- **编译时样式系统**：通过 `@importCSS` 宏实现 Sass 支持且零运行时开销。
- **单 `Component` 接口**：所有树节点统一为 `Component`，简化用户心智模型。
- **Next.js 类开发体验**：`@Page` 宏路由、Server Actions 等现代范式。
