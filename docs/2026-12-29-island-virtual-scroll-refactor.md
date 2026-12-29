# island 虚拟滚动重构计划（组件库）

> 分支：`feat/island-virtual-scroll`（从 `cjxt` master 创建）。
> 状态：计划已写，尚未开始实现；旧 `VirtualList` 与现有 `Select`/`Table`/`Tree`/`Transfer` 行为不变。

## 1. 背景与问题

`cjxt` 现有 `VirtualList`（`src/components/VirtualList.cj`）的滚动链路是：

```
scroll → attachVScroll（rAF 节流）→ WS bind
       → 服务端 dispatchBind → Signal.set → ReRender
       → 整棵树重新渲染 → patch → DOM 换行
```

问题：

- 每滚一下都要一次服务端往返 + 整树渲染；大页面上单次可达 1 秒级
- 服务端只下发新窗口的行，patch 到达前旧行可能已被替换/移除，出现空白帧
- 因此此前停掉了 `SelectV2` / `TableV2` / `TreeV2` 以及 `Transfer.virtualScroll` 的移植

starline wasm island 试点已经验证：滚动位置、窗口计算、spacer、行 DOM、过滤/键盘都能在 wasm 内本地完成，滚动期间零 WS 调用。

## 2. 目标与非目标

### 目标

1. 组件库的大列表滚动不再逐帧走服务端；滚动期间无 WS 请求、无空白帧
2. 保留现有组件 API 与状态语义；新能力优先以 opt-in 模式接入，不破坏下游
3. 为 `Select` / `Transfer` / `Table` / `Tree` 提供可复用的客户端虚拟化内核
4. 给出可测量的验收指标：DOM 行数、滚动帧延迟、无 WS 调用、包体大小

### 非目标

- 不把整个 cjxt 改成 wasm；服务端驱动 + WS 仍是主模型
- 不把任意仓颉 `renderItem` 闭包搬进 wasm
- 不盲抄 Element Plus 的 `SelectV2`/`TableV2`/`TreeV2`；能接入现有组件就不另起 API
- 不改 starline 试点分支的合并策略（由 starline 自身进度评估）

## 3. 架构设计

### 3.1 共享虚拟列表内核（wasm island）

放在 cjxt 组件库内的一个通用 island（名字待定：`VirtualList` 或 `IslandVirtualList`）：

- 输入 props：
  - `items`：结构化行数据（JSON）
  - `itemHeight` / `height` / `buffer`：与现有 `VirtualList` 参数对齐
  - `renderer`：行渲染协议名（如 `text` / `select-option` / `table-cell` / `tree-node`）
  - 可选 `selectedKey` / `activeKey` / `filter`
- island 内部：
  - 固定行高窗口（先固定；可变行高后续评估）
  - 顶部/底部 spacer 保持滚动高度
  - 只渲染可见窗口 + buffer 行
  - 滚动位置本地保存，不触发服务端渲染
  - 键盘/选中/高亮优先本地更新
- 服务端只负责：
  - 首次渲染时把结构化数据序列化进 props（或按页提供）
  - 接收需要落库/影响其他面板的 action（选中、排序、展开等）

### 3.2 行数据协议

不能复用 `renderItem: (Int64, T) -> IComponent` 闭包；需要显式的可序列化行模型：

```
VirtualCell {
  text: String
  className: String
  align: String
}

VirtualRow {
  key: String
  text: String
  secondary: String
  cells: Array<VirtualCell>       // Table 用
  indent: Int64                  // Tree 用
  expandable: Bool
  expanded: Bool
  disabled: Bool
  selected: Bool
  className: String
  actionValue: String            // 回传服务端时用
}
```

字段在 M1 实现前按组件收敛；原则：**只放可 JSON 序列化的展示数据**，不把任意组件树塞进 props。

### 3.3 island → 服务端事件

现有 island bridge 只有 `bridge.call(method, args)`（对应 `@ClientCallable`）。组件库需要一种通用的「island 派发服务端 action」能力：

