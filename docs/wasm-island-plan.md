# cjxt wasm island 演进计划

> 状态：计划草案（2026-12-29）
> 方向：服务端驱动 + WS 主通道 + wasm 增强组件；不走 Leptos 式全客户端 hydration/SPA。
> 关联：[v1 设计](v1-design.md)、[宿主桥与共享层](host-bridge-design.md)、[Signal 属性设计](signal-api-design.md)、[客户端组件设计](plans/2026-06-26-client-component-design.md)

## 1. 背景

cjxt 当前主线是：服务端渲染组件树 + WebSocket patch/action；客户端是轻量 JS 渲染器；客户端组件（Tooltip/Popover/Popconfirm）走 `ClientComponentNode`，行为由 JS 注册。

问题是复杂的客户端交互仍然很弱：星链（atelier-starline）这类桌面式 UI 需要窗口拖拽、缩放、z-order、焦点管理、文件面板、复杂表格、富文本/画布等本地高频状态，JS 客户端组件逐项补成本高、体验和复用都受限。

cjcj v0.0.8（2026-12-28）修复了此前的四个阻断缺陷（#956/#957/#958/#959），并且 `cjxt_shared` 已用 `wasm32-js -O2` 编译通过，说明可以用仓颉写**客户端组件本地逻辑**。但 `wasm32-js` 仍没有 `std.reflect`，cjxt 已把共享层去除 reflect 依赖。

本文规划的是：**用 wasm 做 island（局部客户端运行时），继续保留 WS 服务端驱动；并在 WS 上增加类型化/自动化的服务端方法调用。**

## 2. 目标与非目标

### 目标

- 让需要本地高频交互的组件用仓颉 + wasm 实现，补齐 JS 客户端组件能力
- 保留服务端权威状态、服务端鉴权、页面树/补丁/action 现有模型
- 保留 WS 作为唯一客户端连接：补丁、推送、action、上传、岛调用都走同一连接
- 提供自动调用服务端方法的开发体验：编译期生成类型化客户端 stub，不依赖运行时反射
- 以星链为第一个真实试点，验证性能、体积、开发体验后再决定产品化范围

### 非目标

- 不做 Leptos 式整页客户端响应式/hydration/SPA
- 不把整个页面树搬进 wasm，不做 wasm 全量渲染器
- 不替换 WS 为 HTTP JSON-RPC/REST
- 不要求所有组件 wasm 化；Button/Input 等简单组件继续服务端渲染/JS
- 不让 cjxt 主包、主构建链、发版流程强依赖 cjcj
- 不在 v1 阶段把 wasm 放进默认发布链

## 3. 架构

```text
服务端 cjxt（官方 Cangjie 工具链）
  页面树 / 业务状态 / 鉴权 / 路由 / patch / action / call 分发
        ▲
        │ WebSocket（补丁 + action + call/result + 推送）
        ▼
JS 客户端壳（小、稳定）
  WS 连接/重连、patch reconcile、事件委托、portal、refs、Island 宿主加载器
        │
        ├─ Server-rendered 组件：服务端 VNode + 现有 JS 行为
        ├─ JS-enhanced 组件：现有 ClientComponentNode
        └─ Wasm Island：本地状态机 / 本地 DOM / 高频交互
             通过 JS 薄桥访问 DOM，通过 WS 的 call/action 回服务端
```

### 3.1 三种组件模式

| 模式 | 例子 | 渲染归属 | 状态归属 |
|---|---|---|---|
| Server-rendered | Button、Text、表单基础控件 | 服务端 VNode | 服务端 |
| JS-enhanced | Tooltip、Popover、简单下拉 | 服务端 VNode + JS 行为 | 服务端 |
| Wasm Island | 桌面窗口、复杂表格、富文本、画布、文件面板、图表 | island 自己拥有容器内部 DOM | 本地临时 UI 状态；业务数据在服务端 |

Wasm Island 建议作为**不透明子树**：

