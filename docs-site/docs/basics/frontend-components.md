# 前端组件

cjxt 有两条浏览器端扩展路径：**JS 客户端组件**和 **WASM 孤岛组件（wasm island）**。
轻量交互走 JS 客户端组件；需要本地状态 / 大数据虚拟滚动 / Canvas 渲染的走 WASM 孤岛。两者共用 VNode / Signal / action / patch。

> **命名说明**：WASM 孤岛组件来自 Islands Architecture（国内常译作孤岛架构/群岛架构），指静态页面中的交互孤岛。
> 口语里也常被直白地称为 **WASM 客户端组件**——这个叫法很直观、好理解，但严格按架构含义来说不够准确。
> 本文统一用 **WASM 孤岛组件（wasm island）**，后文简称 **WASM 孤岛**；代码/API 仍保留 `island`、`IslandNode`、`UseIslands`。

**阅读顺序**：先看本页了解两条路径怎么选，再看 [JS 客户端组件教程](/docs/basics/client-component-tutorial) 或 [WASM 孤岛教程](/docs/basics/island-tutorial)。

## 两条路径总览

| | JS 客户端组件 | WASM 孤岛（wasm island） |
|---|---|---|
| 服务端节点 | `ClientComponentNode`（`@ClientComponent` 宏生成） | `IslandNode` |
| 注册方式 | `window.__CJXT_COMPONENTS__[name]`，`UseComponent()` 通过 `App.addJS` 注入 | `window.CJXT.registerIsland(name, loader)`，`UseIslands()` 通过 `App.addIsland` 注册 |
| 运行位置 | 浏览器 JS 类（`create/update/destroy`） | 浏览器 wasm 模块 + JS 适配器（`mount(container, props, bridge)`） |
| 事件回传 | `ClientComponentNode.on()` → handler id → 标准 action 帧 | `IslandNode.on(name, handler)` → `bridge.action(name, params)` → 标准 action 帧 |
| 典型用途 | Tooltip / Popover / Popconfirm 等浮层和轻交互 | `VirtualListIsland`、`TreeV2` / `SelectV2` / `TableV2` 的虚拟滚动 |
| 资产 | `App.addJS(...)` / `UseComponent()` 内嵌 | `/_cjxt/islands/<name>.{js,mjs,wasm}`；wasm 二进制 + 适配器 JS |

## JS 客户端组件

- 服务端宏：`@ClientComponent` 生成 `ClientComponentNode`；`@Prop` 字段序列化为 props。
- 浏览器注册：`window.__CJXT_COMPONENTS__[name] = class { create() {} update() {} destroy() {} }`。
- 事件：`ClientComponentNode.on()` 生成稳定 handler id，前端按 `data-action-*` 派发标准 `type:"action"` 帧；不再有 `client_event` 消息类型。
- 入口：`App.UseComponent()` 注入 `_componentCSS` / `_frontendJS` / `_floatingUIJS` / `_tooltipJS` / `_popoverJS` / `_popconfirmJS`。
- 适合：DOM 交互简单、无需 wasm 体积的场景。

## WASM 孤岛组件（wasm island）

### 编译前置：cjcj

编写或重新编译 WASM 孤岛需要 **cjcj**（第三方仓颉自举重写编译器，提供 `wasm32-js` 目标，不是官方工具链）：

- 仓库：<https://github.com/cjcj-dev/cjcj>
- 发布页：<https://github.com/cjcj-dev/cjcj/releases>
- 文档：<https://github.com/cjcj-dev/cjcj-docs>

cjxt 内置的 `virtual-list` 孤岛已带编译产物；只使用 `VirtualListIsland` / `TreeV2` / `SelectV2` / `TableV2` 时不需要自己安装 cjcj。

### 服务端

- `IslandNode(name, props, src, fallback)`：wire 形状 `{"type":"island:<name>","id":"...","props":{...},"src":"...","fallback":{...},"ref":"..."}`。
- `App.addIsland(name, js, wasm, mjs!)` 注册资产；`App.UseIslands()` 注册内置 `virtual-list` 并注入 `cjxt-island.css`。
- 路由：`/_cjxt/islands/<name>.{js,mjs,wasm}`，响应带 `Cache-Control: no-store`。
- 默认 CSP 在存在 island 资产时自动加 `script-src 'wasm-unsafe-eval'`；自定义 `AppConfig.csp` 需自行加。
- 逻辑 action：`IslandNode.on(name, handler)`；`expandTree` 生成稳定 handler id `h:<path>:island:<name>`，`serialize` 下发 `actions` map。
- fallback：服务端渲染的静态行/占位，挂载成功后隐藏；挂载失败保留 fallback 并标 `data-cjxt-island-error`。

