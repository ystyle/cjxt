# wasm island DOM / Host 桥设计

> 状态：设计草案（2026-12-29），配合 [wasm island 演进计划](wasm-island-plan.md) 使用。
> 目标：说明 cjxt 的 wasm island 如何访问 DOM、事件、WS 服务端方法；为什么不直接复用 web-sys/webjs-rs 一类 Rust 绑定。

## 1. 结论

不能直接复用 Rust 的 `web-sys` / `wasm-bindgen`（或你提到的同类 webjs-rs 绑定）：它们是 Rust 编译器 + wasm-bindgen ABI + Rust 生成 glue 的组合，产物不能链接进 cjcj 编译的仓颉 wasm。

但可以**借鉴 web-sys 的分层思想**：

1. 仓颉侧提供一层手写、最小子集的 typed DOM 绑定（类似 `web-sys` 的 `Element`/`Document` 类型）
2. 浏览器侧由一个**专门的 island host JS** 负责：wasm 加载、生命周期、事件委托、WS 调用转发、DOM 事件桥、资源清理
3. DOM 操作留在本地；WS 只负责“服务端方法调用 / patch / action”，由 JS 壳持有，不进入 wasm 内部

不是把整个 `web-sys` 搬过来，也不是复用它的 JS glue；我们只做 cjxt island 需要的 DOM 子集和 cjxt 自己的 host 桥。

## 2. 为什么不能复用 web-sys / webjs-rs

| 对比项 | Rust web-sys / wasm-bindgen | cjxt / cjcj |
|---|---|---|
| 语言 ABI | Rust `wasm-bindgen` 生成的 ABI 和 JS glue | cjcj `@JS` / `@JSExport` 的仓颉 wasm ABI |
| DOM 绑定 | 由 WebIDL 生成全量 Rust 类型 | 需要仓颉声明，手写最小 DOM 子集 |
| 事件回调 | Rust 闭包经 wasm-bindgen 表格转发 | 函数类型参数仍不能跨 cjcj FFI（0.0.8 实测报 `arguments type of CFunc must be instantiated with CType`），必须 JS 桥 + 导出函数 |
| WebSocket | 可各自实现 | 由 cjxt 现有 JS 壳持有；wasm 只通过 host 桥请求调用 |
| 体积/依赖 | Rust 工具链、wasm-bindgen、生成产物 | 独立 cjcj island 产物，不进入 cjxt 主构建链 |

`web-sys` 只解决 DOM；cjxt 的 wasm 还需要 island 生命周期、事件表、WS `call/result`、服务端 patch/props 更新；这些都不在 web-sys 里。

当前 cjcj 0.0.8 已验证/确认的能力：

- `Option<foreign class>` 可编译（#959 修复）
- `foreign interface` 作参数已修复（#957）
- foreign class 作参数也可编译（实测 `foreign func listen(el: Element, ...)` 通过）
- **函数类型参数仍跨不过 FFI 边界** → 事件不能直接 `addEventListener(type, closure)`
- `-O2` 下 String 参数/返回 `@JSExport` 已修复（#956）
- `wasm32-js` 仍无 `std.reflect`

## 3. 总体分层

```text
服务端 cjxt
  IslandNode / props / call registry / patch / push
        ▲
        │ WebSocket（由 JS 壳持有）
        ▼
JS 壳 / island-host.js
  - 加载 wasm 模块、实例化 island
  - 版本/实例管理、props 更新、destroy
  - DOM 事件监听（事件委托 / handler 表）
  - host.call → WS call 帧 → 等待 result → 调 wasm 导出
  - requestAnimationFrame / timer / ResizeObserver 等宿主能力
        │  @JS 导入 / @JSExport 导出
        ▼
Cangjie island（cjcj wasm32-js）
  cjxt_dom：Element / Document / Canvas 等最小 typed 绑定
  cjxt_island：mount/update/event/call 回调、状态与组件代码
```

关键边界：

