# cjxt v1 设计：WS 服务端驱动为主，wasm 客户端组件实验

> 状态：v1 方向决策（2026-12-25）
> 关联：[design.md](design.md)、[宿主桥与共享层设计](host-bridge-design.md)、[无虚拟 DOM 设计](plans/2026-06-18-no-virtual-dom.md)、[客户端组件设计](plans/2026-06-26-client-component-design.md)、[并发模型](concurrency-model.md)、[Signal 属性与修改 API 设计](signal-api-design.md)、[wasm island 演进计划](wasm-island-plan.md)、[wasm DOM / Host 桥设计](wasm-dom-bridge-design.md)
> 上游跟踪：cjcj [#956](https://github.com/cjcj-dev/cjcj/issues/956)、[#957](https://github.com/cjcj-dev/cjcj/issues/957)、[#958](https://github.com/cjcj-dev/cjcj/issues/958)、[#959](https://github.com/cjcj-dev/cjcj/issues/959)

## 1. 结论

- **v1 以 WS 服务端驱动为主**：页面渲染、路由、状态、action、推送、会话都继续走现有的「服务端组件树 + WS patch」链路，客户端仍是轻量 JS 渲染器。
- **cjcj 只作为实验性的客户端组件（island）编译器**：用 `wasm32-js` 把仓颉编译成浏览器可加载的 wasm。它不是 v1 的必需依赖，也不进入 cjxt 主包的构建链。
- **不做两个全量前端分支，也不全量转 wasm**：单代码库、单协议，先保留 WS/JS 作为稳定基线；wasm 只在「需要本地交互的客户端组件」上做增量验证。
- 只有当 wasm island 通过验证、cjcj 的阻断缺陷修复后，才考虑把它从实验升级为可选模式；全客户端 hydration/SPA 留到 v2 或独立模式。

## 2. 定位

cjxt 当前是**服务端驱动 UI**（LiveView 模型），不是 Leptos 的客户端响应式模型：

| 维度 | cjxt v1 | Leptos | Next.js |
|---|---|---|---|
| 首屏 | 服务端渲染 HTML + 内联树 | SSR + hydration | SSR / RSC |
| 交互状态 | 服务端 session + Signal | 客户端 signal/memo/effect | 客户端组件 / 服务端组件混合 |
| 事件路径 | DOM 事件 → WS → 服务端 action → patch | 本地事件直接改状态 | 本地或 Server Action |
| 客户端运行时 | 轻量 JS 补丁渲染器 | Rust → wasm | React bundle |
| 开发体验 | `@Page` 路由、Server Actions、宏/CSS | 组件 + 响应式 + SSR | 路由 + RSC + 生态 |

v1 保留「服务端驱动」的定位，同时继续补 Next.js 类的开发体验（路由、action、SSR）。
「完全对标 Leptos」需要客户端响应式运行时、hydration、islands、客户端路由和 wasm 构建链，属于后续阶段，不是 v1 的目标。

## 3. v1 范围

### 3.1 范围内（v1 验收口径）

- 服务端组件模型：`Component` / `VNode` / `TextNode` / `FragmentNode` / `EmptyNode`、`Signal`、`bind`、生命周期。
- 页面与导航：`@Page` 路由、路由守卫、layout、History/popstate、重定向。
- 交互链路：WS 连接与重连、`action`、`GranularPatch` / `CombinedPatchMsg`、`pushUpdate`、上传（分块 ack 背压）。
- 会话与并发：Session 管理、TTL、每会话执行锁、会话表分片锁（见 [concurrency-model.md](concurrency-model.md)）。
- 客户端渲染器：`public/js/cangjie-ui.js`、keyed reconciliation、表单绑定、滚动/选择/滑块等交互。
- 客户端组件：`@ClientComponent` + `window.CJXT.registerComponent`；Tooltip / Popover / Popconfirm 继续用 JS。
- 资源与承载：`@EmbedString` 内嵌 CSS/JS、`addCSS` / `addJS`、blob 路由、`generateHtmlShell`、自包含 `file://` 壳与 `HostTransport`。
- 组件库与文档站：继续按 Element Plus 口径补齐组件、测试与示例。

### 3.2 明确不在 v1 内

- 用 wasm 重写现有 JS 补丁渲染器。
- 客户端 hydration / 全量 SPA / 离线模式。
- 把 cjcj 作为 cjxt 的构建依赖或发布前置条件。
- 为 wasm 修改现有 WS 协议、action 语义或客户端组件对外契约。

### 3.3 v1 不变量

1. WS 消息格式与字段语义不变；服务端与客户端可独立升级。
2. `@ClientComponent` 的 props / events / methods / destroy 契约不变。
3. 消费方编译、运行 cjxt 不需要 cjcj；wasm 产物是可选静态资源。
4. 任何 wasm 能力都必须可回退到 JS，不能成为唯一实现。
5. 默认 CSP 不因 wasm 放宽；需要 wasm 的页面显式加 `'wasm-unsafe-eval'`。

## 4. v1 架构

```text
浏览器
├─ JS 渲染器 cangjie-ui.js
│  ├─ WebSocketTransport / HostTransport
│  ├─ renderTree / applyTreePatches（keyed reconcile）
│  ├─ 事件委托（click / keydown / keyup / input / paste / scroll）
│  ├─ 表单与交互（autosize / bind / select / slider / rate / splitter / upload）
│  └─ 客户端组件注册表（Tooltip / Popover / Popconfirm，可扩展 JS 组件）
└─ HTTP 首屏 + WS 双向帧
          │
仓颉服务端（tang）
├─ App / Session / SessionManager（TTL、每会话执行锁）
├─ @Page 路由与守卫
├─ Component 树 + Signal 响应式
├─ GranularPatch / CombinedPatchMsg 差分
├─ ActionHandler / Server Actions / pushUpdate
└─ 内嵌资源（CSS/JS blob、上传端点）
```

### 4.1 状态所有权

- **服务端是权威**：业务数据、权限、会话、持久化状态都在服务端。
- **客户端只保留临时 UI 状态**：展开/收起、拖拽中尺寸、输入法组合、滚动位置、上传分块进度。
- 客户端状态变化最终通过 `action` 回到服务端；服务端重新渲染并下发 patch。
- 这条边界同样适用于未来的 wasm island：岛屿内只放临时状态，提交走 Server Action/WS。

### 4.2 客户端组件

v1 的客户端组件全部是 JS：

1. 仓颉侧用 `@ClientComponent` 声明 props / events / methods，生成 `ClientComponentNode`。
2. 组件 JS 通过 `App.addJS` / `@EmbedString` 注册，客户端调用 `window.CJXT.registerComponent(name, class)`。
3. 事件通过标准 action 链路回到服务端（`ClientComponentNode.on()` 使用标准 handler ID）。
4. 组件销毁时 `destroy()` 清理监听器与 DOM。

为了给未来 wasm 留口子，v1 只需要保持**注册边界**稳定：组件名、props JSON、事件/方法、销毁语义。不要在 v1 引入 `@Island` 宏或 hydration 逻辑。

### 4.3 资源与承载

- HTTP 承载：`generateHtmlShell` 输出 CSS/JS 链接 + 内联初始树；资源走 `/_cjxt/css/*`、`/_cjxt/js/*`。
- 自包含承载：`generateSelfContainedShell` 内联全部 CSS/JS，供 `file://` / `HostTransport` 使用。
- 若未来引入 wasm，需要新增二进制资源路由（`application/wasm`）、`include` 清单和自包含内联方案；v1 不做。

## 5. wasm32-js 实验轨道（不阻塞 v1）

### 5.1 为什么是 cjcj

- cjcj 是第三方仓颉自举重写编译器，v0.0.7 提供 `wasm32-js` 目标、`@JS` / `@JSExport`、`stdx.encoding.json`、JSPI、35 个 `std.*` 包。
- 运行时产物是静态 `.wasm` + `.mjs`，消费方不需要安装 cjcj。
- 它的价值在于「让客户端组件用仓颉写」，而不是「把现有补丁渲染器搬到 wasm」。

### 5.2 实测阻断（v0.0.7，2026-12-25，linux-x64-wasm）

| 问题 | 现象 | 影响 | 跟踪 |
|---|---|---|---|
| `-O2`+ 剥离 String 返回的 `@JSExport` | 适配器 `load()` 报 `LinkError: Missing Wasm function`；`-O0/-O1` 正常 | 协议入口基本是 String，目前只能 `-O1` 构建 | [#956](https://github.com/cjcj-dev/cjcj/issues/956) |
| `@JS foreign interface` 作参数类型 | 编译器 CHIR 崩溃：`virtual method offset is unavailable` | DOM 绑定只能全用 `foreign class` | [#957](https://github.com/cjcj-dev/cjcj/issues/957) |
| `async` 导入 String 参数 + String 返回 | sema 报 `invalid sema type on lit_const_expr` | 异步文本读取需放 JS provider 绕开 | [#958](https://github.com/cjcj-dev/cjcj/issues/958) |
| 函数类型参数不支持 | `addEventListener(type, (Event) -> Unit)` 报 CFunc 参数类型错 | 事件必须经 JS 薄桥转成 `@JSExport` 入口 | — |
| 集合返回受限 | `Array<Element>` 不能直接跨边界 | `NodeList` 等需要包装类 | — |
| 标准库缺失 | wasm32-js 无 `std.fs` / `std.net` / `std.process` / `std.reflect` | 不能直接复用服务端 `src/` | — |

体积实测：

| 产物 | raw | gzip |
|---|---:|---:|
| `hello.wasm`（仅 println） | 391,864 B | 106,640 B |
| `hello.mjs` 适配器 | 45,249 B | 13,377 B |
| DOM 探针（`foreign class`，-O1） | 381,786 B | 103,308 B |
| 现有全部客户端 JS（1737 行） | 106,473 B | 30,645 B |

最小 wasm + 适配器 gzip 约 **120 KB**，约为现有客户端 JS 的 4 倍；实际组件还会增加。

### 5.3 其它约束

- **CSP**：Chrome 从 95 起要求 `script-src` 含 `'wasm-unsafe-eval'` 才能编译 WebAssembly；cjxt 默认 CSP 目前没有，未来若用 wasm 必须按页面显式放开。
- **JSPI**：Chrome 137+ / Firefox 153+ / Safari 27+（2026-09 才 Newly Available）；推荐把异步浏览器 API 放在 JS 薄桥，wasm 内保持同步，避免依赖 JSPI。
- **工具链**：cjxt 主包仍用官方 Cangjie 1.1.0；wasm 实验包单独用 cjcj SDK 构建，版本固定。
- **许可证**：cjcj 为 Apache-2.0 with Runtime Library Exception；正式分发前需要确认与 cjxt MIT 的兼容性。

### 5.4 Phase 0 spike（独立分支/独立包）

目标：验证「仓颉写一个 island」端到端可行，不追求全量。

1. 选一个组件（Counter 或 Select）作为 island。
2. 最小 DOM 绑定层（`foreign class`）+ JS 事件桥 + 本地状态 + 提交 action。
3. 服务端渲染占位 HTML + props JSON，客户端 wasm 接管该子树。
4. 实测：首屏延迟、wasm 体积、DOM 跨界调用开销、Chrome 内存、构建时间、调试体验。
5. 产物不进入 v1 发布包；失败则保留 JS 实现，记录结论。

### 5.5 升级门槛

满足以下条件后，才把 wasm island 从实验升为「可选模式」：

- #956 / #957 / #958 修复，`-O2` 可用；
- DOM 绑定层和 JS 薄桥稳定，有基本测试；
- 真实页面上的体积、首屏、GC 停顿可接受；
- 开发者能调试（至少可读的报错和基本 source map/定位）；
- 浏览器基线明确，不依赖实验性 JSPI 也能工作。

## 6. 为什么不做双全量分支，也不全转

- **双全量分支**：两套 DOM/reconcile/协议/组件/e2e 测试，维护成本翻倍，协议容易漂移；cjxt 的测试与组件库规模不支持两份对等实现。
- **全量转 wasm**：当前 wasm 被三个缺陷卡住、体积约 4 倍、无 DOM 绑定库、仍需 JS 薄桥；现有 WS/JS 已经服务真实场景，全转是高风险回归。
- **重写补丁渲染器没有收益**：它只有 68 KB，是服务端树的远程执行器；用 wasm 重写后架构仍是 LiveView，只是更重。
- **WS 与 wasm 不是对立轴**：WS 是传输层，wasm 是客户端运行时；真正要决定的是「这次交互的状态归服务端还是客户端」。

## 7. 路线图

| 阶段 | 内容 | 出口条件 |
|---|---|---|
| **v1.0** | WS 服务端驱动为主；JS 客户端组件；组件库与文档；修当前稳定性问题 | v1 验收清单通过；消费方不依赖 cjcj |
| **v1.x（实验）** | 抽共享协议层；island spike；跟踪 cjcj 缺陷；可选实验开关 | spike 结论 + 升级门槛 |
| **v2 / 独立模式** | 客户端响应式运行时（signal/memo/effect）、hydration、islands、客户端路由、全客户端模式 | 真实需求 + wasm 生态成熟 |

共享层（VNode/协议/序列化/diff 数据）可以先抽，但**不在 v1 阻塞项**；它同时服务服务端与未来客户端。注意 `src/component.cj` 依赖 `std.reflect`，共享层需要去掉反射。

宿主桥（ClientTransport / HostBridge / HostContext / HostSignal）的边界、cj-tauri 与 cordis 两个适配方向、以及 cjui 的 legacy 定位见 [host-bridge-design.md](host-bridge-design.md)。

## 8. v1 工作项

- [x] Dialog/Drawer 叠加 z-index 管理器（master 已有 `src/z_index.cj`）。
- [x] 浮层 append-to-body：Dropdown / MessageBox / Cascader / DatePicker / TimePicker / ColorPicker（客户端 teleport：portal + 占位节点 + 锚点定位；用例 `src/components/teleport_test.cj`）。
- [x] 保持 WS 协议与客户端组件契约稳定，补回归用例：`src/ws_protocol_contract_test.cj` 6 例（出站帧 kind/字段形状）、`src/components/client_component_test.cj` 5 例（@ClientComponent props/类型/actions 与 handler 接线）。
- [x] 产出宿主桥/共享层设计（[host-bridge-design.md](host-bridge-design.md)）。
- [x] 按设计先落宿主桥：`HostBridge` 接口在 `cjxt_shared`，`HostContext`/`HostSignal` 在 `cjxt.host`（见 [host-bridge-design.md](host-bridge-design.md)）。
- [x] 模型层第一步：新建 `cjxt_shared` 独立包并迁出 `Signal`/`Computed`/`Effect`/`SignalTracker`（`cjxt` 根包 `public import cjxt_shared.*` 重导出，`cjxt.*` 导入不变；`cjxt_shared` 仅依赖 std.collection/std.sync）。
- [x] 模型层后续：VNode/Component/action/session_context/dom 协议迁入 `cjxt_shared`；`AppState` 改为「注册序号 key + 运行时类型匹配」去 `std.reflect`（无需静态 key）；RenderContext 的会话相关部分保留 `cjxt`。产品版本 1.6.0（`public import` 重导出保留 `cjxt.*` 导入）。
- [x] 迁移 yggdrasil 的 `PluginContext`/`PluginSignal` 到 `HostContext`/`HostSignal`（atelier-yggdrasil `f7fa922`）：二者变薄门面，`YggdrasilHostBridge` 经 cordis `subscribeLocal` 扇出并按订阅 id 退订；修「同 session 同事件退订误删兄弟」「事件在 pushUpdate 闭包内更新」两个问题。
- [x] 在独立分支做 cjcj island spike（Counter）：`spike/cjcj-island`（`f28574c`）——DOM 绑定 + JS 事件桥 + action；wasm gzip ~103KB；实测 1000 次同步 bump 5.5ms；新发现 cjcj #959（String 参数 + Option<foreign class> 返回 sema 错），并在 #956 补充「-O2 也丢 String 参数导出」。
- [ ] 跟踪 cjcj #956 / #957 / #958 / #959；0.0.8 已修复并验证 cjxt_shared 可编译为 wasm32-js，产品化（island）仍待评估，wasm 暂不进发布链。
- [x] `docs/design.md` 顶部已加入 v1-design / host-bridge-design 链接。

## 9. 风险与应对

| 风险 | 影响 | 应对 |
|---|---|---|
| cjcj 长期不修缺陷 | wasm 实验无法产品化 | 保持 JS 组件路径；实验代码隔离，可随时冻结 |
| cjcj 版本/ABI 变化 | 实验包构建失效 | 固定 SDK 版本；只依赖静态产物 |
| wasm 体积/首屏超预期 | 用户体验下降 | 仅按需加载 island；gzip/预压缩；保留 JS fallback |
| DOM 跨界调用开销 | 交互卡顿 | spike 先测；高频交互留在 JS 或合并 DOM 指令 |
| 双实现漂移 | 行为不一致 | 单协议、单契约；wasm 只做 island，不复制整套渲染器 |
| 浏览器 CSP/JSPI 限制 | 加载失败 | 默认不启用 wasm；显式 CSP；异步放 JS 薄桥 |

## 10. 待定问题

- v1.0 的具体发布版本号与冻结时间。
- `@Island` 的 API 形态：复用 `@ClientComponent` 还是新宏。
- 共享层是否在 v1.x 立即抽取，还是等 island spike 结论。
- wasm 实验包的目录与 CI：独立 cjpm 包，还是 cjxt 内子包。
- cjcj 许可证与发布合规的最终确认。
- cjui 适配器的长期去留与停止维护时间（当前标 legacy，不影响共享层）。