- 方案 A（推荐）：扩展 island bridge 增加 `bridge.action(name, params)`，发送标准 `type:"action"` 帧；
  服务端沿用现有 ActionHandler 链路。组件在服务端生成稳定 action id 放进 props。
- 方案 B：组件库暴露 `@ClientCallable` 注册点，由应用装配；组件库自身不注册全局 callable。
- 方案 A 需要改 cjxt 壳/协议，但一次投入可被所有 island 组件复用；先做 spike 验证。

本地可完成的操作（滚动、hover、过滤输入、键盘高亮）不走上报；只有选中、排序、展开等影响服务端状态的操作才上报。

### 3.4 资产打包与分发

starline 试点当前用 `LIVEBOARD_ISLANDS_DIR` + `serveStatic` 提供 `/islands`；组件库不能要求每个应用自己配目录。

已确定（M0/M1）：

- cjxt 统一提供 `App.UseIslands()`：嵌入内置 island 的 JS 适配器、`.mjs` 胶水与 wasm 字节，注册到 `/_cjxt/islands/`；应用只需 `.UseComponent().UseIslands()`
- 当前 M1 生成的 `public/islands/virtual-list.{js,mjs,wasm}` 进仓，保证 `cjpm build` 后即可运行；后续按包体策略评估是否改为构建期生成/裁剪
- 自定义 `AppConfig.csp` 仍需应用自行包含 `'wasm-unsafe-eval'`；默认 CSP 在 `addIsland` 后自动加

## 4. 分阶段推进

### M0：框架前置（先做）

- [x] `IslandNode` 支持逻辑 action + 稳定 handler id；JS 壳增加 `bridge.action`；服务端会话分发测试通过
- [x] `App.addIsland(name, js, wasm)` 内置 `/_cjxt/islands/<name>.{js,wasm}`，默认 CSP 自动允许 `'wasm-unsafe-eval'`
- [x] 行数据协议初稿（见 3.2）；共享内核 API 在 M1 落地

M0 实现记录（2026-12-29）：
- `cjxt_shared/src/vnode.cj`：`IslandNode` 增加 `_actions`/`_handlers`，`on(name, handler)` 注册逻辑 action
- `cjxt/src/renderctx.cj`：`expandTree` 生成 `h:<path>:island:<name>` 稳定 handler id
- `cjxt/src/serialize.cj`：island wire 形状增加 `actions`，并收集 island handlers
- `cjxt/public/js/cangjie-ui.js`：`bridge.action(name, params)` 映射到稳定 handler id 并发送标准 action 帧
- `cjxt/src/app.cj`：`addIsland`、内置静态路由、默认 CSP 的 `wasm-unsafe-eval`
- 测试：`IslandNodeTest` 8 例（含稳定 id/会话分发/资产注册）通过

### M1：共享虚拟列表内核 + 一个验证页

- [x] wasm 虚拟列表内核（固定行高、窗口、spacer、滚动、键盘/选中）
- [x] 服务端 `VirtualListIsland` 包装 + fallback + 生命周期/销毁清理
- [x] 浏览器验收：滚动期间零 WS、DOM 行数受限、无空白帧

M1 实现记录（2026-12-29）：
- island 源码：`cjxt/islands/virtual_list/src/{dom,virtual_list}.cj`，构建脚本 `cjxt/islands/virtual_list/build.sh`
- 产物：`cjxt/public/islands/virtual-list.{js,mjs,wasm}`；wasm 1.5MB raw / gzip 437,496 B
- 组件：`cjxt/src/components/VirtualListIsland.cj`（`VirtualRow` / `VirtualListProps` / `VirtualListIsland`）
- 资产注册：`App.UseIslands()` + `@EmbedString/@EmbedBytes`；示例页 `/virtual-list-island`（1000 行）
- 浏览器实测：island 挂载后 mount 内 18 行；滚到底 `scrollTop=27682`、显示 985–999 共 15 行；滚动期间 WebSocket send 计数 0；点击行发 action 后页面选中更新为 `row-985`；ArrowDown 选中 `row-0`
- 测试：cjxt workspace 477/477、tests 362/362、examples 构建通过；`VirtualListIslandTest` 1 例

