# cjxt 宿主桥与共享层设计（v1.x）

> 状态：v1.x 设计（2026-12-25），不阻塞 v1.0；方向见 [v1-design.md](v1-design.md)。
> 适用：cjxt ↔ WebView 宿主（cjxt-gui / cj-tauri）、cjxt ↔ 插件宿主（atelier-yggdrasil）。
> 决策：**不考虑 cjui**；cjui 适配器保留为 legacy 兼容层。

## 1. 结论

- 共享层抽两条 seam：**ClientTransport**（浏览器 ↔ 宿主）与 **HostBridge**（宿主能力/插件调用）。
- hero 宿主只考虑 **cj-tauri 2.4.11** 与 **atelier-yggdrasil（cordis JSON-RPC）**；两者都支持请求/应答 + 事件 + 主动推送，因此 `HostBridge` 把 push 当作**必需能力**，不再为无下行宿主设计降级分支。
- **cjui 退出设计目标**：上游 issue（[curry21212/cjui#2](https://atomgit.com/curry21212/cjui/issues/2)，无下行通道）长期无进展；`cjxt_cjui` 保留已发布包兼容，只修安全/编译问题，不承接新能力。
- 共享层拆为 `cjxt-shared`（模型/协议/HostBridge 接口）与 `cjxt`（服务端运行时）；具体宿主适配留在各自仓库。
- 远程 UI 贡献（插件提供页面/子组件）作为后续里程碑，复用 cjxt 的 VNode JSON + action + patch，不另起一套 UI 协议。

## 2. 背景与输入

- **cjxt 已具备协议中立的接口**：客户端有 `HostTransport`，服务端有 `detachedRoundTrip` / `selfContainedPage` / `selfContainedShell` / `pushUpdate`。cjxt 核心不需要知道承载是 WS、WebView 桥还是插件宿主。
- **cjxt-gui**：`adapters/cjxt_cjtauri` 用 cj-tauri 的 `CommandHandler` / `IpcContext`；`adapters/cjxt_cjui` 解决 cjui 无下行、16KB 截断（UDS 常驻 + 分片）。cj-tauri 2.4.11 适配器已用 SDK 1.2.1 编译通过；cjui 上游停滞。
- **atelier-yggdrasil**：浏览器 ↔ 宿主走 WS；宿主 ↔ 插件走 cordis JSON-RPC（`invoke(service, method, args)` + `subscribeLocal` + `emit`）。平台层已有 `PluginContext <: AppState` 与 `PluginSignal<T>`，但事件/订阅生命周期逻辑目前只存在于 yggdrasil 内。
- **cj-tauri 2.4.11**：同进程宿主、`invoke` / `listen` / `emit`、capability 权限模型；上游要求 Cangjie SDK ≥ 1.2.1 + stdx 1.2.1.1；新增统一工程清单（`cj-tauri.toml` + `AppSpec/build()`）与插件体系。

## 3. 两层 seam（不要混为一层）

| seam | 谁和谁通信 | 职责 | 宿主实现 |
|---|---|---|---|
| **ClientTransport** | 浏览器 ↔ 宿主 | 页面帧进出：send / receive / push；会话往返、自包含首屏 | cj-tauri：`window.__CJ_TAURI__`（invoke/listen/emit）；yggdrasil：WS；cjui：legacy 单向/piggyback |
| **HostBridge** | 宿主 ↔ 能力/插件 | 请求/应答（invoke）、事件订阅、宿主推送 | cj-tauri：已注册命令 + `emit`；yggdrasil：cordis 插件进程 JSON-RPC + 事件路由 |

**WS 与 wasm 不是对立轴**：WS 是传输，wasm 是客户端运行时。这里统一的是宿主集成层，不替换 cjxt 的 WS patch 帧协议。

## 4. 契约草案

### 4.1 HostBridge（宿主能力）

```cangjie
public interface HostBridge {
    // 同步请求/应答：service.method，或 cj-tauri 的 cmd
    func invoke(service: String, method: String, args: Array<JsonValue>): JsonValue
    // 订阅宿主/插件事件；返回订阅 id
    func subscribe(event: String, handler: (JsonValue) -> Unit): String
    func unsubscribe(id: String): Unit
    // 宿主 → 客户端推送（两者都具备）
    func push(event: String, payload: JsonValue): Unit
}
```

- **push 必需**：cj-tauri 由 `IpcContext.emit` 实现；yggdrasil 由事件路由 + `App.pushUpdate` 实现。
- **权限/能力检查留在适配器**：cj-tauri 的 capability 清单、yggdrasil 的 provider 校验不进入共享层；可用可选接口暴露能力查询，不强行统一模型。
- **同步语义**：`invoke` 同步返回；流式/异步场景走事件 + `HostSignal`。

### 4.2 HostContext 与 HostSignal

- `HostContext <: AppState`：per-session 注入，提供 `invoke` / `invokeRaw` / `subscribe` / `unsubscribe`；**session 绑定由生命周期自动完成**，页面不再手动 `bind(sessionId)`。
- `HostSignal<T>`：构造时声明事件名、`parse: (JsonValue) -> T`、初值；`attach(ctx, sessionId)` 注册事件路由，`detach()` 按 sink 身份注销；事件到达更新 `Signal` 并标脏，推送作为独立步骤或排队。
- 现有 `PluginContext` / `PluginSignal` 作为 yggdrasil 的薄包装或直接迁移为 `HostContext` / `HostSignal`。

### 4.3 ClientTransport / HostSession

- 浏览器侧沿用 `HostTransport`（宿主注入 `send`）；cj-tauri 的 `listen` 接 `ui.receive`，yggdrasil 走 WS。
- 服务端沿用 `detachedRoundTrip(sid, frame)`、`selfContainedPage`、`selfContainedShell`、`pushUpdate`。
- cj-tauri 是「同进程、有 push」；yggdrasil 是「同进程宿主 + 子进程插件、有 push」。两者都不需要分片/piggyback。

### 4.4 Remote UI（后续里程碑，先不做）

目标：插件/宿主通过 RPC 提供子组件或页面，复用 cjxt 现有词汇：

```text
ui.render(componentId, props) -> cjxt VNode JSON（子树）
ui.action(componentId, action, params) -> 插件处理
ui.patch(componentId, patch) -> cjxt patch 或整棵子树
```

宿主把结果包装成 `RemoteNode` / `RemotePage`，交给现有渲染器；事件经 `HostBridge` 回到插件。约束：

- 路由、守卫、鉴权、session 仍由宿主控制；插件声明路由描述，宿主注册动态 `RouteFactory`。
- 插件 UI 是不可信输入：属性/HTML 脱敏、节点数与深度上限、action 白名单、禁止默认注入任意 JS/URL。
- 生命周期：插件卸载/换页时释放 `HostSignal`、订阅、Remote 子树缓存。
- 性能：按子树/整页渲染 + 整块 patch，不做逐节点 RPC。
- 任意客户端 JS/wasm 贡献走独立能力授权，不能默认开启。
- 首个 PoC 用 yggdrasil `panel_plugin` 贡献一个页面或子组件。

## 5. 适配器对照

| 适配器 | 进程模型 | invoke 映射 | 事件/推送 | 定位 |
|---|---|---|---|---|
| `cjxt_cjtauri` | 同进程（GTK/WebKit 独立线程） | `window.__CJ_TAURI__.invoke(cmd, args)` → 已注册 `CommandHandler` | `IpcContext.emit` → `listen` | **主推桌面宿主**；后续可贴 `cj-tauri.toml` / `AppSpec` 统一清单 |
| yggdrasil cordis | 宿主 + 插件子进程 | `invoke(service, method, args)` → 插件进程 JSON-RPC | `emit` → 事件路由 → `pushUpdate` | 插件宿主参考实现；`PluginContext`/`PluginSignal` 迁到共享层 |
| `cjxt_cjui` | 每桥消息新进程（Linux） | `window.CJUI.invoke` → UDS 常驻进程 / 分片 | 无下行，只能借应答带回 | **legacy 兼容**；不承接新能力，不约束契约 |

## 6. 共享层边界与包结构

`cjxt-shared`（名称暂定；可独立包或 workspace 成员）只放脱离宿主/服务器都能用的东西：

- 模型：`VNode` / `Component` / `TextNode` / `FragmentNode` / `EmptyNode` / Action / Patch。
- 响应式：`Signal` / 依赖追踪（及后续 `Computed`/`Effect`）。
- 协议：JSON 序列化、路由描述、HostBridge / HostContext / HostSignal / ClientTransport 接口。
- 后续：`RemoteNode` / `RemotePage` 基础类型（协议稳定后）。

不放：

- `App` / `Session` / `tang` / WS / HTTP / `std.fs` / `std.net`（仍在 `cjxt` 服务端运行时）。
- cj-tauri / cordis / cjui 的具体适配（留在各自仓库）。
- `std.reflect`：`src/component.cj` 与 `App.state` 的反射键要改为显式 key 或泛型约束；否则共享层无法给 wasm 用，也绑死服务端。
- 浏览器 DOM 运行时（现在 JS，未来 wasm 独立包）。

## 7. 迁移步骤（v1.x，低风险）

> 进度：`HostBridge` 接口已迁入 `cjxt_shared`（由 `cjxt` 根包 `public import` 重导出为 `cjxt.HostBridge`）；`HostContext` / `HostSignal`（依赖 App/AppState/Signal 的服务端实现）仍在 `cjxt.host`。yggdrasil 已迁移并改 import `cjxt.HostBridge`。模型层 `Signal/VNode/Component/action/session_context/dom 协议` 均已迁入 `cjxt_shared`。

1. **先落设计 + 用例**：本文件 + `HostBridge` / `HostSignal` 接口与内存实现测试。
2. **抽 `cjxt-shared` 模型层**：`cjxt` 保留 re-export，下游无感；去共享路径上的 `std.reflect`。
3. **泛化 HostContext / HostSignal**：把 yggdrasil 的 `PluginContext` / `PluginSignal` 迁过来，保持行为不变；补回归。
4. **修两个已知问题**（迁移前先写失败用例）：
   - `PluginContext.detachSignal` / `unregisterPluginSignal` 现在本地删末尾、宿主按 sid 删第一条，同一 session 同一事件多订阅时会删错；改为按 sink 身份/订阅 id 精确移除。
   - `PluginSignal.onEvent` 在 `pushUpdate` 闭包里，未连接时闭包不执行；改为先更新 Signal 并标脏，推送独立/排队。
5. **cjxt-gui 侧**：`cjxt_cjtauri` 对齐同一契约；`cjxt_cjui` 标 legacy（README + 适配器说明），保留已发布包。
6. **Remote UI PoC**：yggdrasil `panel_plugin` 先试；安全/生命周期过关后再推广。
7. **wasm island**：后续复用 `cjxt-shared` 模型与 `HostBridge`。

## 8. 与 v1 的关系

- 本设计属于 **v1.x**，不阻塞 v1.0；v1.0 继续 WS 服务端驱动 + JS 客户端。
- 后面的 v1.x 工作项里已经包含「抽共享层」；本文给出它第一版的边界和宿主适配方向。
- cjui 的 legacy 状态只影响 cjxt-gui 文档与维护策略，不影响 cjxt 核心。

## 9. 风险与待定

| 风险 | 影响 | 应对 |
|---|---|---|
| 过度抽象 | 为了统一反而增加适配成本 | 契约只保留 invoke/subscribe/push；宿主差异（权限、进程模型）留在适配器 |
| cj-tauri 与 cordis 权限模型不同 | HostBridge 无法统一鉴权 | 各自适配器做权限检查；共享层只做接口，不假设权限语义 |
| Remote UI 不可信 | 注入/越权/资源耗尽 | 脱敏、深度/节点上限、action 白名单、生命周期清理、默认禁 JS |
| cjui 现有用户 | 包停更导致迁移成本 | 保留 legacy 包与源码；文档明确新项目用 cj-tauri；不删已发布制品 |
| cj-tauri 升级节奏 | SDK/stdx 版本要求变化 | 固定 `CJ_TAURI_REF`；构建脚本检查 SDK ≥ 1.2.1 / stdx 1.2.1.1 |
| 包拆分/版本同步 | 下游依赖升级麻烦 | 先 re-export 保持 `cjxt` 旧入口；按 workspace 统一版本策略推进 |

待定：

- 共享层包名与形态（独立包 `cjxt-shared` / workspace 成员 / cjxt 子包）。
- `RemoteNode` / `RemotePage` 放共享层还是单独的 host 包。
- cjxt_cjtauri 是否迁移到 cj-tauri 统一清单（`cj-tauri.toml` + `AppSpec/build()`）或插件形态。
- cjui 适配器长期是否移出主仓、何时停止维护。