- 服务端渲染 island 占位节点（含 island 名称、实例 id、props）
- 客户端加载 wasm 后接管容器内部 DOM；服务端不再对 island 内部节点打 VNode 补丁
- 服务端更新通过 props 下发；island 卸载/替换由父树 patch 触发清理
- 父级布局、路由、权限、兄弟组件仍由服务端树管理

这样可以避免“服务端 VNode 树 vs wasm 自己 DOM”两套渲染互相覆盖；也保留 island 内部直接操作 DOM 的性能优势。

### 3.2 状态边界

- 服务端是权威：业务数据、权限、持久化、跨用户一致性
- wasm 只持有临时 UI 状态：拖拽中的位置、焦点、z-order、滚动、编辑器未提交缓冲、画布临时视图
- 高频本地事件（pointermove、滚动、输入法组合、拖拽）不逐次过 WS
- 只在语义提交点发 action/call：开始/结束拖拽、提交搜索、保存编辑、选择变化等
- 需要更新权威数据时，island 调用服务端方法；服务端通过标准 patch/push 更新页面

## 4. WS 协议扩展

### 4.1 继续保留的现有帧

- `connected` / `error` / `patch` / `push` / `fullTree` / `title` / `deny` / `auth`
- 入站 `action` / `bind` / `navigate` / 上传 / DOM 命令等保持现有语义

### 4.2 新增 `call` / `result`（服务端方法调用）

客户端 → 服务端：

```json
{"type":"call","id":42,"method":"orders.search","args":["牛奶",1]}
```

服务端 → 客户端：

```json
{"kind":"result","id":42,"ok":true,"value":[...]}
```

错误：

```json
{"kind":"result","id":42,"ok":false,"error":{"code":"forbidden","message":"..."}}
```

可选：

- `cancel`：客户端 → 服务端 `{"type":"cancel","id":42}`，支持长任务取消（PoC 已实现协议级取消：抢占结果结算权并丢弃迟到结果）
- `stream`：流式返回 `{"kind":"stream","id":42,"value":...}`，最后以 `result` 结束
- `connected` 的 capabilities 声明（如 `call-v1` / `island-v1`），老客户端忽略未知字段即可

原则：

- 入站沿用 `type`（与 action/bind/navigate 一致），出站沿用 `kind`（与 connected/patch/push 一致）；旧客户端 switch 忽略未知 `kind`
- `id` 在会话内唯一，支持并发/乱序结果；超时和取消由客户端发起
- `call` 的鉴权、守卫、session context 复用当前 WS 会话；服务端必须重新校验，不信任客户端
- `call` 的结果只返回数据；权威页面更新仍走已有 patch/push，避免两个更新路径
- 连接断开时未完成的 call 返回 `connection_lost`；只有幂等方法才允许自动重试
- 与现有 `action` 并存：`action` 是“元素事件 → 已注册 handler”，`call` 是“岛/客户端 → 具名服务端方法”

## 5. 自动调用服务端方法

### 5.1 服务端声明

```cangjie
@ClientCallable["orders.search"]
public func searchOrders(ctx: ActionContext, keyword: String, page: Int64): ArrayList<Order> {
    // 可以读会话、鉴权、查询存储；失败时抛异常或返回错误
    ...
}
```

约束：

- 只暴露显式标注的 `@ClientCallable` 方法；不自动导出所有 public
- Cangjie 属性宏用方括号调用（`@ClientCallable["name"]`）；当前 PoC 只支持顶层函数
- 参数支持 `String` / `Int64` / `Float64` / `Bool`；返回值需实现 `JsonSerializable` 或为 `Unit`
- 方法内抛 `CallException(code, message)` 得到结构化错误；其它异常统一归一为 `internal_error`，不向客户端泄漏内部细节
- 方法名/命名空间显式声明，服务端注册表校验重名
- `ActionContext` 由服务端注入，不由客户端传
- 参数/返回值必须有稳定的 JSON 编解码；不支持传递任意闭包/句柄
- 权限校验在方法内或统一 guard 中做；和现有 action 一样禁止只靠 UI 隐藏