### M2/M3：普通组件 virtualScroll 已撤回，改为 V2 组件（2026-12-29 方向修正）

用户反馈：普通 `Transfer`/`Tree` 按 Element Plus 对齐，本来就不该有 `virtualScroll`；
虚拟滚动只应出现在 Element Plus 的 V2 组件（`SelectV2` / `TableV2` / `TreeV2`）。

- [x] 撤回 `Transfer.virtualScroll()`、`Tree.virtualScroll()` 及其示例/测试；普通组件恢复 Element Plus 对齐版本
- [x] 保留 island 内核能力：`VirtualRow.expandable/expanded`、`toggle` action、`VirtualListIsland.onToggle`、小数 scrollTop/禁缓存/协调修复
- [x] 新建 `TreeV2`（对照 Element Plus tree-v2：data/height/itemSize/expandOnClickNode/expanded/currentKey/onNodeClick）
- [x] 新建 `SelectV2`（对照 Element Plus select-v2：options/虚拟滚动/过滤）
- [x] 新建 `TableV2`（对照 Element Plus table-v2：columns/data/height/rowHeight/rowKey）

说明：撤回不是丢弃内核；V2 组件将复用 M1 的 `VirtualListIsland` 与 M0 的 action/资产机制。

TreeV2 实现记录（2026-12-29）：
- `TreeV2Node(id, label, children, disabled)` + `TreeV2(data)`；方法：`height` / `itemSize` / `indent` / `expandOnClickNode` / `highlightCurrent` / `defaultExpandedKeys` / `expanded` / `currentKey` / `onNodeClick`
- 行数据带 `indentPx`（VirtualRow 新增，island 按像素缩进），`expandable/expanded` 走 island 的 `toggle` action；`expandOnClickNode` 默认 true（点标签展开/收起，点图标只展开/收起）
- 示例站「数据」组新增 `TreeV2`，1000 节点虚拟滚动；浏览器实测只渲染 18 行，展开节点 50 后滚动位置保持 1300、子节点可见
- 测试：`TreeV2Test` 1 例；cjxt workspace 477/477、tests 363/363

### M4：旧 `VirtualList` 收口与文档

- 旧泛型 `VirtualList<T>` 保留服务端模式，不破坏现有 API；空白帧受服务端往返限制，大列表推荐 V2/island
- 文档化两种模式（服务端任意组件 / island 数据驱动），并补充 JS 客户端组件与 wasm island 共存的架构说明：`docs-site/docs/basics/frontend-components.md`
- 更新 `docs/component-library-plan.md` 与 AGENTS.md 代码总结

M4 记录（2026-12-29）：
- 旧 `VirtualList<T>` 未迁移；保持服务端窗口更新，避免破坏现有调用方
- `docs-site/docs/basics/frontend-components.md`：JS 客户端组件（`@ClientComponent`/`window.__CJXT_COMPONENTS__`）与 wasm island（`IslandNode`/`window.CJXT.registerIsland`/`virtual-list`）两条路径、接入方式与边界
- V2 共用 `virtual-list` island：`TreeV2` / `SelectV2` / `TableV2`；普通 `Select`/`Table`/`Tree`/`Transfer` 不加 virtualScroll

## 5. 验收指标

- 滚动期间 WS 调用数 = 0（除首次加载/选中上报）
- DOM 中行数 ≤ 可见窗口 + buffer（大列表不随总行数增长）
- 连续滚动无明显空白帧；滚动更新在同一帧/下一帧内完成
- 组件原有交互（选中、过滤、键盘、排序/展开）不回退
- wasm 体积有预算记录；至少不劣于 starline 试点（gzip ~477KB，后续评估共享 runtime/裁剪）