### 浏览器

- 壳 `cjxt/public/js/cangjie-ui.js` 负责 `.cjxt-island` 包装（fallback 容器 + mount 容器）、模块加载、生命周期、错误态和清理。
- 适配器由 `window.CJXT.registerIsland(name, loader)` 或节点 `src` 动态 `import()` 提供；导出 `mount(container, props, bridge)` 返回 `{ update, destroy }`。
- `makeIslandBridge` 提供：`bridge.action(name, params)`（回服务端 action）、`bridge.call(method, args, opts)`（可选 RPC，带超时/取消）、`bridge.cancelPending()`、`bridge.log(...)`。
- 每个 island 实例独立 wasm 模块实例（`?instance=N` 导入）；同一页面多个 island 并行工作。
- 清理：`destroyIslandsIn` 接入所有移除路径（替换、删除、portal、换页），先取消 pending call 再 destroy。

### 虚拟列表孤岛（当前 V2 共用）

- 源码：`cjxt/islands/virtual_list/src/`（`dom.cj` + `virtual_list.cj`）；构建：`sh build.sh`。
- 产物：`cjxt/public/islands/virtual-list.{js,mjs,wasm}`；`frontend.cj` 用 `@EmbedString/@EmbedBytes` 嵌入；wasm raw ~1.5MB / gzip ~437KB。
- 服务端组件：`VirtualListIsland` + `VirtualRow` + `VirtualCell` + `VirtualListProps`。
- 行字段：`key/text/secondary/indent/indentPx/paddingLeft/disabled/selected/className/actionValue/expandable/expanded/cells`。
- 本地完成：固定行高窗口、spacer、滚动、选中、键盘 ↑/↓/Enter、展开图标点击、表格单元格布局。
- 回传：`select` / `toggle` action；服务端用稳定 handler 更新 Signal 后重新下发 props。
- 更新：同一列表内保留滚动位置；整体换列表（首行 key 消失）才回顶。

## 当前 V2 组件与普通组件边界

| 类别 | 组件 | 前端机制 |
|---|---|---|
| 普通（EP 对齐） | `Select` / `Table` / `Tree` / `Transfer` | 纯服务端 VNode；**没有 virtualScroll** |
| V2（虚拟滚动） | `TreeV2` / `SelectV2` / `TableV2` | 服务端 Cangjie 组件 + 共享 `virtual-list` WASM 孤岛 |
| 旧虚拟列表 | `VirtualList<T>` | 保留服务端窗口模式（legacy）；不迁移、不删 API |

- 普通组件不要加 `virtualScroll`；EP 的虚拟化入口是 V2 组件。
- `TreeV2`、`SelectV2`、`TableV2` 共用同一个 `virtual-list` 孤岛，不是每个组件各编译一份 wasm。
- 旧 `VirtualList<T>` 仍是服务端逐帧窗口更新，受网络往返影响可能出现空白帧；大列表推荐 V2/island。

## 接入方式

```cangjie
App()
    .UseComponent()
    .UseIslands()
    .serve()
```

- 只使用 JS 客户端组件（Tooltip 等）时 `UseComponent()` 足够；使用 `TreeV2`/`SelectV2`/`TableV2`/`VirtualListIsland` 必须加 `UseIslands()`。
- 自定义 WASM 孤岛：在 `cjxt/islands/<name>/` 写 wasm 源码与构建脚本，`App.addIsland(...)` 注册，服务端组件用 `IslandNode(...).on(...)` 挂 action，浏览器端提供 `mount` 适配器。

## 验证与预算

- `TreeV2`：1000 节点只渲染 18 行；展开节点 50 保持 scrollTop 1300。
- `SelectV2`：1000 项下拉只渲染 15 行；单选/多选/过滤正常。
- `TableV2`：1000 行只渲染 15 行；行点击回写。
- `VirtualListIsland` 验证页：滚动期间 WebSocket send 0；点击/键盘经 action 回写。
- 测试：cjxt workspace 477/477、tests 366/366（2026-12-29）。
- wasm gzip 预算：~437KB（starline 试点 ~477KB，未劣化）。

## 教程

- [教程：写一个 JS 客户端组件](/docs/basics/client-component-tutorial)
- [教程：使用与编写 WASM 孤岛](/docs/basics/island-tutorial)
- [JS 客户端组件 API 参考](/docs/basics/client-components)