### 5.2 编译期生成

不依赖运行时 reflect：

- 服务端宏生成方法注册表（方法名 → 参数解码 + 调用闭包 + 结果编码）
- 客户端构建生成 wasm 侧类型化 stub：`orders.search(keyword, page) -> Future<ArrayList<Order>>`
- 同时产出 API 版本/hash 清单；连接握手或首次调用时校验，版本不一致给出明确错误

目标调用体验：

```cangjie
let orders = ordersApi.search("牛奶", 1)
```

不需要手写 handler id、隐藏 input 或手拼 JSON；但底层仍是 WS 的 `call` 帧。

### 5.3 与 action 的关系

- 服务端渲染组件的点击/输入事件：继续走 `action`，保持现状
- 岛内部事件：本地处理；需要服务端能力时走 `call`
- 服务端返回 patch：继续按现有链路推送到 JS 壳；island 通过 props 更新

## 6. Island 运行时与 DOM 桥

### 6.1 加载与生命周期

- wasm 模块按需加载；v1 可先每个 island 实例化一个模块实例（模块编译结果缓存），后续再优化为共享 runtime；导出接口带 `instanceId` 以兼容两种方案
- 生命周期：`mount(container, props, bridge)` → `update(props)` → `unmount()`
- 同一 island 实例以服务端生成的 instance id 标识；props 更新/父树替换时能正确定位与销毁
- 加载期间显示占位；加载失败或浏览器不支持时回退到服务端渲染/JS fallback
- wasm 模块和 JS loader 带内容 hash，便于缓存失效

### 6.2 DOM / Host 桥（详细设计见独立文档）

具体接口、事件流、WS 调用桥和生命周期见 **[wasm DOM / Host 桥设计](wasm-dom-bridge-design.md)**。要点：

- **不能复用 web-sys / wasm-bindgen**（Rust ABI 不同），只借鉴其 typed 绑定思路；
- 仓颉侧 `cjxt_dom` 用 cjcj `@JS[global] foreign class` 手写最小 DOM 子集（Element/Document/Canvas 等），直接操作 DOM，不把每次 DOM 读写 JSON 化；
- JS 侧 `island-host.js` 负责 wasm 加载、生命周期、事件监听、rAF/timer、WS `call/result` 转发和资源清理；
- cjcj 0.0.8 仍不支持函数类型参数跨 FFI：事件通过 handler id 表 + JS 桥调用导出函数 `islandOnEvent`；不传闭包；
- WS 只在 JS 壳：wasm 调 `hostCall(instanceId, requestId, method, argsJson)`，JS 发送 `call` 帧，结果再调用 wasm 导出 `islandOnCallResult`；
- v1 每 island 一个 wasm 模块实例（编译缓存），接口统一带 `instanceId`，后续可切共享 runtime；
- island 拥有容器内部 DOM，服务端只通过 props/生命周期交互；高频事件按 rAF 合并，只有语义提交点过 WS

### 6.3 与 cjxt_shared 的关系

- 本地响应式状态可复用 `Signal`/`Computed`/`Effect` 等共享模型，但需先跑运行时验证
- wasm 仍无 `std.reflect`；共享层不得重新引入 reflect、fs、net、tang 依赖
- `cjxt_shared` 是服务端/JS/island 的共同模型层；`cjxt.host` 仍是服务端宿主实现

## 7. 构建与发布边界

- cjxt 主包构建、测试、发版：官方 Cangjie 工具链，不受影响
- cjcj 仅作为 island 的可选工具链；版本固定并在文档记录（当前验证版本 0.0.8）
- island 运行时/WASM 产物单独打包、独立版本（候选包名 `cjxt_island` 或独立工具包），不混入 `cjxt` 主包依赖
- 打包内容：wasm、mjs 适配器、loader、API manifest、LICENSE；避免把源码/文档/测试打进运行时
- CI 分两条：主线官方工具链；可选 cjcj island 构建（不强阻塞主线）
- 用户不启用 island 时不安装 cjcj、不下载 wasm