## 6. 当前进度（2026-12-29）

### 已完成

- M0：island action + 内置 island 资产（提交 `e42225b`）
- M1：共享虚拟列表内核 + 验证页（提交 `60a48f4`）
- M2/M3a：普通 Transfer/Tree 的 virtualScroll 已撤回（提交 `e797317`），保留 island 内核 expandable/toggle
- V2：`TreeV2`（`cb524ca`）、`SelectV2`（`3fd6db8`）、`TableV2`（`f131dee`）
- M4：旧 VirtualList 保留服务端模式；新增 `docs-site/docs/basics/frontend-components.md`（JS/wasm 两条前端组件路径）
- `cjxt` master：`1241c5e` wasm island Phase 3（`IslandNode` + JS 壳宿主接入）；此前 Phase 1/2 完成
- starline 试点分支 `feat/wasm-island-pilot`（未合并）：
  - `635c560` 文件面板 island
  - `b55ef76` 修复 onboarding「测试并保存」按钮未绑定
  - `74f7aef` 本地过滤与键盘导航
  - `9e2e8af` 大目录虚拟滚动
- 演示实例运行中（`:18182`，纯测试数据）

### 未开始

- 暂无（M0–M4 与 V2 三件套已完成；后续是固定列/展开行/排序等 V2 能力补齐与 wasm 体积优化）

## 7. 风险与待决

1. 任意 `renderItem` 闭包不可 wasm 化 → 必须做数据驱动 API；旧泛型 `VirtualList` 无法无感迁移
2. island → 服务端 action 的回传机制尚未验证（方案 A/B）
3. 组件库资产打包/服务方式未定；不能依赖应用手工配置目录
4. 大列表 props 体积：需要确定「全量数据下发」还是「分页 + 预取缓存」；后者还要处理首次滚动延迟
5. `Table` 自定义 `render` 单元格、`Tree` 展开态与现有 Signal 语义的兼容
6. 多个 island 模块可能重复包含 cjxt_shared/stdx；后续需评估共享 runtime 或体积裁剪
- 测试：`TreeV2Test` 1 例；cjxt workspace 477/477、tests 363/363

SelectV2 实现记录（2026-12-29）：
- `SelectV2Option(value, label, disabled)` + `SelectV2(options)`；方法：`bind` / `bindOpen` / `bindMulti` / `bindFilter` / `placeholder` / `disabled` / `multiple` / `clearable` / `filterable` / `height` / `itemHeight` / `onChange`
- 下拉面板用 `VirtualListIsland`（默认 height 274、itemHeight 34）；过滤在服务端按 label 子串匹配，选中行高亮所有已选项
- 示例站「表单」组新增 `SelectV2`：单选 1000 项 + 多选/过滤 1000 项；浏览器实测 15 行窗口、滚到底显示 999、单选回填、多选 tag、过滤 99 命中 8 行
- 测试：`SelectV2Test` 2 例；cjxt workspace 477/477、tests 365/365
- 测试：`SelectV2Test` 2 例；cjxt workspace 477/477、tests 365/365

TableV2 实现记录（2026-12-29）：
- `TableV2Column<T>`：key/title/width/flexGrow/align/accessor/formatter/className；`TableV2<T>`：data/add/height/width/rowHeight/headerHeight/rowKey/onRowClick/emptyText/border/stripe
- `VirtualRow` 新增 `cells: ArrayList<VirtualCell>` 与 `paddingLeft`；island 渲染表格单元格（flex/width/align），表头由服务端渲染
- 示例站「数据」组新增 TableV2（1000 行）；浏览器实测只渲染 15 行，滚到底显示 Jerry/Alice/Bob 249，行点击回写 `Tom 0 / 2016-05-03`
- 测试：`TableV2Test` 1 例；cjxt workspace 477/477、tests 366/366