- **DOM 访问在 wasm**：通过 `cjxt_dom` 的 typed `@JS` 声明直接操作浏览器 DOM；不把所有 DOM 操作都变成 JSON 命令
- **事件在 JS 注册、在 wasm 处理**：JS 监听 DOM 事件，调用 wasm 导出的事件入口；wasm 内部维护 handler 表
- **WS 在 JS 壳**：wasm 不实现 WebSocket/重连/鉴权；只调用 `host.call`
- **服务端 view 树不进入 island 内部**：island 是 opaque subtree；父树只传 props/生命周期

## 4. 仓颉侧 DOM 绑定 `cjxt_dom`

### 4.1 声明方式

使用 cjcj 的 `@JS[global] foreign class` / `foreign interface` / 类型化声明，只在 island 包里维护，不放进 cjxt 主包。示例（实际只声明需要的成员）：

```cangjie
@JS[global]
public foreign class Element {
    public mut prop id: String
    public mut prop className: String
    public mut prop textContent: String
    public mut prop value: String
    public mut prop scrollTop: Float64
    public mut prop scrollLeft: Float64
    public func setAttribute(name: String, value: String): Unit
    public func removeAttribute(name: String): Unit
    public func appendChild(child: Element): Element
    public func removeChild(child: Element): Element
    public func getBoundingClientRect(): DOMRect
    public func focus(): Unit
    public func blur(): Unit
}

@JS[global]
public foreign class Document {
    public func createElement(tag: String): Element
    public func createTextNode(text: String): Element
    public func querySelector(selector: String): Option<Element>
}

@JS[global, getter, name: "document"]
foreign func getDocument(): Document
```

原则：

- 只封装 island 真正会用到的 DOM 子集；不抄全量 WebIDL
- 返回可空节点用 `Option<Element>`（0.0.8 已可编译）
- 只暴露容器内可操作的元素；不让 island 访问任意全局状态/宿主能力
- 不在 Cangjie 侧重新实现浏览器 DOM 语义；类型只是薄包装
- 需要新 API 时按需加声明，不一次性铺开

### 4.2 典型使用

```cangjie
let root = getDocument().querySelector("#window-1")
match (root) {
    case Some(el) =>
        let title = getDocument().createElement("div")
        title.className = "window-title"
        title.textContent = "聊天窗口"
        let _ = el.appendChild(title)
    case None => ()
}
```

DOM 的几何读取（`getBoundingClientRect`）返回 `DOMRect` 包装，避免把整个 JS 对象当 `Any` 传递。

### 4.3 事件：不跨 FFI 传闭包

cjcj 0.0.8 的 FFI 仍不支持函数类型参数，因此不能写：

```cangjie
// 不可行：函数类型参数过不了 CFunc
element.addEventListener("click", { e => ... })
```

改为**handler id + JS 事件桥**：

1. Cangjie island 创建元素时，为需要监听的事件分配一个 `handlerId`（进程内自增 `Int32`）
2. 通过 host 桥注册：`hostListen(el, eventName, handlerId)`（foreign class 参数可传）
3. JS 桥在真实元素上 `addEventListener`，事件发生时调用 wasm 导出：

```cangjie
@JSExport
public func islandOnEvent(instanceId: Int32, handlerId: Int32, payloadJson: String): Int32
```

4. Cangjie 在 handler 表里找到闭包并执行；返回 `Int32` 标志位（如 bit0 = preventDefault，bit1 = stopPropagation）
5. JS 桥按标志位调用 `event.preventDefault()` / `stopPropagation()`

事件 payload JSON 统一约定了最小字段（`type`、`targetHandle`、`clientX/Y`、`key`、`value` 等），不使用泛型对象跨边界。动态列表/委托场景通过元素上的 `data-cjxt-node` token 定位目标。

高频事件（`pointermove`、`scroll`、`resize`）由 JS 桥按 rAF 合并，只把最新状态送给 wasm；需要每一帧精度的拖拽直接在 wasm 帧循环里读取当前坐标。