## 8. 星链试点（第一个真实场景）

候选首个 island：**桌面窗口**（拖拽、缩放、z-order、最小化/关闭），或聊天输入/文件面板。

验收点：

- 拖拽/缩放/焦点切换期间零 WS 往返，本地帧率稳定
- 仅在开始/结束、布局提交、持久化时发 call/action
- 服务端能通过 props 恢复窗口状态；权限/可见性仍由服务端控制
- 刷新/重连后布局本地缓存与服务端状态一致
- 体积（wasm gzip）、首屏启动、内存占用有实测数据
- 打包后能在星链实际页面以 opt-in 方式启用

## 9. 阶段计划

### 阶段 0：前置验证（已完成，2026-12-29）

- cjcj 0.0.8 发布，#956/#957/#958/#959 已修复
- `cjxt_shared` 以 `--target=wasm32-js --output-type=dylib -O2` 编译通过
- 实测 `-O2` 下 String `@JSExport` 可被 Node 调用

### 阶段 1：最小 Island 运行时 PoC（已完成，2026-12-29）

- 代码：`spike/wasm-island-poc/`（独立实验目录，不进入 cjxt 工作区构建/发布链）
- 选型：本地 Counter island（非拖拽窗口），验证本地交互最小闭环
- 已验证：
  - cjxt_shared 的 `Signal` / `Effect` 在 wasm32-js 运行时可用（Effect 订阅 Signal 更新 DOM）
  - typed DOM 绑定：`Element` / `Document` / `Option<Element>`，直接读写 DOM
  - JS host 事件桥：`hostListen(el, event, handlerId)` → wasm 导出 `islandOnEvent`；不跨 FFI 传闭包
  - 生命周期：`islandInit` / `islandUpdate`（props 数字）/ `islandDestroy`；销毁后 reload 可重新挂载
  - Node 运行时探测：`Signal` + `Computed` 在 wasm 中正确计算；浏览器实测 `+1`、`islandUpdate(count=10)`、destroy/reload 全部通过
- 体积（2026-12-29，cjcj 0.0.8，`-O2`，静态链接 cjxt_shared + stdx）：
  - `poc.wasm` 1,617,678 B / gzip 466,590 B / brotli 342,102 B
  - `poc.mjs` 53,160 B / gzip 14,344 B
  - 注意：该数值包含 cjxt_shared 全量与 stdx JSON 链，不能与旧 v0.0.7 的 103KB gzip（仅最小 Counter）直接对比；阶段 2/3 要把体积预算单独设为闸门
- **闸门结论**：运行时闭环已证明；体积仍明显高于现有 JS 客户端（~30KB gzip），暂不产品化，继续做 Phase 2/星链试点再评估


### 阶段 2：WS `call` + `@ClientCallable` PoC（已完成，2026-12-29）

- 协议：入站 `type=call` / `type=cancel`，出站 `kind=result`；共享层 `CallMsg` / `ResultMsg`，契约测试锁定线格式
- 服务端：`CallRegistry` + `@ClientCallable["method"]` 宏；`App.dispatchInbound` 识别 `call`/`cancel`；每次调用独立线程执行（持会话 `renderLock`），按 `id` 关联结果；同 `id` 在飞重复回 `duplicate_id`；`cancel` 抢占结算权并丢弃迟到结果；结果发送失败不影响会话清理
- 会话/鉴权：handler 拿到的 `ActionContext` 携带会话上下文与 `SessionContext`（测试验证 `username` 可见）；框架不做隐式鉴权，方法内自行校验（与 action 一致）
- wasm/JS：`hostCall(instanceId, requestId, method, argsJson)` → JS host WS `call`；`result` 帧 → wasm 导出 `islandOnCallResult(instanceId, requestId, ok, payloadJson)`；JS host 维护 pending 表，默认 3000ms 超时（可配 `window.cjxtIslandConfig.callTimeoutMs`），超时发 `cancel` 并回调 `timeout`；断线回调 `connection_lost` 并 3s 重连
- 端到端：`spike/wasm-island-poc/server/` 最小 cjxt 服务 + `spike/wasm-island-poc/index.html`；agent-browser 实测 `demo.greet` → `hello, world`、`demo.add` → `5`、`demo.forbidden` → `forbidden`、`demo.slow` 默认超时内成功、500ms 超时后迟到结果不覆盖
- 体积（cjcj 0.0.8，`-O2`）：`poc.wasm` 1,636,285 B / gzip 471,080 B / brotli 345,101 B（Phase 1 gzip 466,590 B，+4,490 B）；`poc.mjs` 54,258 B / gzip 14,466 B
- **闸门**：无 `std.reflect` 依赖；新增帧向后兼容（旧客户端忽略未知 `kind`）；失败可恢复（未知方法/参数错/取消后继续调用正常）
- 限制：无 `stream`；取消是协议级 best-effort（不中断正在执行的方法）；每调用一个线程（后续可改线程池/异步）；`@ClientCallable` 仅顶层函数、参数仅基础类型
- 验证：cjxt workspace 468/468（新增 `call_test.cj` 16 例、`call_e2e_test.cj` 1 例、协议契约 2 例、路由重注册 1 例）、tests 包 361/361、examples 构建通过