## 5. JS island host 桥

### 5.1 全局入口

`window.cjxtIslandHost`（名字可再定，概念与 spike 的 `cjxtIslandHost` 一致）由 cjxt JS 壳注入；wasm 通过 `@JS[global: "cjxtIslandHost"] foreign func` 调用。它只提供受控能力，不是任意 JS eval。

基础接口：

| JS host 方法 | 作用 |
|---|---|
| `hostListen(el, event, handlerId)` | 在 island 拥有的元素上注册事件，事件触发时回调 wasm 导出 |
| `hostUnlisten(el, event, handlerId)` | 移除监听 |
| `hostSetTimeout(instanceId, timerId, ms)` / `hostClearTimeout` | 浏览器定时器；到期回调 wasm 导出 |
| `hostRequestFrame(instanceId, frameId)` / `hostCancelFrame` | rAF；回调 wasm 导出 |
| `hostCall(instanceId, requestId, method, argsJson)` | 请求服务端方法（走 WS `call` 帧） |
| `hostCancel(instanceId, requestId)` | 取消进行中的 call |
| `hostAction(instanceId, name, paramsJson)` | 兼容现有 action 派发（可选；优先 call） |
| `hostLog(level, message)` | 调试日志（仅在开发/调试模式记录） |

注意：接口参数里的 `Element` 是 `@JS` foreign class；`String`/`Int32`/`Float64` 等是值类型。**不传函数类型**。

### 5.2 DOM 事件入口

JS 桥在每类事件触发时按 handler 表调用导出的 wasm 函数：

```cangjie
@JSExport
public func islandOnEvent(instanceId: Int32, handlerId: Int32, payloadJson: String): Int32

@JSExport
public func islandOnFrame(instanceId: Int32, frameId: Int32): Unit

@JSExport
public func islandOnTimer(instanceId: Int32, timerId: Int32): Unit
```

JS 侧伪代码：

```js
function dispatchEvent(instanceId, handlerId, event) {
  const payload = compactEventPayload(event);
  const flags = mod.exports.islandOnEvent(instanceId, handlerId, payload);
  if (flags & 1) event.preventDefault();
  if (flags & 2) event.stopPropagation();
}
```

### 5.3 WS 调用桥

**WS 连接和重连只属于 JS 壳**；wasm 不认识 WebSocket：

```text
wasm: host.call(instanceId, requestId, "orders.search", argsJson)
  -> JS host 发送 {"type":"call","id":42,"method":"orders.search","args":[...]}
  -> 服务端执行 @ClientCallable，返回 {"kind":"result","id":42,"ok":true,"value":...}
  -> JS 壳按 requestId 找到 instance，调用 wasm: islandOnCallResult(instanceId, 42, true, valueJson)
  -> wasm 内 pending callback 表执行对应回调
```

对应导出：

```cangjie
@JSExport
public func islandOnCallResult(instanceId: Int32, requestId: Int32, ok: Bool, payloadJson: String): Unit

@JSExport
public func islandOnCallChunk(instanceId: Int32, requestId: Int32, payloadJson: String): Unit
```

约定：

- 入站用 `type`（与 action/bind/navigate 一致），出站用 `kind`（与 connected/patch/push 一致）；`result` 是出站帧，因此是 `kind:"result"`
- `requestId` 由 Cangjie 侧生成（PoC 用 `Int32` 自增，服务端协议 `id` 是 JSON 数字），在实例内唯一；JS 壳维护 `requestId → instance` 路由
- 连接断开/超时/取消时，JS 壳用 `ok=false` 的 result 结束 pending，错误 JSON 为 `{"code":"...","message":"..."}`
- 取消：客户端发 `{"type":"cancel","id":42}`；服务端回 `result`（`ok:false`，`error.code="cancelled"`），并丢弃迟到的正常结果
- 流式调用先 `islandOnCallChunk` 多次，最终 `islandOnCallResult` 结束
- 服务端在 `call` 分发时重新鉴权，不能信任 island 传入的上下文
- `islandOnCallResult` 只处理数据；权威页面更新仍通过标准 WS patch/push

#### 5.3.1 阶段 3 实现约定（2026-12-29）

- 服务端节点：`IslandNode(name, props, src, fallback, refName, instanceId)` 序列化为
  `{"type":"island:<name>","id":"island:children/0","props":{...},"src":"/poc/adapter.js","fallback":{...},"ref":"..."}`；
  `id` 由 `expandTree` 在路径确定后派生（默认 `island:root` / `island:children/...`，显式 id 保留）
- JS 壳包装：`.cjxt-island`（`data-cjxt-island`/`-id`/`-ready`/`-error`）内含 fallback 容器与 mount 容器；
  fallback 在加载中/失败时可见，挂载成功后隐藏；挂载失败保留 fallback 并打 `data-cjxt-island-error`
- loader：`window.CJXT.registerIsland(name, mountFn | {load, mount})`，或节点 `src` 动态 `import()`；
  `mount(container, props, bridge)` 返回 `{update(props), destroy()}`（可异步）
- bridge：`call(method, args, opts) -> Promise<value>`、`cancelPending()`、`log(...)`、`sessionId`/`instanceId`；
  `CangjieUI.call` 维护 requestId pending 表，`result` 帧解析/拒绝，超时发 `cancel`，WS 断开时 `rejectPendingCalls('connection_lost')`
- wasm host 导入：`hostListen(instanceId, el, event, handlerId)`、`hostCall(instanceId, requestId, method, argsJson)`、`hostLog(message)`；
  PoC 每个 island 实例使用独立 wasm 模块实例（模块 URL 带 `?instance=N`），全局 host 按 `instanceId` 分发
- 卸载：`reconcileChildren` 替换/删除、`applyTreePatches` 替换、`loadNewPage` 清空、`disposeTeleports`/`removeTeleportTarget` 都会调用 `destroyIslandsIn`，先取消该 island 的 pending call 再 `instance.destroy()`

### 5.4 生命周期导出

JS 加载器负责实例化 wasm 模块并调用：

```cangjie
@JSExport
public func islandInit(instanceId: Int32, propsJson: String): Unit

@JSExport
public func islandUpdate(instanceId: Int32, propsJson: String): Unit

@JSExport
public func islandDestroy(instanceId: Int32): Unit
```

实现上 v1 可以先**每个 island 实例化一个 wasm 模块实例**（模块编译结果可缓存），instanceId 只作为桥路由标识；之后若一个页面 island 很多、内存吃紧，再改为共享 runtime + wasm 内实例表，JS 桥的接口保持不变。

JS 壳在 `islandDestroy` 时同时：

- 移除该实例的全部事件监听、timer、rAF
- 释放 DOM 引用
- 取消 pending call 并拒绝结果
- 从容器中移除 island 根节点

### 5.5 props 更新

服务端 island 节点只携带 `name`、`props`（以及可选 `key`/`class`）；父级 `patch` 更新该节点时：

- 如果 props 变化且 island 已挂载：JS 调用 `islandUpdate(instanceId, propsJson)`
- 如果节点被替换/删除：调用 `islandDestroy(instanceId)` 后按普通节点处理
- island 内部节点**不经过服务端 VNode patch**

初始渲染时服务端可以输出一个 fallback/骨架，JS 在 island 就绪后替换容器内部；未加载成功时保留 fallback，不把空白页甩给用户。

## 6. 与现有 cjxt 协议/壳的衔接

### 6.1 Island 节点

服务端可以复用/扩展 `ClientComponentNode` 的思路，新增 island 节点（具体类型名后续定）：

```json
{"type":"island","name":"DesktopWindow","id":"w-1","props":{"title":"聊天"}}
```

JS 渲染器遇到 `island`：