### 阶段 3：cjxt Island 宿主接入（已完成，2026-12-29）

- 服务端占位：`cjxt_shared` 新增 `IslandNode`（`name` / `props` / `src` / `fallback` / `refName` / `instanceId`）；wire 形状 `{"type":"island:<name>","id":"...","props":{...},"src":"...","fallback":{...},"ref":"..."}`（后三者可选）。`expandTree` 在路径确定后填 id（默认 `island:root` / `island:children/...`，显式 id 保留）；fallback 以合成路径展开以稳定 handler id；`serializeNode` / `collectHandlersFromTree` / `collectRefsFromTree` / `IComponent.toJson` 均已接入
- JS 壳：`CangjieUI` 增加 island 生命周期（`.cjxt-island` 包装：fallback 容器 + mount 容器）
- loader 两种来源：`window.CJXT.registerIsland(name, mountFn|{load,mount})`，或节点 `src` 动态 `import()`（模块导出 `mount(container, props, bridge)`）
- 异步挂载 + 重入保护（卸载后迟到的 mount 立即 destroy）；props 更新走 `instance.update(props)`；挂载失败保留 fallback 并标 `data-cjxt-island-error`，成功标 `data-cjxt-island-ready`
- `destroyIslandsIn` 在 `reconcileChildren` 替换/删除、`applyTreePatches` 替换、`loadNewPage` 清空、`disposeTeleports` / `removeTeleportTarget` 时统一销毁（含 portal 内目标）
- fallback 未挂载时随服务端补丁 reconcile（支持 fallback 里的 action 更新）
- 调用桥：`CangjieUI.call(method, args, opts)` + `result` 帧 pending 表（超时发 `cancel`、断线 `rejectPendingCalls('connection_lost')`）；island bridge 提供 `call` / `cancelPending` / `log`，卸载时取消该 island 的 pending 调用
- wasm 侧：`hostListen(instanceId, el, event, handlerId)`、`islandInit(instanceId, containerId, propsJson)`；每个 island 用独立 wasm 模块实例（`import("./build/poc.mjs?instance=N")`），全局 host 按 instanceId 分发，支持同页多个 island
- 端到端（`spike/wasm-island-poc/server/`，agent-browser）：同页两个 Counter island 独立挂载（0 / 100），本地 +1 互不影响；服务端 props 更新（0→1 / 100→101）；`demo.greet` 经壳 bridge 返回 `hello, world`；toggle 后两个 island 均销毁、重新挂载读到当前 props；Broken island 加载失败保留 fallback，fallback 按钮点击后服务端补丁更新文本；island 包装带 `data-ref="counter-island"`
- CSP：wasm 需要 `script-src ... 'wasm-unsafe-eval'`（spike 服务端已配置）
- 体积（cjcj 0.0.8，`-O2`）：`poc.wasm` 1,638,847 B / gzip 471,644 B / brotli 345,766 B；`poc.mjs` 54,364 B / gzip 14,490 B
- 验证：cjxt workspace 474/474（`island_node_test.cj` 6 例）、tests 包 361/361、examples 构建通过；Phase 2 静态页回归通过
- 限制：island 内部 DOM 不由服务端 patch；fallback 挂载成功后隐藏、服务端不再更新（仅未挂载时 reconcile）；`ref` 只寻址 island 容器（fallback 内 ref 不收集）；每实例独立 wasm 模块（共享 runtime/编译缓存待做）；无 pointermove/rAF 合并

### 阶段 4：星链试点与组件库

- 在星链落地桌面窗口/文件面板/复杂表格等 1-2 个真实组件
- 收集 DX、性能、包体数据，决定是否扩展到组件库
- 只迁移高收益组件；普通组件继续 server-rendered / JS

### 阶段 5：产品化评估

- 决定独立包名/版本/发版节奏
- 是否提供 JS fallback 组件、文档与调试工具
- wasm 仍不进 cjxt 默认发布链；只在明确 opt-in 时启用

## 10. 风险与开放问题

- **体积**：wasm 仍明显大于现有 JS（Phase 3 PoC 约 471.6KB gzip，含 cjxt_shared + stdx；Phase 1 约 466KB gzip；旧 v0.0.7 最小 Counter 约 103KB gzip；JS 约 30KB）；必须设体积预算，不能默认为所有页面加载
- **CSP 与加载**：wasm 需要 `script-src` 允许 `'wasm-unsafe-eval'`；每实例一个 wasm 模块实例带来编译/内存成本，后续评估共享 runtime 与模块编译缓存
- **运行时不完整**：`std.reflect` 仍缺失；`std.sync`/ThreadLocal/多线程在 wasm32-js 下的行为需运行时验证
- **DOM 桥开销**：跨界调用/事件很多时可能抵消 wasm 收益；需批量 API、rAF 节流和性能测试
- **双实现漂移**：island 与 JS/服务端组件要有明确边界和测试，不同时维护两套渲染器
- **cjcj 工具链稳定性**：非官方、版本迭代快；固定版本，主构建链不受影响
- **自动调用安全**：只允许显式注解；服务端必须重新鉴权；防参数注入/重放
- **API 版本**：wasm 与服务端方法清单不一致时的错误提示与兼容策略
- **状态一致性**：本地乐观更新与服务端 patch 冲突的处理规则

开放决策：

- 共享 runtime 还是每组件独立 wasm 模块
- `call` 帧最终命名/版本协商方式
- 是否允许 call 响应直接携带 patch（建议不允许，保持 patch 单一路径）
- `@ClientCallable` 宏的最终签名约定（ctx 注入方式、错误类型、异步/流式）
- 星链优先选择桌面窗口还是文件面板作为首个试点

## 11. 当前事实与参考

- cjxt 1.6.0：`cjxt_shared` 已独立；HostBridge 在 shared；`cjxt` 根包 `public import` 重导出
- cjcj 0.0.8：四个 wasm32-js 阻断缺陷已修复；`cjxt_shared` 编译验证通过（未进发布链）
- 现有 WS 协议：`ConnectedMsg` / `PatchMsg` / `PushMsg` / `FullTreeMsg` / `Action` / `bind` 等
- 阶段 2 已实现：`CallMsg` / `ResultMsg`、`@ClientCallable` 宏、`CallRegistry`、`call`/`cancel` 分发；PoC 服务端在 `spike/wasm-island-poc/server/`
- 阶段 3 已实现：`IslandNode` 占位节点、`expandTree` 路径派生实例 id、JS 壳 island 生命周期与 fallback/错误边界、`CangjieUI.call` 调用桥；PoC 服务端页在 `spike/wasm-island-poc/server/src/main.cj`
- 现有客户端组件：`ClientComponentNode` + `window.CJXT.registerComponent`（适合简单组件，不能替代本地高频运行时）