1. 创建容器节点并保留 fallback 子节点
2. 通过 loader 加载/实例化 island 模块
3. 调用 `islandInit`
4. 后续 props 更新走 `islandUpdate`

### 6.2 与 patch/reconcile 的关系

- 父级仍然按现有 keyed reconcile 处理 island 占位节点的增删改
- 父级替换容器时先 `islandDestroy`，再移除 DOM
- island 内部 DOM 变化不会通知服务端；只有显式 `host.call` / `host.action` 才产生协议帧
- 这是“不透明子树”的关键：避免服务端对 island 内部节点做 patch 导致覆盖

### 6.3 与 cjui / cjtauri / file:// 的关系

不要求 island 直接依赖 WS：

- Web 模式：JS host 的 `hostCall` 走浏览器 WebSocket
- cjui/cjtauri 模式：同一 host 接口由适配器转发到宿主的 invoke/event 通道
- island 只依赖“host.call 发请求、结果回调”的抽象

因此 DOM 桥与传输桥是两层；WS 只是 Web 模式下的 host 传输实现，不影响 DOM 绑定复用。

## 7. 安全与资源约束

- island 代码是应用的受信任代码（和现有 JS 客户端组件同级，不是第三方任意上传脚本）；服务端方法仍必须做鉴权
- JS 桥只暴露必要的宿主能力；不提供 `eval`、任意全局访问、任意 URL 请求
- DOM 事件只对 island 容器内元素开放（具体到实现时通过 root 校验）
- CSP 需允许 `wasm-unsafe-eval`（或等价的 wasm 加载策略）；资源自托管、不走 eval
- wasm 加载失败/运行 trap：JS 壳捕获，保留 fallback，记录错误，不让整个页面崩溃
- 事件监听、timer、rAF、pending call 必须在 destroy 时清理，防止重复挂载泄漏

## 8. 性能策略

- DOM 操作走 typed `@JS` 直接调用，不用 JSON 包装每一次属性读写
- 高频事件（pointermove/scroll/resize）由 JS 桥按 rAF 合并；每帧只给 wasm 最新状态
- 局部状态（拖拽、焦点、滚动）不逐次过 WS；只在提交点 call/action
- 先用 benchmark 验证：DOM 调用次数、单次跨界耗时、首屏加载、wasm 体积
- 如果某个场景属性更新特别多，再评估 `DomBatch`/命令缓冲；不在第一版预先增加复杂度

## 9. 与旧 spike 的差异

旧 `spike/cjcj-island`（v0.0.7）已经验证：

- `foreign class Element` / `Document` 可以操作 DOM
- 通过 `cjxtIslandHost.emitAction` 可以把动作送出 island
- 限制：`Option<foreign class>` 不可用、`-O2` 丢 String 导出、函数类型参数不支持、事件靠 JS 桥

本设计的变化：

- 升级到 cjcj 0.0.8 后，用 typed `Element` + `Option<Element>` 编写更自然
- 不再用 `emitAction` 临时 POST；改为 JSON `call` 帧
- 增加 island 生命周期/props/destroy、handler 表、call pending 表、资源清理
- 事件和定时器统一由 JS host 桥管理
- 只维护 `cjxt_dom` 子集，不试图复刻整个浏览器 DOM

## 10. 实施前待确认

- DOM 类型是放在独立的 `cjxt_dom` 包，还是作为 `cjxt_island` 内的子模块（建议独立，便于复用/测试）
- island 模块 v1 每实例一个模块实例，还是直接做共享 runtime（建议先每实例，接口带 instanceId 以便后续切换）
- 事件 payload 的字段名与目标 token 规则
- `host.call` 的 requestId 类型（建议 Int64）和错误 JSON 结构
- 是否需要一个轻量的 `requestAnimationFrame` Cangjie 封装，还是全部走 host 桥
- 与现有 `ClientComponentNode` 的节点类型/字段命名统一方案
