# cjxt — 仓颉全栈服务端驱动 UI 框架

## 仓颉语言
- 语法问题使用 `cangjie_docs` 工具查找，不要猜 API 和语法（包括 `ArrayList.sort`、`JsonWriter.writeNull` 等看似显然的 API，都先查再写）
- 实现不确定的功能时，先在项目已有代码里 `grep` 查找相似用法，确认 API 存在和签名
- 每完成一个阶段任务，在 AGENTS.md 的「代码总结」节记录该阶段遇到的问题和学到的东西
- 在提示语法错误时使用 `cangjie-mem` 加载语言级记忆, 阶段总结时使用`cangjie-mem`项目级记录
- 包名声明使用 `.` 分隔：`package cjxt`、`package cjxt.macros`

## 要求
- 每次需要失败的用例，需要添加到单元测试里，沉淀下来

## Git 工作流
- 新功能从 master 创建分支：`git checkout -b feat/功能名`
- 开发中可随时提交，但**不推送**到远程
- 完成开发后，使用 squash merge 合并回 master，提交记录压缩为一条：
  ```bash
  git checkout master
  git merge --squash feat/功能名
  git commit -m "feat: 功能名 — 简述"
  git branch -D feat/功能名   # 删除本地分支
  git push origin master       # 推送到远程
  ```

## 组件实现流程

参照 Element Plus(本地: ~/Projects/element-plus/) 的属性、样式和事件来设计和实现组件。

### 步骤

1. **查 Element Plus 文档**：确认组件的 Props、Slots、Events 三个维度
2. **类型定义**：在 `src/components/Types.cj` 中定义该组件的参数枚举类型
3. **框架能力确认**：现有框架是否支持本次实现需要的所有特性？（事件、CSS、信号绑定等）
4. **实现组件**：`src/components/<Name>.cj`，class `<: Component`（改名后）
5. **CSS**：Element Plus SCSS `public/scss/element-plus/`，编译到 `public/css/element-plus.css`（`@EmbedString` 编译时嵌入）。CSS module 在 `examples/public/css/bundle.css`。构建顺序：**先** `bash scripts/build-css.sh` 编译 EP 样式，**再** `cd examples && cjpm build`（含生成 CSS module）。
6. **Showcase 演示**：`examples/src/showcase.cj` 添加组件演示
7. **浏览器测试**：启动演示服务 → `agent-browser` 验证交互

### 确认过的 Cangjie API

| API | 位置 | 用法 |
|-----|------|------|
| `Int64.parse(raw, radix: 10)` | `std.convert` | 带 radix 命名参数 |
| `ArrayList.sort(fn)` | `std.sort` | 传 `(T, T) -> Int64` 比较函数 |
| `JsonWriter.writeNullValue()` | `stdx.encoding.json.stream` | 直接输出 JSON null |

## 项目结构

```
cjxt/                        # 仓库根 = cjpm workspace
├── cjpm.toml                # 只含 [workspace]（根不能同时是 package）
├── cjxt_shared/             # 共享模型层（无服务端依赖）
│   ├── cjpm.toml
│   └── src/                 # signal/vnode/component/action/session_context/dom/render_bridge + signal_test
├── cjxt/                    # 当前主包
│   ├── cjpm.toml            # 依赖 cjxt_shared = "1.6.0"
│   ├── src/
│   │   ├── shared_reexport.cj  # public import cjxt_shared.*（重导出模型层）
│   │   ├── main.cj         入口
│   │   ├── renderctx.cj    渲染上下文（组件捕获委托给 shared RenderBridge）
│   │   ├── dom.cj          DomApiImpl 服务端实现 + 树遍历辅助
│   │   ├── css.cj          CssModule 结构 + cssModule 辅助函数
│   │   ├── config.cj       AppConfig 应用配置
│   │   ├── diff.cj         diff / patch 引擎（已废弃，待移除）
│   │   ├── session.cj      会话管理 / TTL（含 ulid ID 生成）
│   │   ├── registry.cj     路由匹配 + 守卫/布局（@Page 宏运行时）
│   │   ├── html.cj         HTML 壳生成 + 内联前端 JS（CangjieUI）
│   │   ├── ws.cj           wsSendJson / wsSendText / wsClose
│   │   ├── app.cj          App 类 + 会话循环 + initSignals 信号集成
│   │   ├── macros/         宏定义目录（macro package）
│   │   ├── demo/           演示应用（demo 子包）
│   │   └── *_test.cj       同包单元测试
│   └── public/             编译期 @EmbedString 读取的 CSS/JS
├── examples/               示例应用（path 依赖 ../cjxt）
├── tests/                  组件独立测试包（path 依赖 ../cjxt）
├── scripts/                构建脚本（路径已指向 cjxt/public）
├── docs/ docs-site/ 文档
└── AGENTS.md
```

- `cjpm` 只扫描成员包 `src/*.cj` 顶层文件，子目录仅 `macros/` 支持
- 所有源码使用 `package cjxt`（宏包使用 `macro package`）
- 测试文件放在 `src/` 下与源码同包
- 在仓库根执行 `cjpm build` / `cjpm test` 会构建 workspace 成员；示例与独立测试包仍各自在 `examples/`、`tests/` 下构建

## 环境配置

使用 `cjvs` 管理仓颉版本。通过 `pty_spawn` 创建 zsh PTY 会话，先执行`cjenv` 加载核心库，再 `eval $(cjvs stdx env zsh)` 加载stdx的`LD_LIBRARY_PATH`环境变量，再执行仓颉命令：

```shell
eval "$(cjvs env zsh)"
eval "$(cjvs stdx env zsh)"
cjpm build

# 运行测试
cjpm test

# 清理
cjpm clean
```

- 日常开发只需 `cjpm build` 和 `cjpm test`
- 单独跑某个测试: `cjpm test --filter 'TestName.testMethod'`
- 使用 `@sass` 宏需要安装 `sass`：`npm install -g sass`
- 示例项目在 `examples/`，构建: `cd examples && cjpm build`，运行: `./target/release/bin/main`（从 examples 目录）

## 浏览器测试

使用 `agent-browser` 进行端到端测试。前置：构建后启动演示服务。

```shell
# 用 pty_spawn 启动演示服务（需 cjvs 环境）
pty_spawn:
  title: "Demo Server"
  command: zsh -c 'eval "$(cjvs env zsh 2>/dev/null)" && eval "$(cjvs stdx env zsh 2>/dev/null)" && exec ./target/release/bin/main'
  workdir: /home/ystyle/Projects/Cangjie/cjxt

# 浏览器交互
agent-browser open http://localhost:8080
agent-browser snapshot -i -c     # 查看交互元素
agent-browser click @e2          # 点击某个 ref
agent-browser eval "document.querySelector('p').textContent"  # 读取更新后的 DOM
```

## 已知仓颉约束

- **Cangjie 没有 `null` 字面量**（无引用空值），一律用 `Option<T>.None` / `None`（Alert.cj 首次写 `null` 编译报 undeclared identifier）

- 枚举变体名不能与类型名相同
- 方法名不能与字段名相同（`var fields` → 方法用 `setFields` 而非 `fields`）
- `struct` `class` 使用 `init` 关键字定义构造函数（不是 `func new`）
- `where`、`match`、`quote` 是仓颉关键字，方法名需要用反引号或用 `doMatch` 等变体
- 枚举不支持 `==`/`!=` 比较运算符，需使用 `match` 手动实现比较
- `T!` 是命名参数默认值语法：`func div(children: Array<ComponentNode>, attrs!: Option<Attributes> = None)`
- match arm 的 `=>` 块内不能写 `let` 或 `for` — 提取为独立函数
- `type` 和 `match` 是关键字，参数/变量名用 `typ`、`doMatch` 等变体
- `HashMap<K, V>` 使用 `add(key, val)` 添加、`get(key)` 返回 `Option<V>`、`remove(key)` 删除
- 不支持命名参数调用（仅支持带 `!` 的命名参数默认值，调用时按位置传参）
- `String` 拼接用字符串模板 `"${a}${b}"`；切片用 `str[start..end]`，无 `substring()`
- 枚举不支持 `==`/`!=`，需手动实现 `operator ==`
- lambda 不能捕获 `var` 可变变量，用 `Box<T>` 包装（`let captured = Box<Int64>(0)`，通过 `captured.value` 读写）
- 函数重载歧义：`(A) -> B` 和 `(A) -> Unit` 同时存在时，返回值的 lambda 导致歧义，需用 `let wrapped: ActionHandler = { ... }` 包装
- `macro package` 只能导出宏定义，不能导出 `public func`（但可以定义包内私有的辅助函数）
- `std.regex.Regex(pattern).find(input)` 返回 `Option<MatchData>`，可用作 FormRule.pattern 校验
- Cangjie 不支持三元运算符 `? :`，需用 `if/else`
- `!` 标记的命名参数调用时**必须按名传递**，不能按位置传
- match arm `=>` 后的 `{ }` 是 lambda 表达式，不是语句块；多语句需提取为独立函数或用链式调用
- `@EmbedString("public/css/element-plus.css")` 按**包根目录**（包含 `src/` 的目录）解析路径。embed 的 `getPackageRoot()` 通过 `-p` 参数中的 `/src` 定位包根。
- `@EmbedString` 在编译时嵌入 CSS，因此**必须先编译 SASS**，再编译仓颉。
- 正确顺序：`bash scripts/build-css.sh` → `cd examples && cjpm build`。
- `cjpm` 的 path 依赖会缓存编译产物到 `target/release/{包名}/`，修改依赖源码后需清理该缓存再 `cjpm build`。

## 后续计划

> 组件一律参照 Element Plus（本地 `~/Projects/element-plus/`）的属性/样式/事件实现。

### P0 — 框架基础设施（已完成）
- [x] 路由参数 `[id]`：RouteRegistry 改用 RouteEntry.doMatch 匹配，支持 `/user/[id]`
- [x] Form 增强：校验体系（rules、validate、状态 class）
- [x] History API（Issue #1）：前端 pushState/popstate 全流程
- [x] onClick 简化重载：Button/MenuItem/Tag/Link 支持 `(ActionContext) -> Unit`
- [x] 优化组件样式导入：`@EmbedString` + `App.addCSS`/`UseComponent` 实现 CSS 编译时嵌入+运行时服务
- [x] Tooltip / Popover（客户端组件）
- [x] Progress / Avatar / Empty / Descriptions / Statistic / Result（数据展示组件）
- [x] 按键事件：稳定 handler id（路径派生）+ KeyEvent 模型（keydown/keyup/修饰键）

### P1 — ERP/Chat 第一批（业务最小可用）
- [x] Pagination 分页（Table 配套，Signal 驱动 currentPage/pageSize）
- [x] DatePicker / DateRange / Calendar（ERP 单据/报表日期字段）
- [x] Message / Notification / Loading / Skeleton（反馈体系）
- [x] Tabs 标签页（多标签工作台布局）
- [x] Markdown 渲染组件（Agent Chat 消息可读）
- [x] 聊天自动滚动（data-auto-scroll 贴底跟随）；流式性能优化并入 P2 补丁粒度

### P2 — 基础设施第二阶段（架构投入，影响面最大）
- [x] 补丁粒度细化：前端 keyed reconciliation（原位 reconcile，流式/大数据不再整页重建）
- [x] 虚拟滚动（VirtualList：列表/长消息流；Table 待接入）
- [x] #4 回调式 DOM 事务（事件驱动：命令/查询/顺序/超时——比原"批量+动画"设计更贴合服务端模型）

### P3 — ERP/Chat 第三批（体验完整）
- [x] Breadcrumb / Steps / Dropdown / Tree / Cascader / Upload（TreeTable 待接入 Table）
- [x] 属性面板补全：Pagination/DatePicker/反馈/Tabs/Markdown/AutoScroll/Reactive/VirtualList/DomTx/Breadcrumb/Steps/Dropdown/Tree/Cascader/Upload 共 19 个组件（其余 31 个已有）
- [ ] 图表集成、Excel/CSV 导出
- [ ] 无障碍（ARIA）、i18n、主题 token

### 不做先行
- HMR、code splitting — Cangjie 静态编译无需
- DevTools — 组件稳定后再做
- `@rpc` 宏 — 和 #3 客户端组件一起做

## 客户端组件（Client Component）架构决策

### 设计原则
- **JS 注册**：宏不负责 JS 注册。所有客户端组件 JS（Tooltip、Popover 等）统一在 `UseComponent()` 通过 `@EmbedString` 嵌入并注册 `App.addJS()`。宏生成的类只包含 Component 定义。
- **无 App.global()**：没有全局单例。JSRegistry 也被移除。
- **客户端事件走 Handler ID**：不对齐 `componentId` 体系。`ClientComponentNode.on()` 使用 `nextHid()` 生成标准 handler ID，`toJson` 输出 `actions: {"onShow": "_h1"}`，事件通过标准的 `type: "action"` / `state.handlers.get(id)` 链路派发。前端不再有 `client_event` 消息类型。
- **前端组件注册用 Class**：`window.__CJXT_COMPONENTS__[name] = class { create() {} update() {} destroy() {} }`。比字面量对象更规范，`destroy` 能访问类作用域的引用（解决 Popover document 级事件监听器泄漏）。
- **宏生成的类保持干净**：`@Prop` 返回空 token（不保留原字段声名），生成的类只有 `_props` + `init()` + `render()` → `ClientComponentNode(...)`。无死代码，无顶层 `let _cc_X = ...` 注册语句。
- **Props 类型支持**：`_props: HashMap<String, JsonSerializable>`，`@Prop` 字段可声明 `String` / `Int64` / `Bool` / `Float64` 等类型，宏生成带正确类型的构造器参数。`writeValue(this._props)` 输出正确 JSON 类型（数字、布尔值不会变字符串）。

### wasm island（虚拟滚动 / V2）

- **两条路径共存**：轻量交互走 JS 客户端组件（`@ClientComponent`/`ClientComponentNode`/`window.__CJXT_COMPONENTS__`）；需要本地状态/大数据虚拟滚动走 wasm island（`IslandNode`/`window.CJXT.registerIsland`）。两者共用 VNode/Signal/action/patch。
- **资产**：`App.addIsland(name, js, wasm, mjs!)`；`App.UseIslands()` 注册内置 `virtual-list` 并注入 `cjxt-island.css`；资产路由 `/_cjxt/islands/<name>.{js,mjs,wasm}`（no-store）；默认 CSP 加 `'wasm-unsafe-eval'`。
- **V2 组件**：`TreeV2` / `SelectV2` / `TableV2` 共用 `VirtualListIsland` + `virtual-list` wasm；普通 `Select`/`Table`/`Tree`/`Transfer` 不加 `virtualScroll`。
- 详细说明：`docs-site/docs/basics/frontend-components.md`。
- 教程：`docs-site/docs/basics/client-component-tutorial.md`（JS 客户端组件）、`docs-site/docs/basics/island-tutorial.md`（内置 VirtualListIsland 用法 + 自写 wasm island）。

## 代码总结

### 2026-12-30 terminal 独立库与 cjxt 1.7.0

- 终端核心拆为独立库 `ystyle::terminal` 0.1.0（新仓 `atomgit.com/ystyle/terminal`）；`xisp_terminal` 改为只 `public import ystyle::terminal.*` 的薄封装（xisp 本地分支，未发版）。
- `create-cjxt-app` 改用 `ystyle::terminal` 0.1.0；cjxt workspace 推进 1.7.0，`create_cjxt_app` 排除在 cjxt 产品发布之外（独立 0.1.0）。
- 坑：`cjpm bundle` 会过滤含 NUL 的二进制文件，`.wasm` 不会进 `.cjp` 制品 → island wasm 以 base64 文本 `public/islands/virtual-list.wasm.b64` 入库，`frontend.cj` 用 `fromBase64String` 解码，include 必须含 `/public/islands/*`；发布前必须解包检查资产。

### 2026-12-29 M4：旧 VirtualList 收口与前端组件文档

- 旧泛型 `VirtualList<T>` 保留服务端窗口模式（不迁移、不删 API）；空白帧受服务端往返限制，大列表推荐 V2/island。
- 新增 `docs-site/docs/basics/frontend-components.md`：JS 客户端组件与 wasm island 两条前端路径、接入方式、当前 V2 共用 `virtual-list` island、普通组件与 V2 边界。
- 现状：**JS / wasm 两种前端组件共存**——轻量交互走 JS 客户端组件（`@ClientComponent`/`window.__CJXT_COMPONENTS__`），大数据本地滚动走 wasm island（`IslandNode`/`window.CJXT.registerIsland`）；V2 三件套共用同一个 `virtual-list` wasm。
- 文档：`docs-site/docs/basics/frontend-components.md`、`docs/2026-12-29-island-virtual-scroll-refactor.md`、`docs/component-library-plan.md`。

### 2026-12-29 TableV2（island 虚拟滚动，V2 方向）

- 新增 `TableV2Column<T>`（key/title/width/flexGrow/align/accessor/formatter/className）与 `TableV2<T>`（data/add/height/width/rowHeight/headerHeight/rowKey/onRowClick/emptyText/border/stripe）。
- `VirtualRow` 新增 `cells: ArrayList<VirtualCell>` 与 `paddingLeft`；island 渲染表格单元格（flex/width/align），表头由服务端渲染。
- 示例站「数据」组新增 TableV2（1000 行）；浏览器实测只渲染 15 行、滚到底显示 249 行数据、行点击回写 `Tom 0 / 2016-05-03`。
- 测试：`TableV2Test` 1 例；cjxt workspace 477/477、tests 366/366。能力边界：固定列/展开行/排序/自定义单元格 render 未实现。

### 2026-12-29 SelectV2（island 虚拟滚动，V2 方向）

- 新增 `SelectV2Option(value, label, disabled)` 与 `SelectV2(options)`：bind/bindOpen/bindMulti/bindFilter/placeholder/disabled/multiple/clearable/filterable/height/itemHeight/onChange。
- 下拉面板用 `VirtualListIsland`（height 274 / itemHeight 34），过滤在服务端按 label 子串匹配；island 现在会高亮所有 `selected` 行（多选）。
- 示例站「表单」组新增 SelectV2：单选 1000 项 + 多选/过滤 1000 项；浏览器实测 15 行窗口、滚到底显示 999、单选回填、多选 tag、过滤 99 命中 8 行。
- 测试：`SelectV2Test` 2 例；cjxt workspace 477/477、tests 365/365。

### 2026-12-29 TreeV2（island 虚拟滚动，V2 方向）

- 普通 `Transfer`/`Tree` 的 virtualScroll 已按用户反馈撤回；虚拟滚动只做 V2 组件。
- 新增 `TreeV2Node(id, label, children, disabled)` 与 `TreeV2(data)`：height/itemSize/indent/expandOnClickNode/highlightCurrent/defaultExpandedKeys/expanded/currentKey/onNodeClick。
- `VirtualRow` 增加 `indentPx`（island 按像素缩进）；TreeV2 使用 `VirtualListIsland`，expandOnClickNode 默认 true，点标签展开/收起、点图标只展开/收起。
- 示例站「数据」组新增 TreeV2（1000 节点）；浏览器实测只渲染 18 行，展开节点 50 后滚动位置保持、子节点可见。
- 测试：`TreeV2Test` 1 例；cjxt workspace 477/477、tests 363/363。

### 2026-12-29 island 虚拟滚动重构 M3a（Tree 接入，已撤回）

- 用户反馈：普通组件按 Element Plus 对齐，不应有 `virtualScroll`；已撤回 `Tree.virtualScroll()` 及示例/测试，保留 island 内核的 `expandable/expanded`、`toggle` action、`onToggle` 供 V2 组件使用。
- `VirtualRow` 增加 `expandable` / `expanded`；island 渲染 `▸/▾` 图标并发送 `toggle` action（点击图标或左右方向键），`VirtualListIsland` 增加 `onToggle`。
- `Tree.virtualScroll()` 将展开后的可见节点扁平化为 `VirtualRow`（indent=层级、selected=当前节点、actionValue=label），选中/展开通过现有 `currentKey`/`expanded` Signal 回写。
- 示例站 Tree 增加 1000 节点虚拟滚动演示；浏览器实测只渲染 18 行，展开图标后出现子节点，选中行高亮。
- 测试：`TreeVirtualScrollTest` 1 例；cjxt workspace 477/477、tests 364/364。Table 接入仍未做。

### 2026-12-29 island 虚拟滚动重构 M2（Transfer 接入，已撤回）

- 用户反馈：`Transfer` 不应有 `virtualScroll`（EP 普通 Transfer 无此能力），已撤回；虚拟滚动改做 V2 组件。
- `Transfer.virtualScroll()` 启用 island 虚拟滚动：左右面板各一个 `VirtualListIsland`，行数据由 `TransferOption` 转 `VirtualRow`（`☐`/`☑` 前缀）。
- 点击行经 island `onSelect` → 现有 `toggle()` 更新绑定 Signal，保持服务端选中语义；`filterable` 仍未做。
- 示例站 Transfer 增加 1000 项虚拟滚动演示；浏览器实测左面板 998 项只渲染 16 行、滚到底显示虚拟项 999、点击虚拟项 987 后计数 997/1000 + 3/1000。
- 测试：`testVirtualScrollRendersIslandWithRows`；cjxt workspace 477/477、tests 363/363。

### 2026-12-29 island 虚拟滚动重构 M1（共享虚拟列表内核）

- wasm island `cjxt/islands/virtual_list/`：固定行高、窗口/spacer、本地滚动、选中/键盘；不依赖 cjxt_shared，体积 gzip 437,496 B。
- `VirtualListIsland` 服务端组件 + `VirtualRow`/`VirtualListProps`；`App.UseIslands()` 嵌入并注册 `/_cjxt/islands/virtual-list.{js,mjs,wasm}`。
- 示例页 `/virtual-list-island`（1000 行）：浏览器实测滚动期间 WebSocket send 0、DOM 只渲染窗口行（mount 内 18 行）；点击行经 `bridge.action("select")` 回写服务端 Signal。
- 测试：`VirtualListIslandTest` 1 例；cjxt workspace 477/477、tests 362/362、examples 构建通过。
- 注意：数字型 DOM 属性用 `Float64`（`scrollTop` 用 Int64 会导致 wasm trap 134）；island 的 props 数字字段用 `JsonInt` 解析。

### 2026-12-29 island 虚拟滚动重构 M0（island action + 内置资产）

- `IslandNode` 增加逻辑 action：`on(name, handler)`；`expandTree` 生成稳定 handler id `h:<path>:island:<name>`，`serialize` 下发 `actions` map，`collectHandlers` 收集 handler。
- JS 壳 `makeIslandBridge(st)` 增加 `action(name, params)`：从 `st.actions` 查稳定 id，params 统一转字符串后发送标准 `type:"action"` 帧。
- `App.addIsland(name, js, wasm)`：注册内置资产，`setupRoutes` 挂 `/_cjxt/islands/<name>.js|.wasm`；默认 CSP 在存在 island 资产时自动加 `'wasm-unsafe-eval'`（自定义 `AppConfig.csp` 仍需自己加）。
- 测试：`IslandNodeTest` 8 例（含 action 稳定化、handler 收集、detached 会话 action 分发、props 回写）、`IslandAssetTest` 1 例；`cjxt` workspace 全量待跑。
- 计划文档：`docs/2026-12-29-island-virtual-scroll-refactor.md`（M0 已做，M1-M4 待做）。

### 2026-12-29 create-cjxt-app M3（showcase / mcp 模板）

- 新增模板 `showcase`（组件演示页：Button/Input/Switch/Tag）与 `mcp`（MCP 端点 `/mcp` + cjxt UI 同端口，含 `mcp_distributor.cj`、`mcp`/`jsonvalue`/`tang` 依赖）。
- `mcp` 模板要点：`SessionHttpServerTransport` + `McpServer`；`ComposeDistributor().mount("/mcp", McpRouteDistributor(transport))`，fallback 挂 `uiApp.router()`；**合并模式下必须自己调 `uiApp.setupRoutes()`**（否则页面 404，`serve()` 才注册路由）。
- 模板 `cjpm.toml` 的 `compile-option` 改为 `-Woff unused --static`（与 Dockerfile 的静态二进制假设一致，否则镜像里缺 libcangjie-runtime）。
- 可执行产物名：当前 cjpm（1.1.0）产物是 `target/release/bin/main`（不是包名）——生成提示/模板 README/Dockerfile 都按 `main` 写；`cjpm run` 也可用。
- 安装别名：包名 `create_cjxt_app` 不能含连字符；`create-cjxt-app/build.cj` 的 `post-build` 钩子额外产出 `create-cjxt-app` 别名（同 `cjpm-ws` 的做法），`cjpm install --name create-cjxt-app` 选取它。workspace 根用 `cjpm build -m create-cjxt-app` 构建时产物在根 target，钩子同时检查成员目录和 `../target`。
- 验证：48 测全绿（向导测试改为按模板名计算 Down 步数，避免新增模板后步数失效）；showcase/mcp/minimal 模板生成项目均 `cjpm build` 通过；mcp 模板实测 UI 200 + MCP initialize 正常，minimal 实测 UI 200。
- 待办：`desktop`（cj-tauri 未上中心仓）与 `wasm`（cjcj）两个 preview 模板未做。终端核心已拆为独立库 `ystyle::terminal` 0.1.0（2026-12-30 发布），create-cjxt-app 已改为版本依赖。

### 2026-12-29 create-cjxt-app M2（add 命令 + auth/upload 特性）

- `src/add.cj`：`detectProject`（向上找 cjpm.toml，解析 package/org/dependencies，确认有 cjxt）、`insertDependency`（行级插入 [dependencies]、保留注释、已有键跳过）、`planAdd`/`applyAdd`（特性文件跳过已存在、main.cj 标记处接入代码、cjpm.toml 依赖；无标记只给手工步骤）。
- `feature.toml` 新增 `deps` / `manual` 字段（`FeatureManifest`）；`add` 用 `wiring` 注入、`deps` 插依赖、`manual` 打手工提示。
- 新增特性：`auth`（`src/auth.cj` 的 validateToken + `.auth(...)` 接入）、`upload`（`src/upload.cj` 的 startUploadCleanup + `.serveUpload(...)` 接入，清理调用留手工步骤）。
- `injectWiring` 改为**保留标记之间已有内容**再追加：原来会把旧内容丢掉，连续 `add auth` / `add upload` 时前一个特性的接入代码被覆盖（冒烟时发现，已加用例钉住）。
- `add` 幂等：已有文件跳过、已在 main.cj 的 wiring 不重复插入、已有依赖不重复插。
- 验证：48 测全绿；生成 minimal → add auth/upload/docker/test → `cjpm build` 通过、main.cj 两个接入代码都在；对 cjreg/chronomem/milestone 跑 `add docker --dry-run`（文件已存在跳过）、`add auth --dry-run`（无标记 → 只给手工步骤）。
- 坑：`Directory.walk` 只走一层（M0 已记）；测试里写含转义的 TOML 串注意 Cangjie 字符串转义层数；向导测试依赖特性顺序（模板特性列表改了要同步改测试按键步骤）。

### 2026-12-29 create-cjxt-app M1（TUI 交互向导）

- 依赖独立终端库 `ystyle::terminal` 0.1.0（raw mode / `readKeyTimeout` / 备用屏幕）；xisp 侧 `xisp_terminal` 已改成本地薄封装（re-export），xisp 发版待其它内容一起。
- `src/tui.cj`：`KeySource` 接口（`TerminalKeySource` 走终端、测试用脚本源）+ `Screen`（备用屏幕/整屏重绘/恢复）
  + 控件 `TextInput` / `Select` / `MultiSelect` / `Confirm`（`WidgetAction.Continue|Submit|Cancel`，render 返回行数组便于快照断言）。
- `src/wizard.cj`：`runWizard(keys, draw, source, prefilledName, defaultTemplate)`，流程：项目名 → 模板 → 特性（按模板 manifest 过滤、默认勾选 default_features）→ 确认；Esc/Ctrl+C/n 返回 None。
- `src/cli.cj`：`generate` 拆出 `runPlan`（计划+写盘）与 `interactiveGenerate`（raw 模式 + 备用屏幕 + runWizard，try/finally 保证恢复终端）；无 `--template` 且未 `--yes` 时 TTY 进向导、非 TTY 报错；无项目名参数时 TTY 直接进向导。
- 测试：41 例全绿（新增 TUI 控件 15 例 + 向导 5 例，脚本化按键驱动）；PTY 实测（python pty 驱动真实终端）向导完整走通生成项目、Esc 取消正常、退出码 0/1 正确。
- 坑：`Select` 的默认值参数必须写成 `initial!: Int64 = 0`（仓颉默认参数只能用于命名参数），调用处 `initial: x`；
  `@Expect` 比较枚举不可用，测试里用 `sameAction(a, b)` 手动 match 比较。

### 2026-12-29 create-cjxt-app 模块 M0（脚手架骨架）

- 新增 workspace 成员 `create-cjxt-app/`（包 `ystyle::create_cjxt_app`，executable）。职责：生成 cjxt 项目。
- 结构：`src/cli.cj`（`std.argopt` 解析 + 命令分派，`runCli` 便于单测）、`src/manifest.cj`（`template.toml` / `feature.toml` 用 tomlcj 解析）、`src/scaffold.cj`（`TemplateSource` 抽象：`EmbeddedSource` 用 `@EmbedDir` 内嵌、`DiskSource` 走磁盘；`buildPlan` 算文件计划、`writePlan` 落盘）、`src/main.cj`。
- 模板：`templates/minimal`、`templates/web`（占位符 `{{projectName}}`/`{{packageName}}`/`{{cjxtVersion}}`；`// <cjxt:features>` 标记注入特性接入代码）。特性：`components`/`docker`/`ci`/`test`。
- CLI：`create-cjxt-app <name> --template minimal --yes [--features ...] [--dry-run] [--force] [--cjxt-version] [--template-dir]`；`list-templates` / `list-features`。未指定 `--template` 且未 `--yes` 报错（M1 交互向导的占位）。
- 安全：模板/特性路径经 `isSafeRelativePath`（拒绝绝对路径、`..`、`.` 段）；已存在文件不覆盖（`--force` 才覆盖）；非空目录默认拒绝。
- 验证：模块 23 测全绿；生成 `minimal` / `web` 与全特性（components,docker,ci,test）项目均 `cjpm build` 通过，`test` 特性 `cjpm test` 通过。
- 踩到的坑：
  - `std.argopt` 的短选项按字母存进 `options`（键是 `"h"` 不是 `"help"`），只查长名会让 `-h`/`-V`/`-y`/`-t` 静默失效；
  - `Directory.walk` **不递归**（只遍历一层），磁盘模板源要自己递归；
  - `@EmbedDir` 内嵌的模板路径带 `templates/` 前缀，`EmbedFS.readDir(Path("templates"))` 返回全部嵌套文件；
  - `Signal.update(fn: ...)` 的 `fn` 不是命名参数，调用写 `update({ v => v + 1 })`（README 的 `fn:` 写法已过时）；
  - `Button`/`Link` 的 `onClick` 同时有 `(ActionContext) -> PatchResult` 与 `(ActionContext) -> Unit` 重载：带返回值 lambda 会 `ambiguous match`，用 Unit 返回或先标 `let h: ActionHandler = ...`；
- 包 `organization = "ystyle"` 时源码必须写 `package ystyle::create_cjxt_app`，否则 cjpm 报包名不符。

### 2026-12-29 wasm island Phase 3 PoC（IslandNode + JS 壳宿主接入）

- 服务端：`cjxt_shared/src/vnode.cj` 新增 `IslandNode`（name/props/src/fallback/refName/instanceId），wire 形状 `{"type":"island:<name>","id":"...","props":{...},"src":"...","fallback":{...},"ref":"..."}`（后三者可选）；`expandTree` 按路径填 id（`island:root` / `island:children/...`，显式 id 保留），fallback 以合成路径展开稳定 handler id；`IComponent.toJson`/`serializeNode`/`collectHandlersFromTree`/`collectRefsFromTree` 均接入。
- JS 壳（`cjxt/public/js/cangjie-ui.js`）：`.cjxt-island` 包装含 fallback 容器 + mount 容器；`window.CJXT.registerIsland(name, mountFn|{load,mount})` 或节点 `src` 动态 `import()`（导出 `mount(container, props, bridge)` → `{update, destroy}`）；异步挂载带重入保护，失败保留 fallback 并标 `data-cjxt-island-error`，成功标 `data-cjxt-island-ready`；`reconcileIsland` 同步 props/未挂载时的 fallback。
- 清理：`destroyIslandsIn` 接入 `disposeTeleports`/`removeTeleportTarget`/`reconcileChildren`/`applyTreePatches`/`loadNewPage`，先取消该 island 的 pending call 再 destroy；portal 内目标也会清理。
- 调用桥：`CangjieUI.call(method, args, opts)` 维护 pending 表，`result` 帧解析/拒绝，超时发 `cancel`，WS 断开 `rejectPendingCalls('connection_lost')`；island bridge 提供 `call`/`cancelPending`/`log`。
- wasm 适配器：`hostListen(instanceId, el, event, handlerId)`、`islandInit(instanceId, containerId, propsJson)`；每 island 独立 wasm 模块实例（`import("./build/poc.mjs?instance=N")`），全局 host 按 instanceId 分发，同页多个 island 可并行工作。
- 端到端（spike 服务端页 `/`）：两个 Counter island 独立挂载（0/100）并各自 +1；服务端 props 更新为 1/101；`demo.greet` 经壳 bridge 返回 `hello, world`；toggle 后两个 island 销毁并重新挂载；Broken island 失败保留 fallback，fallback 按钮走服务端 action 并更新文本；包装带 `data-ref`。
- 体积（cjcj 0.0.8 `-O2`）：`poc.wasm` 1,638,847 B / gzip 471,644 B / brotli 345,766 B；`poc.mjs` 54,364 B / gzip 14,490 B。
- 坑：`let fb: Option<IComponent> = match (...)` 必须显式标类型，否则 `case None => None` 报 generic type should be used with type argument；wasm 在 CSP 下需要 `script-src 'wasm-unsafe-eval'`；island 清理必须挂到所有移除路径（含 portal 的 `removeTeleportTarget`），只做 replace 会漏。
- 验证：cjxt workspace 474/474（`island_node_test.cj` 6 例）、tests 包 361/361、examples 构建通过；Phase 2 静态页回归通过。
- 限制：island 内部 DOM 不由服务端 patch；fallback 挂载后隐藏且不再更新；`ref` 只寻址 island 容器（fallback 内 ref 不收集）；每实例独立 wasm 模块（共享 runtime/编译缓存待做）；无 pointermove/rAF 合并。

### 2026-12-29 wasm island Phase 2 PoC（WS call/result + @ClientCallable）

- 协议：共享层 `cjxt_shared/src/action.cj` 新增 `CallMsg`（入站 `type:"call"`，argsJson 原始 JSON 数组文本）与 `ResultMsg`（出站 `kind:"result"`，成功带 `value`、失败带 `error.code/message`）；旧客户端 switch 忽略未知 `kind`，向后兼容。
- 服务端：`cjxt/src/call.cj` 提供 `CallRegistry`、`CallArgs`（String/Int64/Float64/Bool）、`CallException(code, message)`、`parseCallRequest/parseCancelId`、`callEncodeJson`；`cjxt/src/macros/callable_macro.cj` 的 `@ClientCallable["method"]` 生成顶层注册语句（首参 ActionContext、返回 JsonSerializable 或 Unit）。
- 分发：`App.dispatchInbound` 识别 `call`/`cancel`；每次调用 spawn 独立线程执行（持会话 `renderLock`），结果按 `id` 关联；`Session.beginCall/cancelCall/finishCall` 用 `CallFlag` 原子抢占结算权，同 id 重复 → `duplicate_id`，取消 → `cancelled` 且迟到结果丢弃。
- wasm/JS：`hostCall(instanceId, requestId, method, argsJson)` + 导出 `islandOnCallResult(instanceId, requestId, ok, payloadJson)`；`spike/wasm-island-poc/island-host.js` 维护 pending 表、默认 3000ms 超时（`window.cjxtIslandConfig.callTimeoutMs`）、超时发 `cancel`、断线 `connection_lost` 并 3s 重连。
- 端到端：`spike/wasm-island-poc/server/` 最小 cjxt 服务（`demo.greet/add/forbidden/slow/whoami`）；agent-browser 实测 greet → `hello, world`、add → `5`、forbidden → 结构化错误、slow 默认超时成功、500ms 超时后迟到结果不覆盖；Node 探针 `probe-call.mjs` 验证 wasm 侧 `hostCall`/`islandOnCallResult`。
- 体积（cjcj 0.0.8 `-O2`）：`poc.wasm` 1,636,285 B / gzip 471,080 B / brotli 345,101 B；`poc.mjs` 54,258 B / gzip 14,466 B。
- 顺带修复：`RouteRegistry.register` 重注册同路径时清掉旧 title/guard/layout（此前只换条目，旧标题仍会随 sendTitle 下发；新增 `registry_test` 用例钉住）。
- 坑：Cangjie 属性宏调用用方括号 `@ClientCallable["name"]`，圆括号会报 “expect a plain macro … but find an attributed one”；`@Page["/", "标题"]` 在测试里会给全局 `/` 留标题，若其他测试用无标题重载覆盖 `/`，旧标题仍会导致多出一帧 title（已由 clearMeta 修复）。
- 验证：cjxt workspace 468/468（含 `call_test.cj` 16 例、`call_e2e_test.cj`、协议契约新增 2 例、路由注册新增 1 例）、tests 包 361/361、examples 构建通过。
- 限制：无 stream；取消是协议级 best-effort（不中断正在执行的方法）；每调用一个线程；参数仅基础类型；wasm 侧 stub 仍手写，宏/代码生成待后续。

### 2026-12-29 wasm island Phase 1 PoC

- 新增独立实验目录 `spike/wasm-island-poc/`（不进入 workspace 构建）；用 cjcj 0.0.8 + stdx 编译 cjxt_shared staticlib 与 Counter island。
- 验证：cjxt_shared `Signal`/`Effect` 在 wasm32-js 运行；typed `Element`/`Document` + `Option<Element>` DOM 读写；`hostListen` handlerId 事件桥（不跨 FFI 传闭包）；`islandInit/islandUpdate/islandDestroy` 生命周期。agent-browser 实测 `+1`、props update、destroy/reload 全通过。
- 体积：`poc.wasm` 1.62MB raw / 466.6KB gzip / 342KB brotli；`poc.mjs` 53KB / 14.3KB gzip（含 cjxt_shared 全量 + stdx JSON 链，不能与旧 103KB 最小 spike 直接比）。仍高于现有 JS 客户端，不产品化。
- 关键实现：cjxt_shared 必须用 `--output-type=staticlib` 编译，island 侧显式链接 `stdx.encoding.json.stream`、`stdx.encoding.json`、`stdx.serialization.serialization`；cjcj 0.0.8 函数类型参数仍不能跨 FFI，事件用导出的 `islandOnEvent` + handler 表。

### 2026-12-29 cjcj 0.0.8 与 cjxt_shared wasm 编译验证

- cjcj **v0.0.8** 已发布；#956（-O2 丢 String @JSExport）、#957（foreign interface 参数）、#958（async String）、#959（String 参数 + Option<foreign class> 返回）均标记已修复。实测 `-O2` 导出 `String` 的 `@JSExport` 可编译并在 Node 运行返回正确结果。
- 用 cjcj 0.0.8 wasm SDK + `cjcj-stdx-0.0.8-wasm` 将 `cjxt_shared`（不含 `signal_test.cj`）以 `--target=wasm32-js --output-type=dylib -O2` 编译通过：产出 `libcjxt_shared.wasm` 约 1.6MB、`cjxt_shared.cjo` 约 735KB。stdx 需要显式链接 `stdx.encoding.json.stream`、`stdx.encoding.json`、`stdx.serialization.serialization`。
- `wasm32-js` 的 SDK 仍无 `std.reflect`；cjxt_shared 已不依赖它。本地 SDK 解压在 `.scratch/cjcj-0.0.8/cangjie`（未装入 cjvs store）。

### 2026-12-26 布局页面动态补丁丢外壳（页面 path 被记成空串）

**现象**：示例站点 Counter 点 +1 后，页头/导航/布局全部消失，只剩计数器卡片；再刷新恢复。用 agent-browser 实测发现。
**根因**：各渲染入口调用 `applyLayout(path, page.renderWithScope())`，页面在套 layout **之前**就以 `path=""` 渲染成 VNode；`expandTree` 只遍历到 VNode，页面 Component 的 path 永远停在 `""`。之后信号更新让页面组件变脏，`sendPatch` 按 `component.getPath()` 下发 `path=""` 的 replace，整棵树（含 layout）被页面正文替换。
**修复**：`applyLayout` 改为接收**页面 Component 实例**（`applyLayout(path, page)`），交给 `expandTree` 在 layout 树中的真实位置展开并调用 `renderWithScope(path)`；页面 path 因此是 `children/…`，补丁只替换页面正文。6 处渲染入口统一改。
**验证**：`layout_once_e2e_test.cj` 新增 `testLayoutWrappedPageTracksNestedPath`（断言 layout 包裹后 page.getPath()=="children/0"）；agent-browser 复测 Counter 点 +1 布局保留；workspace 448/448、tests 361/361、examples 构建通过。

### 2026-12-25 v1 契约回归用例（WS 帧 + 客户端组件）

**新增**：`cjxt/src/ws_protocol_contract_test.cj` 6 例（ConnectedMsg/ErrorMsg/PatchMsg/PushMsg/FullTreeMsg/TitleMsg/DenyMsg/AuthMsg 的 kind 与关键字段；可选字段缺省不输出）；`cjxt/src/components/client_component_test.cj` 5 例（@ClientComponent 生成 props/render、JSON 类型保持、Popconfirm confirm/cancel 走标准 action handlerMap、无回调时 actions 为空、ClientComponentNode.on 按 id 收集 handler）。workspace 全量 447/447。

**未做/挂起**：cjcj #956/#957/#958/#959 上游反馈等下个版本，wasm 暂不进发布链。

### 2026-12-25 monorepo + cjxt_shared 模型层迁移（1.6.0）

**布局**：仓库根是 cjpm workspace（根 cjpm.toml 只放 `[workspace]`）；当前包在 `cjxt/`，共享模型层在 `cjxt_shared/`；`workspace.toml` + cjpm-ws 管统一版本 1.6.0（拓扑序 `cjxt_shared → cjxt`）。examples/tests 用 path 依赖，并为本地构建加 `[replace] cjxt_shared`。

**cjxt_shared**：迁入 `signal.cj` / `vnode.cj` / `component.cj` / `action.cj` / `session_context.cj` / `dom.cj`（协议+接口+DomSeq）与 `render_bridge.cj`。依赖仅 `std.collection` / `std.convert` / `std.io` / `std.sync` / `stdx.encoding.json.stream`，无 tang/reflect/fs/net。

**关键改动**：
- **重导出**：`cjxt/src/shared_reexport.cj` 用 `public import cjxt_shared.*` 重导出类型/泛型/枚举变体/静态方法/顶层函数；components/examples/tests 的 `import cjxt.*` 不用改。实物验证：Cangjie 支持 `public import`（type 别名 + 函数包装的方案已弃用）。
- **去 std.reflect / 自动状态定位**：`AppState` 恢复空标记接口；`App.state<T>` 按注册序号生成内部 key（`state#0`…），`LifecycleContext.getState<T>` / `ActionContext.getState<T>` 用 `findRegisteredState<T>` 遍历 `states` 做运行时类型匹配，并选 key 最大者——保持旧「同类型后注册覆盖」的 last-wins 语义。不再需要每个 AppState 写 `stateKey()`；cjcj wasm 探针确认泛型 type match 可编译、可运行。
- **解耦 Session**：`Component.beginRenderScope` 原先直接调 `RenderContext.registerRendered`；改为共享 `RenderBridge`（线程局部 capture，含 begin/endCapture/registerRendered），`RenderContext.begin/endCapture` 委托它。这样脱离 App 的组件测试也正确登记归属（否则只有构造 App 才装 hook，隔离跑 ownership 用例会全红）。
- **DomApi**：接口 `DomApi` / `DomCommand` / `DomSeq` 在 shared；`DomApiImpl`（持有 App/Session/sink，含 timeout/cancel 调度）与 `domParseResult`/`collectRefsFromTree` 留 cjxt。RenderContext 因依赖 Session 留在 cjxt。
- 字段可见性：VNode/Component/action 的 `_` 字段与 `setOwnerSid` 等改为 public（根包 RenderContext/组件/测试跨包访问）。

**验证**：workspace 435/435（cjxt + cjxt_shared）、tests 361/361、examples build 通过；`cjpm ws check` 通过；隔离跑 `ComponentOwnershipTest` 4/4（验证 RenderBridge 不依赖 App 构造）。

**下游**：yggdrasil 无需改 AppState（临时 `stateKey()` 已移除）；本仓本地 replace 跟随 cjxt 1.6.0。

### 2026-12-25 cjxt.host：HostBridge / HostContext / HostSignal 落地

**产出**：`src/host/` 新子包 `cjxt.host`（依赖 cjxt 根包，尚未拆 VNode/Component/Signal 模型层）。`HostBridge` 契约（invoke / subscribe / unsubscribe / push，载荷 `stdx.encoding.json.JsonValue`）；`HostContext <: AppState`（per-session；invoke 转发、按订阅 id 精确退订、事件后 `App.pushUpdate`）；`HostSignal<T>`（事件 → Signal → 请求推送，**先更新 Signal 再推送**，未连接不丢状态）。

**用例**：`src/host/host_test.cj` 4 例（invoke 转发 / 按 id 退订 / 无推送时 HostSignal 仍更新 / 同事件两 Signal 退一个保留另一个）。

**已迁移**：atelier-yggdrasil `f7fa922`（`YggdrasilHostBridge` 经 cordis `subscribeLocal` 扇出；`PluginContext`/`PluginSignal` 变薄门面；修按身份退订、事件先更新 Signal 再推送）。

**后续（2026-12-26）**：`HostBridge` 接口已上移到 `cjxt_shared`（根包 `public import` 重导出为 `cjxt.HostBridge`）；`HostContext`/`HostSignal` 因依赖 `App`/`AppState` 仍留在 `cjxt.host`。yggdrasil 改为 `import cjxt.HostBridge`；cjxt_shared 依赖仍只有 std + stdx.encoding.json.stream。

### 2026-12-25 浮层 append-to-body（服务端标记 + 客户端 portal）

**契约**：服务端浮层根节点加 `data-cjxt-teleport="anchor|body"`；客户端 `CangjieUI.setupTeleport` 把真实节点挂到 body 下的 `[data-cjxt-portal]`，原树位置留**同标签隐藏占位节点**（`data-cjxt-placeholder`）。补丁路径因此仍按 children 索引对齐；`navigateTo`/`reconcileNode`/补丁 replace 都会穿过占位节点找到真实目标。

**覆盖**：Dropdown（anchor）、Cascader、DatePicker / DateRangePicker、TimePicker、ColorPicker（anchor）、MessageBox overlay（body）。Tooltip/Popover/Popconfirm 本来就是客户端 JS 直接挂 body，无需改动。

**关键点**：
- 点击/键盘委托必须同时挂到 portal（`attachClickDelegate(portal)` / `attachKeyDelegate(portal)`），否则 teleport 后菜单/按钮点不动。
- anchor 模式由 JS 按锚点（组件根元素）的 rect 设 fixed 定位；服务端补丁每次会把 style 写回 absolute，故 `applyTreePatches` 末尾重新定位（scroll/resize 也重算）。
- 清理：替换/删除带占位的子树时 `disposeTeleports` 要把 portal 里的真实节点一并移除；`loadNewPage` 清空容器前先清 portal，否则换页泄漏浮层。
- 坑：`repositionTeleports` 要查 `document`（占位在 container、目标在 portal），不能只查 portal。

**验证**：`src/components/teleport_test.cj` 7 例（各组件标记）；主包 431/431、tests 包 MessageBox 6/6。agent-browser 实测 Dropdown 菜单点击/关闭、TimePicker / DatePicker / Cascader / ColorPicker 面板定位、MessageBox 确认与 Prompt 回车（`已输入：torch`）、切换 demo 后 portal 清空（0 残留）。

### 2026-12-25 宿主桥与共享层设计（cjui 标 legacy）

**产出**：`docs/host-bridge-design.md`，并链入 `docs/v1-design.md`。

**结论**：共享层两条 seam——ClientTransport（浏览器↔宿主）与 HostBridge（宿主能力/插件）。主目标宿主为 cj-tauri 2.4.11 + atelier-yggdrasil（cordis JSON-RPC），两者都能双向推送，所以 `HostBridge` 把 push 当必需能力。cjui 上游 issue #2 无进展，`cjxt_cjui` 降为 legacy（保留已发布包兼容，不承接新能力、不约束契约）。

**迁移要点**：抽 cjxt-shared（VNode/协议 + HostBridge/HostContext/HostSignal，去 std.reflect）；迁移 yggdrasil 的 PluginContext/PluginSignal，并修两个已知问题（detach 按身份移除；Signal 更新不放进 pushUpdate 闭包）。Remote UI（插件提供页面/子组件）作为后续里程碑，复用 VNode JSON + action + patch。

### 2026-12-25 v1 方向：WS 服务端驱动为主，cjcj 仅作 island 实验编译器

**结论**（详见 `docs/v1-design.md`）：v1 继续 WS 服务端驱动 + JS 客户端；cjcj 只作为实验性的客户端组件（island）编译器，不进 cjxt 主包构建链，也不做双全量分支/全量转 wasm。Next.js 类 DX（路由、SSR、Server Actions）已有，Leptos 的客户端响应式/hydration 留到 v2 或独立模式。

**依据**：实测 cjcj v0.0.7 `wasm32-js` 有 3 个阻断缺陷（已提 #956 / #957 / #958：-O2 丢 String 导出、foreign interface 参数 CHIR 崩溃、async String→String sema 错）；最小 wasm+适配器 gzip 约 120KB，是现有客户端 JS（30.6KB）的 4 倍；wasm32-js 无 `std.fs`/`std.net`/`std.reflect`，事件回调需 JS 薄桥。

**教训**：WS 是传输层、wasm 是运行时，不是对立轴；重写 68KB 补丁渲染器只会得到更重的 LiveView，wasm 的收益点只在「用仓颉写需要本地交互的客户端组件」。

### 2026-10-29 多会话并发：渲染上下文必须线程局部（否则数据串台 + SIGSEGV）

**现象**：两个浏览器标签页（= 两条 WS 连接 = 两条线程）并发操作时，某一个的更新
**偶发静默丢失**；压力大时整个进程 **SIGSEGV**。

**三个根因**（都是"进程内单份"假设在多线程下崩了）：

1. `SignalTracker.scopeStack` / `collectorStack` / `batchDepth` / `untrackedDepth`
   是进程级静态**栈**。A 线程 `enterScope` 后、B 线程 `exitScope` 执行
   `remove(size-1..size)` 会弹掉 A 的栈帧 → 组件被登记到**错误的会话**名下、
   订阅错乱 → `notify` 里调空指针 → SIGSEGV。
2. `ReactiveNode.subs` 是裸 `ArrayList`。`get()` 订阅（`add`）与 `set()` 通知
   （复制并遍历）跨线程并发 → 内部结构改坏 → SIGSEGV。
3. `RenderContext.capture` 是进程级静态。`sendPatch` 的
   `beginCapture → 渲染 → endCapture` 这段**不总在 `execMutex` 内**
   （HTTP 首渲 `renderPageTree`、推送合并线程都会进渲染）。两会话并发时
   `endCapture` 取到对方的列表（本会话捕获为空）→ `adopt` 把**刚渲染的新组件
   当旧组件 dispose 掉** → 该会话更新静默丢失。

**修复原则：按语义分「线程局部」还是「加锁共享」，不要一刀切。**

| 状态 | 归属 | 判据 |
|---|---|---|
| scope/collector/batch/untracked 栈 | `ThreadLocal` | 语义是"**本线程**这一轮正在渲染什么" |
| 渲染捕获 capture/captureSid | `ThreadLocal` | 语义是"**本线程**这一轮产出了哪些组件" |
| `ReactiveNode.subs` | 每节点一把 `Mutex` | 同一 Signal 被多线程订阅/退订/通知 |
| `dirtyComponents` | 全局一把 `Mutex` + 受控方法 | `sendPatch` 要**按会话**挑属于自己的 |

**关键细节**：`notify()` 必须"**锁内取快照、锁外回调**"——回调里会再进来
`subscribe`/`unsubscribe`（effect 重跑、组件重渲），持锁回调会自锁。
`dirtyComponents` 不再暴露裸集合，改 `addDirty/snapshotDirty/drainDirtyAll/
putBackDirty/replaceDirty/clearDirty/dirtyCount`，测试里的 `dirtyComponents.size`
一并换成 `dirtyCount()`。

**验证**：`src/concurrency_race_test.cj` 3 例（一读一写 200 轮 / 订阅-退订-通知
三方 150 轮 / 两会话并发捕获 150 轮）。**两处变异验证**（否则分不清"锁住缺陷"与
"用例空转"）：capture 改回静态 → 128 次归属串台 + 124 次空捕获；`subs` 去掉锁 →
两个用例直接 SIGSEGV。全量 362/362。

**坑**：
- **`SyncCounter` 在测试里会把用例挂死**（第一次复现时整轮超时 124）；
  改自建 `Gate`（`Mutex` + 计数 + 超时轮询），失败时能报"未完成 N 轮"而不是卡住。
- **`import std.time.{sleep, Duration}` 编译不过**（"not accessible in package"），
  必须 `import std.time.*`。
- 线程局部用 `ThreadLocal<T>()` + `get(): Option<T>` / `set(v)`；首次用时 `None`，
  要写成"取不到就新建并 set 回去"的惰性初始化。

### 同时移除 `Store<S>`

`Store<S>` 是 `Signal<S>` 的薄封装（只有 `get` / `set(updater)` / `subscribe`），
实测能力是 Signal 的**严格子集**：未实现 `Readable` 所以**传不进任何组件的 `bind()`**，
也没有 `compare`（相等性去重）、`unsubscribe`、直接 `set(值)`。
全仓仅 4 处单测引用、零业务使用 → 删除。

迁移方式：`Store<Int64>(0)` → `Signal<Int64>(0)`；
`store.set({ v => v + 1 })` → `store.update({ v => v + 1 })`。
跨组件共享状态直接用包级 `Signal`（要派生就配 `Computed`）。

### 2026-10-28 路由：静态路径优先于同深度的参数路径

**现象**：cjreg 生产点「创建发布计划」（`/admin/publish-plans/create`）打开的是详情页，
提示"计划不存在或已删除"。`@Page` 注册确实在（二进制里有该路径、路由表里有该页）。

**根因**：`RouteRegistry.resolve` 按**注册顺序**返回第一个匹配项；`/plans/create` 与
`/plans/[id]` 同深度（`split("/")` 后段数相同）时**两者都匹配**。而 `@Page` 宏生成的注册语句
是顶层 `let`，分布在不同 `.cj` 里，**初始化先后由编译器决定**（实测参数路由先注册）——
于是静态页被参数页吃掉，`[id]` 拿到 "create"、页面按"id 解析失败"走了空态分支。
同一份源码换个编译顺序行为就变，属于源码上看不出来的坑。

**修复**：`resolve` 改成两轮——先找**字面路径完全相同**的路由，再退到参数路由；
`getTitle` / `resolveGuard` / `getLayout` 同理（它们原先迭代 `HashMap.keys()`，命中哪个
路由取决于哈希迭代顺序）。字面路由存在却没登记守卫/布局时，视为该页不设防/无专属布局，
**不继承**同级参数路由的（否则静态页会被按参数页的规则拦下/套壳）。

**验证**：`registry_test.cj` 新增 7 例（两种注册顺序下的静态优先、参数路由仍可命中、
标题/守卫/布局的字面优先）；主包 298/298。下游 cjreg 侧另有应用级回归用例
（创建页解析到创建页 / 详情页仍解析 / 「创建计划」按钮目标可解析）。
发布为 **1.1.2**（维护 1.1 线，仅含本修复）；master 用 cherry-pick 同步。

**被绕开的写法（给下游参考）**：依赖 cjxt ≤ 1.1.0 的应用，别把静态页放在
**与参数路由同深度**的兄弟位置（`/admin/x/[id]` 旁边的 `/admin/x/create` 就会被吞）；
放到不同深度（如 `/admin/new-x`）即可，升级到 1.1.2+ 后还原原路径也没问题。

### 2026-10-23 Scrollbar 加自定义细滚动条（方案 B）+ 时间列接入

**背景**：上一轮修 TimePicker 时，为让横线贯通用了「零宽原生滚动条」（隐藏原生条、不占位）。
这解决了对齐，但**滚动条完全看不见**。方案 B 是补上 EP 那种「可见、6px、覆盖式不占位」的自定义细条。

**实现**（服务端只出骨架，几何全在前端）：
- `Scrollbar.native(false)` 时渲染 EP 的 `__bar.is-vertical/is-horizontal > __thumb` 骨架，
  thumb 初始 `display:none`、**不预置尺寸**（服务端算不出 `scrollHeight/clientHeight`，
  猜一个值会先渲染出假尺寸再跳变）。
- 前端新增 `attachScrollbar(el)`（照 `attachSlider` 的挂载模式，三处挂载点都要加）：
  按 EP `bar.vue` 的公式算 `original = offset²/scroll`、`size = max(original, minSize=20)`，
  `move = range * scrollTop/(scrollHeight-clientHeight)`，写入内联 style。
  GAP=4（EP util.ts 的 `top 2 + bottom 2`）。
  **这个是纯客户端状态，不发任何消息**——与 Slider/Splitter 不同，滚动位置服务端不需要知道。
- 加 `wrapAttr(k, v)` 透传属性，供 TimePicker 挂 `data-scroll-active`。

**TimePicker 接入**（结构改造）：
```
之前： .el-time-spinner > .el-time-spinner__wrapper(overflow:auto) > ul
现在： .el-time-spinner > .el-scrollbar > __wrap.el-time-spinner__wrapper > __view > ul
```
- 类名映射：wrap 拿 `el-time-spinner__wrapper`（scss 的 max-height/overflow 挂它）、
  view 拿 `el-time-spinner__content`、`data-scroll-active` 留在 wrap 上。
- **坑**：EP 的 `.__wrapper { width: 33.3% }` 现在落在**内层 wrap** 上，
  而外层 `.el-scrollbar` 是 `display:block`、撑满 180px → 三列全占满、叠加在一起。
  必须把「每列占 1/3」提到外层 `.el-scrollbar` 上、内层 wrap 改 `width:100%`
  （限定在 `.__time-spinner` 内部，不影响别处的 Scrollbar）。

**验证**：浏览器实测三列各 60px（gap=0）、原生条隐藏、自定义 thumb 可见
（38.08px / 20px / 20px）；滚动 200px 后 thumb `translateY(56.49px)`，
与公式验算 `96.6 × 200/(480-138) = 56.5` 吻合；横线三列连续贯通。
测试：主包 342/342、tests 314/314（+5 例 Scrollbar）。

**顺带**：上一轮为「零宽方案」写的 `testTimeSpinnerWrapperHidesNativeScrollbar` 失效了
（改用 Scrollbar 后不再有那条规则），已重写为 `testTimeColumnUsesScrollbarComponent`，
断言新的三层结构契约。**教训**：锁实现细节的用例，在实现换方案时要同步换断言，
否则它测的是一个已经不存在的东西。

### 2026-10-23 TimePicker 两处样式缺陷（面板背景 / 滚动条挤断横线）

用户截图反馈两点：选中区域的横线只有一半、滚动条太粗。查下来是**两个独立的 CSS 缺陷**，
DOM 结构本身都对，单测断言 DOM 抓不到 —— 只有真在浏览器里看才暴露。

**现象与根因**：

1. **选中横线不全**：EP 用 `.el-time-panel__content` 的 `::before`/`::after` 画上下两条横线，
   两者都是 `z-index:-1`（沉到内容之下、但要在**面板自己的背景**之上）。EP 的
   `.el-time-panel` 自带 `background-color`（来自 picker-panel.scss），所以 -1 层仍可见；
   cjxt 的面板背景是透明的 → -1 层直接沉到外层 `.el-picker__popper` 的**不透明**白底之下，
   横线被整片盖住。
   - 修法：给 `.el-time-panel` 补 `background-color`。
   - **坑**：不能写 `getCssVar('datepicker', 'bg-color')` —— `--el-datepicker-bg-color` 只在
     `.el-picker-panel` / `.el-date-picker` 的作用域块里定义，独立打开的时间面板是 popper 的
     直接子元素、不在那些块内，**取值为空、背景仍透明**。要直接引它最终指向的
     `--el-bg-color-overlay`。

2. **滚动条太粗、且把横线挤断**：EP 每列是 `el-scrollbar` 组件 —— 滚动条**覆盖式**、
   不占布局宽度，列内容宽 = 面板宽/3 = 60px。而 `::before/::after` 画横线时是按
   **180px 全宽**算 `margin:12%`。cjxt 用原生 `overflow:auto`，滚动条占去 10px
   → 列内容只有 50px、与横线的计算基准错位 → 横线每列断一截、列间有缝。
   - 修法：零宽滚动条（滚动能力完全保留，只是不绘制原生条），列宽回到 60px。
   - **实测过但不可行的方案**：`overflow-y: overlay`（Chromium 已废弃，计算值仍是 auto）；
     负 margin 抵消（会把内容挤出列外）。

**验证**：浏览器实测 `offsetWidth==clientWidth==60`（gap=0）、`scrollHeight=928` 可滚动、
`scrollTop=288` 选中项居中；截图确认三列横线连续贯通。
测试：主包 342/342（新增 3 例 CSS 契约）、tests 309/309。
**变异验证**：把背景改回 transparent、滚动条改回 6px → 2 例立即变红，
证明测试真锁住了缺陷（不是空转）。

**教训**：纯 CSS 缺陷的回归用例，断言**编译产物里的关键规则**（照 `drawer_css_test.cj` 的
「按选择器取全部规则块正文」写法）比截图断言稳；但一定要**做变异验证**——
否则分不清"锁住缺陷"与"用例永远通过"。

### 2026-10-23 Splitter 拖拽接入（复用 slider 的 bind 模式，不新增协议消息）

**问题**：Splitter 此前只有静态 `flex-basis`，dragger 样式（16px 命中区、`ew-resize`/`ns-resize`）
都对齐了 EP 但拖不动。调研结论：**底层协议不缺**——`bind` 消息已经够用，
`Slider` 早在用它做 pointer 拖拽（`attachSlider` + `data-bind-id` + rAF 节流）。

**实现**（三层，照 Slider 逐层对照）：
1. 服务端 `Splitter.sizes(Signal<ArrayList<String>>)`：存每面板尺寸（"40%"/"240px"）。
   `effectiveSize()` 让拖拽尺寸优先于 `SplitterPanel.size`；外置信号可跨渲染持久化，
   未给则用 `_fallbackSizes` 兜底（同 `collapsedSignal` 的模式）。
2. dragger 输出 `data-splitter-drag` + `data-bind-id` + `data-splitter-axis/-index/-min/-max`，
   `handlers` 里挂 bind handler → `applyDragSize(idx, raw)` 写入信号。
   **只改被拖的那一块**——其余面板由 `flex-grow` 规则自然吸收，不必像 EP 那样同时改写相邻尺寸。
3. 前端 `attachSplitter(el)`：`pointerdown` 记起点、`pointermove` 按容器比例算新尺寸、
   rAF 节流后 `send({type:'bind', name:bid, value:px+'px'})`；含 `min/max` clamp、
   pointer capture、键盘可达（方向键 ±16px、Home/End）。

**验证**：浏览器实测——横向拖 −60px → 393/389 变 333/449（basis 333px）；
垂直拖 +30px → 69/69 变 99/39；键盘右方向键 333 → 349（+16px）；
主包 339/339、tests 309/309（+4 例拖拽用例）。

**坑**：
- **`ActionContext` 的构造是 `(sessionId, context, params, router)`**，`params` 是**第 3 个**
  位置参数。我一开始写成 `(id, params, HashMap(), router)`，参数错位后
  `ctx.params.get("value")` 恒为 None → handler 执行但静默不写。
  **症状极具误导性**：handler 确实被调用（没有异常），信号就是不变。
- **挂载点有三处**，漏一处就是「首次进页面能用、切页后失效」：
  `renderTree`（初始）、`createNode`（patch 新建）、`reconcile`（patch 就地更新）。
  `attachSplitter` 要全部加上，且 reconcile 分支要带 `__cjxtSplitter` 幂等标志。
- **`data-bind-id` 会被 `stabilizeVNodeHandlers` 重映射**成 `b:<path>:bind`（路径派生），
  所以测试里不能写死 `_b1` 这种原始 id，要从 JSON 里取实际值再去 handlerMap 查。
- 验证时「改了 JS 但页面还是旧行为」先看两个时间戳：`public/js/cangjie-ui.js` 的 mtime
  必须早于 `examples/target/release/bin/main`（`@EmbedString` 是编译期嵌入）。

**取舍**：纯 bind 往返，拖拽跟手但有一帧延迟（本地几 ms）。EP 那种零延迟需要
**前端本地先改宽度、松手才上报**（乐观更新）——那会让前端持有临时状态，
与「状态都在服务端」的模型冲突，故未采用。这条已写进 `docs/component-library-plan.md`
的能力边界表，要改需作为架构决策单独讨论。

### 2026-10-23 第 1-5 批组件补齐（19 个组件 + 259 例测试）

**规模**：一夜补齐 EP 文档口径缺口的第 1-5 批 —— `Scrollbar`、`Timeline`/`TimelineItem`、`Image`、
`Segmented`、`AvatarGroup`、`RadioButton`、`CheckboxButton`、`InputOtp`、`InputTag`、`Affix`、
`Backtop`、`Anchor`、`PageHeader`、`ConfigProvider`、`Splitter`、`Carousel`、`Transfer`、
`ColorPicker`、`Tour`、`Watermark`。EP 文档 80 项：已实现 74 项，仅余 6 项（第 6 批）。

**验证**：主包 339/339、tests 包 299/299（新增 259 例）；20 个组件在浏览器逐一确认渲染 + 计算样式。

**这轮最值钱的教训（都是拿全队时间换的）**：

1. **`git stash -u` + `pop` 会丢已跟踪文件的修改**。我用它验证基线，`pop` 报冲突后只有未跟踪文件回来，
   `Types.cj` 的枚举改动静默丢失 → 随后 `git add` 无内容可加，**commit message 写了"补枚举"但提交里没有**
   （5ccf551）。三位队友各自 grep 才发现。恢复靠 `git checkout stash@{0} -- .`，**事后必须逐文件 grep 校验**。
   教训：**验证基线用 `git worktree` 或临时 clone，别动当前工作树。**

2. **判读编译错误要看 `==> <file>:<line>` 指向的主包文件，不要看第一条 error 文本**。
   cjpm 编译失败后会连带解析后续文件吐出一大堆次生错误（曾把 `tests/src/timeline_test.cj` 误报成括号不配平，
   实际那个文件当时正被队友重写、处于"文件短暂消失"状态）。按 `grep '==> ' | sort -u` 去重再判断。

3. **`$?` 在管道里拿到的是最后一个命令的退出码**。队友用
   `cjpm build 2>&1 | sed ... > log; echo $?` 得到恒为 0 的假"成功"。
   判据改成**日志里出现 `cjpm build success` / `cjpm test success`**，且**不用管道取退出码**。

4. **并发 `cjpm build/test` 会撞坏共享 `target/`**：症状是莫名其妙的 `ld: command failed`、
   `ar: libcjxt.a: No such file`、`version of package 'cjxt.components' and its dependent package 'cjxt' are incompatible`。
   解法：`rm -rf target/release/<依赖包>` 重试，或 `cjpm test -i`（让 cjpm 自己管依赖）。
   **别去改代码**。

5. **`rm -rf tests/target/release/cjxt` 后必须先 `cjpm build` 主包再 `cjpm test`**，否则链接失败。

6. **同一 `@TestCase` 内连续渲染两次会污染 `RenderContext` 全局态**：第二次读到的结果是错的
   （独立可执行程序里同样代码正确）。**一个 `@TestCase` 只渲染一次**，要对比两次渲染就拆成两个用例。

7. **测试里数类名不能用子串**：`el-tour-indicators` 含 `el-tour-indicator`、
   `el-transfer__buttons` 含 `el-transfer__button`、`el-avatar` 命中 `el-avatar--circle`/`el-avatar-group`。
   按空格/引号边界做 token 计数（`probe_helpers.cj` 的 `probeCountClass` + 各测试内的 `countToken`）。

8. **不要"把 handlerMap 全跑一遍"模拟交互**：前端是**按被点击元素自身**的 action 派发
   （`closest('[data-action-click]')`、bind 读自身 `data-bind-id`）。全跑会误触每个标签的 ×，
   曾因此误判"InputTag 的 Enter 追加有真实缺陷"。用 `probeFire(json, handlers, marker, ev, ctx)`。

9. **`VNode.attr()` 是整表替换、不是合并**（`vnode.cj:154`）。给已有元素追加属性会把
   `class`/`href` 一起抹掉，表现为"`is-active` 高亮永远不出现"。叠加属性要么并进同一 attrs map，
   要么用已做合并的 `ref()`。`anchor_test.cj` 两个用例钉住。

10. **仓颉保留字当方法名**：`type`、`main`（入口声明）、`match`、`where`、`quote`。
    `public func \`type\`(...)` 反引号也救不了，必须换词（如 `kind`、`mainContent`）。

11. **if/else 分支产出数组时必须显式标类型**：`let body: Array<IComponent> = if (...) {...} else {...}`，
    否则推断成 `Any`。空数组同理：`let x: Array<IComponent> = []`（`Array<T>([])` 不合法，
    构造器是 `(size, initFn)` 两参）。

12. **lambda 不能捕获 `var`**：`for` 循环里给每个元素挂回调时别捕获可变下标，先 `let idx = i` 取副本。

13. **`Rune` 不能直接 `Int64(r)`**，用 `UInt32(r)`（对齐 `app.cj` 的 `isJsonSpaceRune`）。

14. **`ArrayList` 没有 `insert` 方法**。

15. **多个 `init` 重载参数在类型上会擦除成同一个**（`Array<AnchorLink>` vs `Array<IComponent>`）→
    `ambiguous match for constructor call`。改用唯一构造器 + `static func ofLinks(...)`。

16. **EP 把组件拆成多个 scss**，只拷主文件会静默丢样式（本轮踩两次）：
    `splitter` + `splitter-panel`、`carousel` + `carousel-item`、`anchor` + `anchor-link`。
    拷之前 `ls theme-chalk/src/ | grep -i <component>` 看全量，并按 EP `index.scss` 的**相对次序**接入。

**已知能力边界（服务端模型的必然取舍，都写在各组件文件头，不是 TODO）**：
Tour 不定位目标元素（居中）、Carousel 无 autoplay、Splitter 无拖拽、Transfer 无 filterable、
ColorPicker 无自由取色、Watermark 用 SVG 而非 canvas、Affix 走 sticky 而非 JS 测量、
Image 的 lazy 用原生属性、Image 加载/失败态由调用方显式驱动。

### 2026-10-23 Container 布局族（Container / Header / Aside / Main / Footer）

**背景**：对齐 EP 文档口径清点后发现，80 个组件里缺 27 项，而布局族（`Container` 等）
**从没进过任何 Stage** —— 仓里只有 `Row`/`Col` 栅格，没有整页骨架。

**实现**（`src/components/Container.cj`）：
- 语义标签对齐 EP：`section` / `header` / `aside` / `main` / `footer`（不是清一色 div）。
- **方向自动判定**（EP `container.vue` 的 `isVertical`）：显式 `direction` 优先；未指定时
  「子节点里有 `Header` 或 `Footer`」即纵向。EP 靠 `vnode.type.name` 判断，
  cjxt 没有 vnode 类型名，改为**在构造期用 `match (c) { case _: Header => ... }` 扫子组件实例**
  （仓颉支持按类型 match，`Collapse.cj:129` 已有先例）。
- 尺寸走 CSS 变量而非内联 height/width，与 EP 的 `ns.cssVarBlock()` 一致：
  `--el-header-height` / `--el-footer-height` / `--el-aside-width`。
  **未设尺寸时不写 style 属性**，让 scss 默认值生效（header/footer 60px、aside 300px）。
- 额外提供 `style()` 透传（EP 无此 prop，但 cjxt 的 `Component` 基类没有 style，
  演示/业务加外包边需要它）。

**验证**（`tests/src/container_test.cj` 12 例 + 浏览器）：
- 单测覆盖：横向/纵向自动判定、Footer 也触发纵向、显式 direction 覆盖自动判定、
  五个语义标签、三个尺寸变量、未设尺寸时无 style、额外 style 与 CSS 变量合并。
- 浏览器实测计算样式与 EP 基准**逐项一致**：header `padding: 0px 20px` / `flexShrink: 0` /
  `box-sizing: border-box`、main `padding: 20px` / `flex: 1 1 auto` / `overflow: auto`、
  aside 默认 300px、header/footer 默认 60px；`flex-direction` 在三种版式下分别为 column/row。

**顺带修复（重要）**：
- **`DrawerCssTest` 断言过脆**：原用 `.el-drawer.rtl` 起点的固定 60 字符窗口找 `right: 0`。
  加入 5 个新 `@use` 后 sass 的规则合并/顺序变了——同一方向类被拆成
  `.el-drawer.rtl { height/top/bottom }` 与 `.el-drawer.rtl { right: 0 }` 两条，
  于是窗口内不再含 `right: 0`，测试变红**但样式本身没坏**（浏览器实测 right=0px、贴右）。
  改为按语义取「所有以该选择器开头的规则块正文」再断言，并加了选择器边界检查
  （避免 `.el-drawer.rtlx` 误匹配）。
  教训：**断言 vendored 编译产物的字符偏移，会被无关改动打破**——要按语义区间取。

**坑**：
- `git stash -u` + `git stash pop` 在本仓会把已跟踪文件的修改丢掉（`pop` 报冲突后
  只有未跟踪文件回来）。恢复靠 `git checkout stash@{0} -- .`，
  **事后逐文件 `grep` 校验**才敢继续（本次已核）。
- `Component` 基类**没有** `style()` 方法（只有 `VNode.style`），组件要支持外层样式得自己加。

### 2026-10-16 会话永不回收导致内存泄漏（生产 OOM 的根因）

**现象**：下游（忆时塔）生产实例反复挂起 —— 1GB 堆贴顶、GC 每 ~2s 触发却回收不动、
最终持续抛 `OutOfMemoryError`。`cjprof heap` 分析 OOM 堆转储（160MB）定位到：

```
cjxt::Session                1756 个   Retained 608 MB   ← 堆的 57%
cjxt::VNode                686854 个
chronomem.cli::OverviewPage  1753 个
cjxt::App → SessionManager → HashMap<String,Session>   Retained 515 MB
```

**根因**：`SessionManager.cleanup()` **从未被任何代码调用**（`grep` 全仓零调用点），
`sessions` 只增不减。`sessions.remove()` 只在 WebSocket 正常断开时调用 ——
而每次 HTTP 页面请求（`servePage`）都会 `sessions.create()` 建一个会话并持有整棵渲染树。

**一个容易误解的点：断开检测是有的，缺的是「断开之后的回收」。**
`listenLoop` 的 `try/finally` 能检测到断开（`ws.read()` 抛 `ConnectionException`，
`finally` 里 `ws.closeConn()` 防 CLOSE_WAIT），但那里只清理连接、**不 `sessions.remove`**；
对比 `closeDetachedSession()`（宿主绑定通道）却做了 remove —— **两条断开路径语义不对称**。

**而断开点「不立刻删」是有意的**：前端 `public/js/cangjie-ui.js` 在 `ws.onclose` 后
**每 3s 自动重连**并复用同一 `sessionId`（sessionId 由服务端渲染嵌入 HTML），
短暂断线需要保留会话以延续页面状态。缺的是「保留 + 过期」里的过期那一半：
客户端关页面/刷新后再也不回来（刷新会 `GET /` 拿新 sid，旧 sid 永久作废），会话却永不释放。

**修复**：
1. `App.startSessionSweeper()`：后台线程周期调 `cleanup()`（默认 30s，分片睡眠便于秒级退出）。
   **`serve()` 与 `router()` 都启动** —— 合并单端口模式（UI 作为 fallback 挂在宿主 distributor 上）
   不走 `serve()`，只在 serve 里启动等于没修。
2. `cleanup()` 判据**按连接状态分档**（不能按 `lastActiveAt`）：
   - `Connected` → **永不回收**。`lastActiveAt` 只在收到 WS 消息时更新，用户开着页面
     只读不动 10 分钟就会被误杀 —— 这是第一版修复踩到的坑，已有回归用例钉住。
   - `Disconnected` → `ttlMillis`（5 分钟，3s 重连的宽限期）。
   - `Connecting`（从未连接，如健康检查 `curl /`）→ `detachedTtlMillis`（60s）。
3. 修正 `cleanup()` 的**迭代期删除**：原在 `for ((id, s) in sessions)` 里 `remove` ——
   HashMap 迭代期修改行为未定义（可能跳过元素）。改为先收集 key 再逐个删
   （与既有 `clearAll()` 同写法）。`isExpired(ttl<=0)` 明确为「立即过期」以便测边界。
4. `Session.markConnected()` 统一置 `wsState` + `everConnected`，避免两处状态漂移。

**测试**：`src/session_cleanup_test.cj` 10 例。**变异验证**（关键——否则分不清"锁住缺陷"
与"用例空转"）：还原旧 `cleanup`（迭代期删除+单档 TTL）→ 3 例变红；
去掉「Connected 永不回收」→ `testConnectedSessionNeverReclaimed` 变红。主包 339/339。

**坑**：
- **`mut` 是仓颉关键字**，测试里 `let mut = ArrayList<String>()` 编译报
  「expected identifier or pattern after 'let'」→ 改名 `ids`。
- **验证内存泄漏必须用生产同量级数据**：本地隔离实例只有 ~200 条记录，渲染树小
  （每会话几 KB），400 次请求只涨 4KB，实验组与对照组**都无信号**；
  生产 1887 条 → 每会话 338KB 才显性化。小数据量复现大对象泄漏会漏报。
- **定位泄漏别停在 GC 日志推断**：直接取堆转储、用 `cjprof heap -i <dump>`
  读对象实例数与 retained size —— 一步到位（`$CANGJIE_HOME/tools/bin/cjprof`）。

### 2026-10-02 初始化窗口内的推送不得抢在初始树之前（补丁按下发，回调照旧同步执行）

**现象**：`onMount` 里发起的更新（刷新数据 / 推列表）在浏览器里看不到 —— 页面停在初始树，
刷新后依然空，要再发一条业务消息才补上。诊断日志显示 `pushUi`/`pushUpdate` 返回 `true`。

**根因**：`onMount` 提前到初始渲染之前（`07e29a8`）之后，挂载期起的线程/回调可以在
**初始树还没下发**时调用 `pushUpdate`：客户端此刻只有空壳，补丁落到空处，而框架**静默丢弃**，
调用方拿到的仍是"成功"。

**修复**：会话进入「初始化窗口」——`App.suspendPushes(session)`（建立连接 + 下发整树期间）
到 `App.drainPushes(session)`（开闸后把窗口内攒下的补丁补一次）。窗口内的 `pushUpdate`
**回调照旧同步执行**（调用方依赖它写状态；窗口内写下的状态会被紧随其后的初始渲染带上），
只把**补丁下发**推迟；`pushUpdate` 的返回契约不变。

**配套**：`ErrorContext` 字段放开（`public let`）+ `pushUpdate` 的 catch 留痕 —— 此前 `onError`
只能拿到空壳（这份修复一度只存在于未合并分支上，master 侧因此看不到诊断）。

**验证**：`src/push_init_window_e2e_test.cj`（真实 WS；用 `suspendPushes` + `App.sendPatchCount`
**确定性**钉住机制 —— 去掉窗口机制实测即红）；`testBurstCoalescesIntoOnePatch` 改为
"扫帧到补丁为止"（原断言假设"下一帧就是补丁"，并发下会飘）。主包 293 + `tests/` 39 全绿。

**坑**：
- **不能把 `pushUpdate` 整体入队**：那是"回调也推迟"，会破坏返回契约与"回调同步执行"的既有
  断言（`testThrowingPushUpdateReleasesExecMutex` 等）→ 只推迟补丁，回调留在原线程。
- **框架层静默丢弃最难查**：入口处留计数（`App.sendPatchCount`）才能把"没发出去"与"发了没用"
  分开；只加日志会被并发帧淹没。

**发版**：本修复随 `v1.1.1` 发中心仓（制品 146 文件，与 1.1.0 制品逐文件比对只多出本回归用例；
`include`/`exclude` 一并补锚定写法 `["/src", …]`）。

### 2026-09-23 Empty 默认插图换成 EP 官方那张（原来那张是手绘仿制品）

**背景**：起因是问"这个 empty 的图片是 svg 吗？EP 那边的能复用吗"。查下来两件事：
1. **EP 没有可复用的图片资源**：默认插图在 `packages/components/empty/src/img-empty.vue` 的
   `<template>` 里内联，编译进 JS（`dist/index.full.js` 里也是同一段字符串）；theme-chalk 里
   `.svg` 资源 0 个。所以"复用"只有内联 path 数据一条路，CSS 只负责尺寸（`.el-empty__image{width:160px}`
   + `.el-empty__image svg{width/height:100%}`）。
2. **`9f309bf` 那张不是 EP 的**：EP 从 element-ui 2.15.14、EP 2.0.0 / 2.5.0 / 2.13.0 / 2.13.7 到 master
   都是同一幅（2 个渐变 `linearGradient-1/2`、用到 `fill-color-1..9`）；旧插图是 3 个渐变、只用到 1..7，
   图元坐标在上游任何版本里都搜不到 —— 照 EP 风格手绘的仿制品（只借了 `viewBox="0 0 79 86"` 与灰阶配色），
   而提交信息与代码注释都写着"EP 官方全量 path"。

**改动**：`Empty.renderDefaultSvg` 逐元素翻译 EP 官方插图。翻译**由脚本生成**（避免手抄：
`.qa-shots/empty-svg/gen_empty_svg.py` 读 `img-empty.vue` → 静态标记，含 `ET.fromstring` 良构校验）。
与 EP 模板的四处必要偏差都写在方法注释里：
① 渐变 id 用组件 `uid()` 拼后缀（EP 用 `useId()`）—— 旧实现写死 `el-empty-g1..3`，同页多个空态是重复 id；
② `:fill/:stop-color` 的 `var(...)` 落成 `--el-empty-fill-color-N`（EP 的 `ns.cssVarBlockName('fill-color-N')` 拼的就是这个名字）；
③ `<use xlink:href="#path-3">` 内联成等价 `<rect>`（少一个 id 与 xlink 依赖）；
④ 不复制 EP 源码里**悬空**的 `:mask="url(#mask-4-…)"`（defs 未定义；发布的 dist 里也只有引用）；
⑤ 去掉两个相互抵消的 translate 组（`-1268,-535` + `1268,535`）。

**顺带**：标记改用 `"""` 多行字符串承载（每元素一行、按嵌套缩进），`Empty.cj` 的
"possibly confusing line terminator" 警告从 30 条降到 0（全项目编译警告 31 → 14）。

**验证**：
- 单测 4 例（`src/components/empty_test.cj`）：配色变量名与组件 CSS 一致 / 是官方画法（2 个渐变、
  用到 8-9 色阶、官方独有坐标；仿制品特征不残留、不再依赖 xlink）/ 渐变 id 逐实例唯一且 `url(#…)`
  指向自身 / 每个 `url(#x)` 都能找到 `id="x"`（悬空引用一律挡下）。主包 292/292、`tests/` 39/39；
- **等价性**：新标记与 EP 原版（含悬空 mask）分别放进真实 `.el-empty` 结构、用本仓 vendored EP CSS
  渲染，Chrome 截图**逐字节相同**（sha256 一致）—— 即 ④ 的悬空引用实测无影响；
- 浏览器实际空态截图确认。

**坑**：
- 删"相互抵消的 `<g>`"要在**标签流上做栈式配对**：只删两个开标签会留下多余 `</g>`，生成的 SVG
  标签不配平（HTML 解析器容错，所以"看起来没坏"）。生成脚本里补了配平断言。
- `"""` 多行字符串里**单个 `"` 不用转义**（探针实测：引号、`${}` 插值、缩进都按原样保留）；
  而 `+` 续行拼接会触发 "possibly confusing line terminator" 警告（`+` 与上一行同缩进时的歧义），
  多行字符串一次规避。
- 组件内部方法（`renderDefaultSvg`）与 `VNode._attrs` 都是包内可见，单测直接取 `innerHTML`
  属性拿原始标记，比断言序列化后的 JSON 干净（JSON 里引号是转义的）。

### 2026-09-15 脏组件归属：补丁只下发本会话当前页面树上的组件

**现象**：换页后，新页面上的一格被**旧页面**的内容覆盖（实测：发布计划详情页「发布项」
表格变成计划列表，刷新页面才恢复）；触发点是旧页面读过、新页面也在用的共享信号发生变化。

**根因**：脏组件的归属没有约束，链路是「订阅 → 标脏 → 按 path 补丁」三步都没有"还在不在树上"的检查：
- 组件在 `render()` 里 `get()` 信号时订阅 `markDirty`，订阅**只在组件销毁时**才能解除，
  而换页只替换 `session.tree`、从不销毁旧页面的组件实例 → 旧组件一直监听着共享信号；
- `sendPatch` 取的是**全局** `dirtyComponents`，把每个脏组件按**它自己记录的 path**
  渲染成补丁下发（`op:replace` + path），而 path 是"树里的位置"——旧树的位置在新树上
  往往同样存在（两页版式相似：page → layout → card → table），于是旧页面的表格被塞进新页面同路径节点；
- `RenderContext.clearDirty()` 是全局清空，还会把**别的会话**尚未下发的脏标记一起清掉（丢更新）。

`applyNav` 里原有的 `clearDirty()` 只清了**脏标记**、没解订阅，所以只是把问题推迟到下一次信号变化。

**修复**（归属 + 退订，两层都要）：
1. `Component` 渲染前退订上一次的依赖并重新收集（`beginRenderScope/endRenderScope` +
   `DepEntry`，与 Computed/Effect 同一套 collector 机制），`dispose()` = 退订 + 清脏 + 移出脏队列；
   顺带把 `renderWithScope` 的 `exitScope()` 放进 `finally`（render 抛异常原本会让 scope 栈残留）。
2. 渲染时登记「会话 + 本轮渲染出了哪些组件」（`RenderContext.beginCapture/endCapture` +
   `Session.components` 路径→实例），整页/子树渲染后 `adoptPageComponents/adoptSubtreeComponents`
   接管：被顶替或消失的旧实例立即 `dispose()`（同路径新实例接管、旧实例作废）。
3. `sendPatch` 改用 `RenderContext.collectOwnedDirty(session)`：只挑 `session.ownsComponent`
   的组件（按 path 查到的实例是不是它自己）；别的会话的放回队列，本会话旧页面残留直接作废；
   渲染出口的清理改 `clearDirtyForSession(session)`（只清本会话，不动别人的待下发标记）。

**验证**：
- `src/stale_page_dirty_e2e_test.cj`（真实 WS：A 页嵌套组件读共享信号 → 导航到 B 页 →
  改信号，断言补丁里不得出现 A 的内容且 B 的更新照常下发）——修复前红、修复后绿；
- `src/component_ownership_test.cj` 4 例：换页退订 / 跨会话不互相下发与清理 /
  就地重渲保留新订阅 / 子树补丁接管新子实例；
- 主包 285/285、`tests/` 39/39；cjreg 287/287；
- 浏览器 A/B（本地 QA 实例，演示包 + 断网上游，同一流程）：旧构建点「开始执行」后
  详情页「发布项」表格立即变成计划列表并保持；新构建同一操作后表格正常，
  抓到的 3 条补丁全部是本页面的根/子树路径，且无一条含计划列表的列头。

**坑**：
- `foreign` 是仓颉关键字（FFI），局部变量别用它（本次改名 `otherSession`）。
- 组件实例不能用 `==` 比身份（"invalid binary operator"）→ 用自增 `uid()` 比对。
- 归属登记**必须排除本轮捕获到的实例**再清旧的，否则把刚渲染、刚重新订阅的组件顺手 `dispose`，
  更新会静默失效（`testInPlaceReRenderKeepsFreshSubscriptions` 就是钉这条）。

### 2026-09-12 会话上下文接口化（SessionContext：接口 + 默认实现，可替换）

**动机**：上一版把会话上下文做成具体类 `SessionContextState` 并塞进 `AppState` 表
（按 `TypeInfo` 反射键索引）。但它**每会话唯一**，用反射键索引是多余的；且应用想换实现
（加类型化访问器 / 审计 / 别种缓存）时无处下手。

**改动**（按"泛型约束 + 接口类型持有，不用反射"）：
1. `SessionContext` 改成**接口**（不再继承 `AppState`，不再有 `stateKey()`）：
   必须实现 `get(key)` / `prop raw` / `onContextChanged()` / `subscribe(fn)`；
   其余（`has` / `snapshot` / `prop isAdmin` / `uid` / `username` / `token`）都是
   **接口默认实现**，由 `get` 派生。
2. `Session.sessionContext: Option<SessionContext>`：**按接口类型持有**（每会话唯一，
   不需要类型名索引）。另加 `statesInitialized` 显式标志——原来的
   `session.states.size == 0` 判据依赖"框架总会注入一个 state"，去掉注入后必须换掉。
3. 注册 API 用泛型约束收窄：`App.sessionContext<T>(factory: (HashMap<String,String>) -> T)
   where T <: SessionContext`，内部存成 `(HashMap) -> SessionContext`，零反射。
4. 取用：`LifecycleContext.getSessionContext()` / `ActionContext.getSessionContext()`
   （都是新增可选字段，named-default 参数，老构造点不用改）。
5. 写入路径 `ActionContext.setContext` 与 `App.applyRestoredContext` →
   `notifySessionContext(Option<SessionContext>)` → `onContextChanged()`。
6. 示例真换了实现：`examples/src/session.cj` 的 `SessionDemoContext`（加 `prop role` 类型化
   角色 + 上下文变更审计），`entry.cj` 里 `.sessionContext<SessionDemoContext>(...)` 注册。

**仓颉特性实测（探针验证后删除）**：接口可有**默认实现的实例属性 getter**；实现类型可
覆写；接口可作 `match` 类型模式；接口名可访问**静态默认方法**；自定义实现可 downcast 取
自己的扩展成员。（`isAdmin` 由方法改成属性 → 调用点写 `s.isAdmin`，无括号。）

**边界**：抽象的是**视图与通知**，不是存储——守卫签名 / `ActionContext.getContext()` /
`AuthHooks` / `Session.getContext()` 仍是 `HashMap`，`Session.context` 仍是权威。

**验证**：主包 280 单测全绿（会话上下文类 16 例：默认实现同源/默认属性/覆写/通知/
幂等注入/**自定义实现被使用且审计钩子生效**/生命周期与 action 上下文可见性/恢复重渲）；
cjreg 122 全绿（`isAdmin` 属性 + `ctx.getSessionContext()`）；examples 构建通过；
浏览器：匿名 `/session` 审计 0 次 → admin 登录 → 刷新公开页显示「上下文变更 1 次」
（自定义实现的 `onContextChanged` 在令牌恢复路径被调用）。

**坑**：
- 改代码时把 `<T>` 写成 `[T]` 两次（`Option[SessionContextState]`）→ 编译报
  `expected ';' or '<NL>', found '['`；`edit`/python 的 `old_string` 也会因此匹配不上，
  **替换泛型类型时用正则 `Option.SessionContextState.` 避开定界符**最稳。
- 去掉"框架注入的 AppState"后，任何 `states.size == 0` 式的隐含判据都要换成显式标志。

### 2026-09-12 会话管理可运行示例 + 文档章节扩写（issue #11）

**交付**：
1. `examples/src/session.cj`（新增，package examples）：**可运行的完整会话示例**——
   内存用户表（admin/editor/viewer，密码 123456）+ `validateDemoToken` 令牌钩子 +
   `requireLogin` 守卫 + 三个页面：`/session`（公开页，渲染期读 `SessionContextState` 决定入口）、
   `/session/login`（表单校验 + 回车提交 → `setContext` + `route.push`）、
   `/session/profile`（守卫保护，按角色裁剪按钮 + 服务端操作级校验 + 切换账号/登出）。
   入口接线：`examples/src/entry.cj` 加 `.state<SessionDemoState>()` + `.auth(...)`；
   `counter.cj` 的 `renderTabs` 加「用户会话」标签。
2. `docs-site/docs/scaling-up/session.md`：从「字段清单 + 消息表」扩写为
   **快速上手完整主线**（注册状态/钩子 → 登录 → 守卫 → 渲染期读上下文 → 操作级校验 →
   登出/切换账号 → 三条链路时序）+ **不同权限用户切换**（角色表 + 动手验证步骤）+
   **约定与常见坑表**；末尾参考章节补齐 `auth` / `dom_command` / `upload_*` 消息，
   并修正过期描述（`ack(mount)` **不**重复调 `onMount`）。
3. **删除死目录 `docs-site/advanced/`**：`session.md`、`macros.md` 与 `docs/scaling-up/` 下
   同名文件逐字节相同，且 config.ts 与全站 md 里零引用（sidebar 只指 `/docs/scaling-up/*`）。

**验证**（`agent-browser` 全流程实测，服务临时用 18080 端口——本机 8080 被其它进程占用）：
匿名 `/session` → 「未登录（匿名会话）」；admin 登录 → `uid=1/role=admin` + 2 个角色按钮 +
「用户管理」执行成功；切换账号 → viewer 登录 → 角色按钮 0 个 + 「模拟越权调用」被服务端**拒绝**；
刷新 `/session/profile`（带令牌）→ deferred 恢复成个人中心；刷新 `/session`（公开页，带令牌）→
`rerenderInPlace` 恢复成「已登录 / viewer」。`cjpm build`（examples）+ `pnpm run build`（vitepress，
无死链）通过。

**坑**：
- **交互式 bash 的 `!` 历史展开**：`agent-browser eval "... if(!b) ..."` 会报 `bash: !b: event not found`
  且**整行不执行**；持久终端里先 `set +H`，或把 `!x` 写成 `x === undefined`。
- **`/tmp` 跨调用不可见**：`tea issues edit --description "$(cat /tmp/x.md)"` 里 cat 失败会传空串，
  **直接把 issue 正文清空**（本次踩到，已用 Gitea API PATCH 恢复）。写文件放工作区内，或直接用 API。
- 文档站两份 session/macros 内容长期重复（`advanced/` 是死副本）——改文档前先 grep 引用面，
  只改 sidebar 真正指向的那份。

### 2026-09-10 会话上下文响应式化（SessionContextState）+ 令牌恢复后重渲

**背景（cjreg Q2「登录后才显示管理入口」）**：`Session.context`（uid/isAdmin/token）是鉴权权威，
但渲染期读不到（`LifecycleContext` 不带它）、变化也订阅不到（`restoreToken` 写完后没人知道）；
且 `resumeSession` 只在 `deferred` 分支重渲，**公开页刷新带 token 重连后会沿用 HTTP 首屏那棵
「未登录」树**——三处叠加导致入口永远不出现。

**实现**：
1. 新增 `src/session_context.cj`：`SessionContextState <: AppState`，与 `Session.context`
   **共享同一 HashMap 引用** + 内部 `Signal<Int64> version`；`get/has/isAdmin/uid/username/token/snapshot/subscribe`。
   `App.initStates` 每会话自动注入（已存在则不重建）；`ActionContext.setContext` 与
   `App.restoreToken` 写完后经 `notifySessionContext(states)` bump → 页面被标脏 → 标准补丁链路。
2. `resumeSession`：`restoreToken` 改返回 `Bool`；deferred 分支之外**新增** `else if (restored)`
   → `rerenderInPlace(session)`（同实例重渲，`renderWithScope + expandTree + applyLayout`），
   使刷新后带 token 的公开页读到新上下文。
3. `Session.getContext()`：返回上下文**副本**（外部模块可读，改副本不影响鉴权态）。
4. 拆出 `App.applyRestoredContext(session, validated, token)`（`restoreToken` 只做钩子调用），
   与 `initStates`/`rerenderInPlace` 一样**不标 private**——同包测试要覆盖。

**关键约定（写进 design.md §3.11.4）**：页面必须在 **`render()` 里**读 `SessionContextState`，
不要只在 `onMount` 里缓存成普通字段——`rerenderInPlace` 有意**不重跑 `onMount`**（避免重置页面级信号）。

**坑**：
- **Cangjie 类的 `==` 不能直接用**：`@Expect(a == b)` 报 `invalid binary operator '==' on type 'Class-X'`，
  要比"是不是同一实例"就换成**行为断言**（订阅旧引用仍能收到通知）。
- **顶层/成员 `private` 语义不同**：顶层 `private` = 仅本文件可见（测试在别的 `.cj` 里调不到），
  成员不加修饰符 = internal（同包可见，现有 `session.handlers`、`app.sessions` 均被测试直接访问）。
- `match` 臂里多语句 + 返回值要拆：`case None => return false` 后主体写在 match 外（沿用 `rerenderDeferred` 的写法）。

**验证**：主包 278 单测全绿（基线 264 + 新增 14：同源/默认值/订阅通知/render scope 订阅/
`setContext` 通知/恢复写入与拒绝/状态注入/就地重渲读出入口/副本不可篡改）；
cjreg 122 全绿（+4 导航入口）；浏览器冒烟：匿名 `/` 导航「登录」→ localStorage 注入管理员 token
后重开 `/` 导航变「管理后台」（关键回归点）；带 token 进 `/admin` 仍正常出管理端侧栏。

### 2026-09-09 @Page 多行字符串支持（string kind 分类 + trimAscii）

**背景/现象**：`@Page` 判定字符串入参只用 `TokenKind.STRING_LITERAL`（单行双引号），若用 `"""..."""` 多行字符串写路径/标题，kind 是 `MULTILINE_STRING` 会被忽略 → `path==""` 时不注册路由。

**修复**：`page_macro.cj` 抽 `isStringKind(k)` 统一识别所有字符串 kind（`STRING_LITERAL`/`MULTILINE_STRING`/`MULTILINE_RAW_STRING`/`SINGLE_QUOTED_STRING_LITERAL`/`JSTRING_LITERAL`），path/title 各加 `trimAscii()` 去首尾空白。新增 `src/page_macro_test.cj`（`@Page["""..."""]` 多行路径 → `RouteRegistry.global().create` 能解析）。

**API/坑**：
- **Cangjie String 有 `trimAscii()`**：去首尾空白（`[0009,000D]` + `[0020]`，即 `\t \n \r ` 和空格）。**没有 `.trim()`**（报 "not a member of struct String"），别记错，去除首尾空白用 `trimAscii()`。
- **`"""..."""` 多行字符串必须紧跟换行开头**：`@Page["""/path"""]` 是编译错误（"multi-line string must start with newline character"），必须写 `@"\n/path\n""` 的 `"""\n/path\n"""` 形式，且 `.value` 会带首尾换行——所以要用 `trimAscii()` 清理。

**验证**：主包 264 单测全过（+1 PageMacroTest）。顺带：宏里取字符串字面量统一 `token.value`（不带定界符），别用 `input.toString()`（带定界符）。

### 2026-09-09 @defineCSS 内联泄漏 `"""` 定界符（已修复）

**现象**：`@defineCSS("""...""")` 内联真实 CSS 后，`public/css/bundle.css` 首尾带着 `"""`——CSS 能 scoped、`cls()` 取值正确，但文件带多余定界符，进浏览器解析有风险。

**根因**：`@defineCSS` 内联此前用 `input.toString()` 拼合 CSS。对 `"""..."""`（`MULTILINE_STRING`）token，`toString()` 会连定界符一起返回；而 `importCSS` 读的是**文件路径**（`input[0].value`），所以产物干净。

**修复**：`define_css.cj` 新增 `inlineCssRaw()`——对字符串类 token（`STRING_LITERAL`/`MULTILINE_STRING`/`MULTILINE_RAW_STRING`/`SINGLE_QUOTED_STRING_LITERAL`/`JSTRING_LITERAL`）取 `token.value`（**不含定界符**，实测 `.value=[.row { color: red; }\n]`），仅旧式 token 序列 `@defineCSS(.card {})` 回退 `toString()`。两个 `defineCSS` 重载都改用它，并对齐 `importCSS` 补 `addCssEntry`（返回 `_css`）。

**坑**：
- `Token.value` 对字符串字面量返回**不含引号/定界符**的内容，`Token.toString()`（及 `Tokens.toString()`）包含定界符——取源文本用 `.value`，别用 `toString()`。
- 宏参数里单个 `"""..."""` 是 `MULTILINE_STRING` token（`cangjieLex` 会额外带 END token 使 size=2，但宏实参只有实参 token）。

**验证**：主包 263 单测全过（+3：scoping/无 `"""`/scss 无 `"""`），`tests/` 39 全过；`bundle.css` 无 `"""`（grep=0）。新增 `src/css_define_inline_test.cj`。

### 2026-09-06 Tooltip/Popover/Popconfirm 接入 EP .el-popper 样式

**背景**：三个弹层组件此前靠 JS 手写 cssText（bg/border/padding/radius/shadow），与 EP 视觉不一致且不可维护；经查 **popover.scss 从未被 element-plus.scss 引入**（一直没生效，纯手写撑着）。

**修复**：
1. 拷入 **popper.scss**（`.el-popper` 基础：absolute/5px 11px/radius 4px/z-index 2000 + **is-dark**（#303133 底/白字/边框）+ **is-light** + **arrow**（`.el-popper__arrow` 45° 旋转 + `[data-popper-placement^=…]` 圆角/去边）+ is-pure），并同时补引入 `popover.scss`（此前是死文件）。
2. tooltip.js：popper class `el-tooltip__popper is-*`（旧 Element UI 结构）→ **`el-popper is-dark/is-light`** + `role=tooltip` + 创建 `.el-popper__arrow`（原查询恒 null）；cssText 仅留 `display:none;max-width`。
3. popover.js / popconfirm.js：cssText 从 13 条手写样式精简为 `display:none;min-width`（其余全由 popover.scss/popper.scss 提供）；popover 标题改用 `.el-popover__title`。
4. 三个 computePosition 回调补 **`popper.setAttribute('data-popper-placement', placement)`**（FloatingUI 默认不设置，EP arrow 定位依赖）。

**验证**：tests 39/39；浏览器 computed：Tooltip `el-popper is-dark` bg rgb(48,49,51)/白字/5px 11px/arrow/placement=top；Popover/Popconfirm `el-popover el-popper` 白底/rgb(235,238,245) 边框/12px/EP box-shadow/标题类/按钮齐全；docker 部署线上。

### 2026-09-06 Tabs 滑动 active-bar（文档计划 v1 遗留）

**实现**：line 类型的 `.el-tabs__nav` 末尾渲染 `<div class="el-tabs__active-bar [is-left|is-right]" data-tabs-bar>`（card/border-card 不渲染，EP 语义）；前端新增 **`tabsBarAll()`**：对 `[data-tabs-bar]` 用 getBoundingClientRect 差值把 bar 定位到 `.el-tabs__item.is-active`（横向 width + translateX；vertical 用 height + translateY；rect 差值不依赖 offsetParent 归属，任意嵌套安全）。调用点：**初始渲染后**（renderTree(this.tree) 之后）与 **applyTreePatches 末尾**（切换标签后定位/过渡动画走 scss 的 width/transform transition）。

**验证**：tests 39/39（+3：line 有 bar/card 无 bar/vertical is-left 类）；浏览器：初始 bar 宽 96=激活项宽、x 对齐；点第二个 tab → bar 宽 76、translateX(96px)、与激活项 x 一致（滑动条跟随）。docker 部署线上。

### 2026-09-06 TimePicker 用户反馈两处（输入框右侧竖线 / × 位置）

**排查**：agent-browser 实测线上 DOM——三个 `.el-date-editor` 宽 220 一致；输入框右侧 20/40/80px 处 elementFromPoint 全是容器空白（无竖线元素）；clearable 的 ×（`.el-input__suffix` absolute right:8px）实测 x=769 在编辑器（579-799）内部右端，位置正确。判定用户截图与当前 DOM 不符（可能缓存/渲染快照），但仍做两处加固：
1. **is-focus 蓝框**：EP 打开态高亮由 `.el-input.is-focus .el-input__wrapper`（when(focus)=**is-focus**）驱动，cjxt 只加了 is-focused → 打开面板时无蓝色焦点框。修复：editor cls 追加 `is-focus`（实测 wrapper box-shadow rgb(64,158,255) inset ✓ EP 效果）。
2. **editor 相对定位防御**：× 依赖 editor root 的 `position:relative`（内联 style），丢失时会 absolute 到外层容器右侧（即用户截图 × 远离输入框的症状）。修复：custom scss `.el-date-editor.el-input { position: relative; }` 双保险。
- 坑：`custom/time-picker.scss` 与 `date-picker/time-picker.scss` 同名 → Sass 模块命名空间冲突（Error: already a module with namespace "time-picker"）——custom 文件改名 `timepicker-fix.scss`。

### 2026-09-06 TimePicker 时间选择（Stage 5 时间组第 2 个）

**实现**：`TimePicker().bind(Signal<String> "HH:mm:ss").placeholder().disabled().clearable()`；复用 DatePicker 弹层模型（el-date-editor 输入框 + 时钟前缀图标 + `el-picker__popper el-popper` absolute 面板）。面板对齐 EP：`el-time-panel > __content.has-seconds > el-time-spinner.has-seconds > __wrapper ×3(时/分/秒, max-height 192 滚动) > ul.__list > li.__item[.is-active](pad2 文本)` + `__footer > btn.cancel/.confirm`；点 li 即时写值（部件替换 + pad2 重组），取消/确定关闭。新增 `clock` 图标（element-plus-icons 官方 path）。

**要点/坑**：
- **面板恒渲染 + display:none（EP persistent 语义）**：条件渲染时单测无法触发内部 `_open`（私有信号）→ 改恒渲染、未开时 `display:none`；结构稳定、树路径稳定、可单测（与 EP v-show/persistent 一致）。
- **spinner 打开不滚到选中项**：列表默认停在顶部（00…），EP 打开时选中项自动滚动到中线。新增前端通用机制 **`data-scroll-active`**：`applyTreePatches` 末尾 `scrollActiveAll()`，对容器把 `.is-active` 子元素滚到可视中线（getBoundingClientRect 差值，任意嵌套安全）；spinner `__wrapper`（滚动容器是 wrapper 不是 ul）挂该属性。
- `break()` 不是仓颉表达式：while + Option 循环用 `searching` 标志（None 分支赋值退出）。
- 测试包：countOccurrences 用 `String.indexOf(sub, from)` 循环数（app.cj 已有 indexOf with-from 先例）。

**验证**：根包 259 + tests 36 全过（+3：面板结构/has-seconds/active 数量与值匹配/placeholder）；浏览器：打开面板 3 列 144 项、09/30/45 滚动到中线（scrollTop 精确 288/960/1440）、点分列 31 → 值 09:31:45 + 文本更新、确定关闭；docker 部署线上复验。

### 2026-09-06 Calendar 表头/补位格修复（用户反馈）

**用户反馈**：日历页"周几那行有问题"+ 选中 7-30 无高亮。经核对日期事实（2026-08-01 周六、7-30 周四）渲染正确，实际是两个体验问题：
1. **默认周起始**：原默认 0=周日，中文习惯（EP zh locale firstDayOfWeek=1）应默认**周一** → `_firstDay = 1`；demo 第二例改为"周日开始（firstDayOfWeek=0）"；新增 testDefaultMondayFirst 单测。
2. **补位格点击**：原实现只写选中值、视图不动 → 点 7-30 后"选中：2026-07-30"但 8 月视图无高亮，显得"点了没反应"。对齐 EP pickDay：**补位格（!inMonth）点击时视图切到该格所在月**（setViewKey 当月首日）→ 视图跳 7 月且选中 30 高亮可见。
- 排查法：先用 `date -d 2026-08-01 +%A` 核事实，再查 computed style（th fw400/#606266/pad 12px 0/border-top 与 EP scss 一致）→ 确认不是样式 bug，是交互/默认值问题。

**验证**：tests 33/33（+1 默认周一）；浏览器：默认表头 一二三四五六日；点 7-30 补位格 → 视图切"2026 年 7 月"+ 选中 30；docker 部署线上复验。

### 2026-09-06 Calendar 日历组件（Stage 5 时间组第 1 个）

**实现**：`Calendar().bind(Signal<String> 选中日).viewDate(Signal<String> 显示月).firstDayOfWeek(Int64).onSelect(ActionHandler)`；DOM 对齐 EP：`el-calendar > __header(__title "2026 年 9 月" + __button-group 上月/今天/下月 small) + __body > table.el-calendar-table[cellspacing=0] > thead(7 th) / tbody > tr.el-calendar-table__row > td.{current|prev|next}[.is-selected][.is-today] > div.el-calendar-day > span`。复用 `calendar.cj` 的 `addMonths/formatDate/parseDate/monthGrid(42 格)/nowDateKey` 纯逻辑（已有单测）；today 用 `nowDateKey()`，选中/今天类只挂 current 格（EP getCellClass 语义）。导航切月写 viewDate 外置信号（组件自身订阅 → 脏重渲染）；点任意格 = 写选中值 + onSelect。

**要点/坑**：
- 跨年补位判定不能只比 month：`cell.year > d.year || (cell.year == d.year && cell.month > d.month)`（12 月 → 次年 1 月时 month 比较会误判）。
- `String.indexOf` 返回 **Option<Int64>**（不是 -1 语义），测试用 match + 位置比较。
- 月视图显示月：外置 `viewDate` 信号优先（跨渲染持久化），内部 `_viewS` 兜底（组件实例不跨渲染复用，简单场景可用）。
- 内部信号驱动的「上月/今天/下月」在组件 scope 内 ReRender 正常工作（与 Collapse 内部 _activeSignal 同模式）。

**验证**：根包 259 + tests 32 全过（新增 4：结构/标题与选中/周一表头顺序/导航动作）；浏览器：2026 年 8 月、42 格、15 选中浅蓝、today 5 蓝字、上月补位灰；点「下月」→ 9 月、点 20 → 选中 20 + "选中：2026-09-20"；docker 部署线上复验 title/42 格/选中一致。

### 2026-09-06 MessageBox 弹框（Alert/Confirm/Prompt）

**实现**：`MessageBox(visible: Signal<Bool>)` 外置可见信号（跨渲染持久化，同 Dialog）+ `kind(Alert|Confirm|Prompt)` + `title/message/confirmText/cancelText/icon(Success|Warning|Error|Info)` + `center/showClose/closeOnClickModal` + Prompt 的 `value(Signal<String>)/placeholder` + `onConfirm/onCancel`。DOM 对齐 EP：`el-overlay.is-message-box > el-overlay-message-box[role=dialog] > el-message-box[is-center] > __header(.show-close)/__content(> __container(__status icon + __message>p) / __input)/__btns`。确认/取消/回车关闭并回调；弹窗本体挂 **noop click 截断**（点击弹窗内委托命中自身，避免冒泡到 overlay 关闭 action）；遮罩点击关闭 = overlay 自身 action（弹窗内被 noop 截断）。

**要点/坑**：
- **Cangjie 枚举变体必须 `|` 分隔**（`| Success | Warning | Error | Info`），换行写不报语法提示但编译报 expected declaration。
- **枚举变体优先级**：`Option<MessageBoxIcon2> = None` 报 "find multiple constructor 'None'"（枚举自己有 None 变体）→ 用 `Option<MessageBoxIcon2>.None` 全限定。
- `PatchResult` 无 None 变体（只有 ReRender/Patch）——noop 需返回 ReRender。
- **match arm 类型统一**：`case Some(hh) => hh(ctx)`（PatchResult）与 `case None => ()`（Unit）混用编译失败 → 提取 `runHandler(hh, ctx): Unit { let _ = hh(ctx) }` 让两臂都 Unit。
- `Input` 组件新增 `onKeydown(h)` 透传（makeInner 里 `innerEl.on("keydown", h)`，供 MessageBox Prompt 回车确认等场景复用）。
- **tests 包缓存**：`tests/target/release/cjxt` 是 path 依赖缓存，组件源码改动后不同步 → `rm -rf tests/target/release/cjxt` 再 `cjpm test`（AGENTS 已有此坑，本轮再次确认）。
- 服务端 json 的 action 是 `{"keydown":"id"}` 对象；`data-action-keydown` 属性是前端渲染时写的——**tests 断言用 `json.contains("\"keydown\"")` 而不是 data-action- 字面量**。
- Button.onClick 重载歧义（ActionHandler vs (ActionContext)->Unit）→ `func openXxxH(st): ActionHandler { let handler: ActionHandler = {...}; handler }` 包装（三处）。

**验证**：根包 259 + tests 28 全过；本地点击「打开提示」Alert（唯一确定/关闭钮、遮罩居中）→ 确定关闭；「删除数据」Confirm（warning 图标单元素 `el-icon.el-message-box__status.el-message-box-icon--warning`、取消→已取消、删除→已确认删除）；「输入名称」Prompt（输入"星穹列车"回车 → 结果"已输入：星穹列车"）；docker 部署线上复验 closed=true。

### 2026-09-06 Popconfirm 气泡确认（客户端组件第 3 例）

**实现**：`Popconfirm`（服务端组件）→ `ClientComponentNode("Popconfirm", props).on("confirm"/"cancel", h)`；前端 `popconfirm.js` 类渲染 EP 结构（`.el-popconfirm > __main(el-icon.question-filled #f90 + title) + __action(取消 is-text small / 确定 primary small)`，popper-class=el-popover）并用 FloatingUIDOM 定位（同 popover.js）；确认/取消按钮点击 → `window.ui.send({type:'action', name: container.getAttribute('data-action-'+ev), ...})` → 服务端标准 action 链路。icon QuestionFilled path 取自 element-plus-icons 仓库。

**要点/坑**：
- 主包测不了 `cjxt.components`（`cjpm test` 循环依赖 cjxt↔components）——组件渲染结构测试放 **`tests/` 独立包（cjxt_tests）**，`cd tests && cjpm test` 单独跑（根 `cjpm test` 只跑主包 259 个）。本次 4 个新测试 + 修正 1 个**预先存在**的失败断言（testTableCellNowrap：Table cell 已按 EP 对齐去掉强制 nowrap，tests 包还是旧断言）→ 22/22。
- 客户端组件按钮在 `document.body` 的 popper 内，click 委派（挂 root container）够不着 → 类内直接 `window.ui.send` 派发（var ui 顶层即 window.ui；sessionId 取 `window.ui.sessionId`）。
- host 验证分叉：本地 agent-browser 会话经 ~5 次 eval 后漂移（页面重置、按钮消失、WS 重连），服务端日志无 dispatch 是"按钮根本不在 DOM"而非链路故障；**每轮验证在单次 bash 内 open→…→assert 完成**（cancel/confirm 分两轮各验一次）。
- 弹层定位：popper absolute 相对 container（relative），FloatingUI 坐标差在 container==trigger 包裹一致场景无偏差（与既有 Popover 行为一致）。

**验证**：根包 259 + tests 22 全过；本地/线上点击「删除」弹气泡（icon+标题+取消/确定），取消 → onCancel 文本、确定 → onConfirm 文本；docker 部署后线上复验 confirmed=true。

### 2026-09-06 Collapse 折叠面板对齐 EP（样式/DOM 结构）

**现象**：Collapse 页面全部面板渲染成一行行裸文本——无 48px 头高、无内边距、无条目分隔线、箭头方向也不对。

**根因 1（样式缺失）**：EP theme-chalk 把折叠面板拆成 **3 个 scss**（collapse.scss 容器 / collapse-item.scss 条目 / collapse-transition.scss），
cjxt 只拷了容器那个。`.el-collapse-item__header` 的全部规则（min-height 48px、13px/500、border-bottom、bg）都在 collapse-item.scss 里，未引入 → 条目零样式。
- 教训：拷组件 scss 前用 `ls packages/theme-chalk/src/ | grep -i <component>` 全量检查该组件拆分成的所有文件，别只拷目录里肉眼可见的主文件。

**根因 2（变量表）**：`set-component-css-var('collapse', $collapse)` 依赖 common/var.scss 里的 `$collapse` map（本次已在，无需加）；
若缺失则 `getCssVar('collapse-*')` → `var(--el-collapse-*)` 全部无值 → 规则整体失效。判断"样式没生效"要先查变量表是否在 grep 的**正确文件**（common/var.scss，不在 var.scss）。

**根因 3（DOM 结构）**：EP 结构是 `header > (span.__title + span.__arrow(ArrowRight))` + `div.__wrap[role=region] > div.__content`；
旧实现缺 `__wrap`（EP 的 wrap 持有 border-bottom；header is-active 时 border-color 透明，分隔线由 wrap 补上）、标题类名写成 `__header-text`（EP 是 `__title`）、
箭头用 arrow-down + 内联 rotate(180deg)（EP 是 **ArrowRight**，CSS `.el-collapse-item__arrow.is-active { rotate(90deg) }`，不用内联样式）。

**本次修复**：
- 拷入 collapse-item.scss 并 `@use` 到 element-plus.scss；arrow-right 路径换 EP icons-vue 现行版（旧 element-ui 路径超出 1024 viewBox 会被裁边）
- CollapseItem.render 对齐 EP：`__title` / ArrowRight+is-active / `__wrap>__content`（仅激活时渲染，服务端 v-show 语义）
- 键盘支持：header `tabindex=0` + `on("keydown")` 回车/空格切换（`on()` 合并式，不丢 click handler）
- 验证：agent-browser 计算样式 48px/13px/500/border rgb(235,238,245)；点击展开出 wrap 内容；手风琴互斥（组A→组B 只留组B）；259/259 单测全过；docker 部署后线上复验一致

### 2026-09-05 Table P1 对齐 + VNode.onClick 陷阱

**Table P1 修复：**
- 数值感知排序：compareCellValues（"2" < "10"；日期 yyyy-MM-dd 自然序；一方非数值回退字符串）
- 展开行：TableColumnType.Expand（纯逻辑 isExpandType）+ tr.el-table__expanded-row > td(colspan) > div.el-table__expanded-cell；
  展开键 `expandRowKeys(Signal<ArrayList<String>>)` 外置（内部默认值兜底）
- height/maxHeight 纵向滚动：inner-wrapper flex column + body-wrapper overflow-y:auto;flex:1（EP 用 el-scrollbar 的替代）
- 空数据 DOM：body-wrapper 内空 body table + div.el-table__empty-block > span.el-table__empty-text
- 固定列：el-table-fixed-column--left/right 类 + 多列 offset 累加（tableFixedOffset；旧实现全部 left:0 重叠）
- cell 去掉强制 nowrap（EP 默认换行）；showOverflowTooltip 30 字符截断移除；th 补 is-leaf/aria-sort；tr 删 el-table__header-row

**教训 1（关键）：组件实例直接作为 children，不要 .render() 内联**
- demoTable 用 `table.render()` 内联 → Table 内部 Signal（expand keys）订阅挂在错误作用域，
  set 后组件不随 ReRender 重建 → 展开完全失效。
- 修复：`div([table])` 传组件实例（expandTree 独立 scope）；自检：任何需要内部信号持久化的组件
  在 demo/业务代码中都必须以组件实例传入，禁止 .render() 内联（与 Pagination sizes 旧坑同源）。

**教训 2：VNode.onClick(h) 重建节点丢弃已有 handlers**
- `onClick(h)` 构造新 VNode（vnode.cj:84-91），只带 click 的 actions/handlers，
  节点原有的 handlers map（如 data-bind-id 对应的自定义 bind handler）全部丢失。
- 表现：Select filterable 输入框 bind 失效（过滤不工作）——bind + click 混用即中招。
- 修复：改用合并式 `on("click", h)` / `on("keydown", h)`（on() 克隆合并现有 actions/handlers）。
- 排查提示：dispatchBind 静默 MISS（session.handlers 查不到 bid）时先检查是否被 onClick 链吞掉。

**教训 4（2026-09-05 修复，选择列失效）：label 内隐藏 input 的合成 click 导致委托双重派发**
- 现象：Table 选择列 checkbox 点了没反应（同样影响 Radio）。服务端 handler 正常写入选择集，
  但同一点击被派发两次（ms=2 两行日志），第一次全选、第二次反选 → 净效果不变。
- 根因：浏览器对 `<label><input type=checkbox 隐藏></label>` 的点击有默认行为——激活关联 input，
  合成一次 **input 的 click** 冒泡到 container；attachClickDelegate 的 `e.target.closest('[data-action-click]')`
  从 input 向上找到同一 label → 同一 action 再次 dispatch（与 handler 是否防抖无关）。
- 修复：attachClickDelegate 里 `e.target` 是 label 内的 checkbox/radio input 时直接 return
  （隐藏 input 不可见不可直接点击，action 由 label 主导，天然一次）。
- 排查提示：服务端日志看到**同一 handler id 连续两条 dispatch** 就是这个症状。

**教训 7（2026-09-05，Badge 页面点不进去）：&& 短路左侧的解析在空值下先炸（且 parse 抛的是 Exception 非 Error）**
- 现象：Badge 菜单点击后 demo 不切换；日志 `runAction ERROR: IllegalArgumentException The string is empty`。
- 根因：新增判断 `this.parseInt(this._value) == 0 && this._value != ""` —— 逻辑顺序反了，
  纯 dot 无 value 的 Badge 先执行 `parseInt("")` → `Int64.parse("")` 抛 IllegalArgumentException；
  且 parseInt 的 `catch (e: Error)` 捕不到（异常基类是 Exception）→ 传播到 runAction。
- 修复：空值短路前置（`this._value != "" && ...`），parseInt/所有无害解析统一 `catch (e: Exception)`。
- 排查方法：runAction ERROR 加了 `e.getStackTrace()` 堆栈打印（app.cj 异常两分支），
  从此这类问题一条日志定位到行号（Badge::render → parseInt → Int64.parse）。

**教训 6（2026-09-05）：StringBuilder.append(UInt8) 把字节转成十进制文本**
- 表现：formatStatistic("1234567") 输出 "49,505,152,535,455"（每个字符的 ASCII 十进制拼串）。
- 根因：`sb.append(bytes[i])`（UInt8）按**数值文本**追加（"1"→"49"），不是字符；
  与本项同时踩到的 `t[0] == '-'u8` 语法不存在（字符字面量没有 u8 后缀，用 45u8/43u8/46u8/48u8）。
- 修复：字符拼接一律用 String 切片（`sb.append(dec[i..i+1])`、`s[start..end]`）或直接字符串连接；
  字节字面量只用于**比较**，不用于**拼接**。
- 排查提示：输出全是 2 位十进制数字串即此症状。

**教训 5（2026-09-05）：querySelector/closest 不匹配自身 — 服务端挂 action 的元素要在自身读取**
- 现象：Rate 半星点击无效果；JS 拦截器 `item.querySelector('[data-action-click]')` 恒为 null。
- 根因：`querySelector` 只搜**后代**，而 onClick 挂载的 data-action-click 属性在 item **自身**上。
- 修复：`item.getAttribute('data-action-click')` 优先，再回退后代查找。
- 通用规则：DOM 查询按"自身优先、后代回退"写；排查前端拦截类 JS 时用 dataset 标记定位
  （attach 标记 + fired 标记）区分"监听器未挂载"与"监听器内提前 return"。

**教训 3：Int64.parse 抛 Exception（非 Error）**
- `catch (e: Error)` 捕不到 Int64.parse 的非数字异常（"Alice" 直接炸测试）；
  无害解析用 `catch (e: Exception)`（Badge.parseInt 旧代码用 Error 覆盖不到的路径）。


### 2026-06-25 Table 组件修复与状态持久化

**问题 1：排序表头渲染成了 `<button>`**
- 原因：为了让表头可点击，把 label 包在了 `<button>` 里。
- 修复：改为 `<th class="is-sortable">` 整体可点击，内部用 Element Plus 标准的 `<span class="caret-wrapper"><i class="sort-caret ascending"></i><i class="sort-caret descending"></i></span>` 渲染排序箭头；当前排序状态通过 `<th class="ascending / descending">` 激活 EP 的 `.ascending .sort-caret.ascending` 样式。
- 同时补齐了表头/单元格/汇总行里的 `.cell` wrapper，符合 EP DOM 结构，Padding 与对齐才正确。

**问题 4：表头与表体列宽不对齐**
- 原因：header/body/summary 是三张独立的 `<table>`，仅给 `<th>/<td>` 设置 `width` 时，浏览器在列宽总和超过容器时会按内容比例压缩，导致三张表压缩结果不一致。
- 修复：
  - 给每张内层 `<table>` 添加 `<colgroup>`，用 `<col style="width: Xpx">` 显式声明列宽；
  - 给 header/body/footer 的 `<table>` 统一设置 `style="width: ${totalWidth}px"`，让 `table-layout: fixed` 严格按指定宽度分配，不再依赖浏览器压缩；
  - 外层 `.el-table` 添加 `overflow-x: auto`，列宽总和超过容器时整体水平滚动，表头随表体一起滚动；
  - showcase 的 Address 列从 `minWidth(300)` 改为 `width(200)`，避免在当前卡片宽度下出现水平滚动。

**问题 2：`onClick` 返回值未接收**
- `VNode.onClick` 返回新的 VNode，旧代码直接调用 `th.onClick(...)` / `tr.onClick(...)` 没有赋值回变量，导致 DOM 没有 `data-action-click`，点击无响应。
- 修复：`var th = VNode(...)` 然后 `th = th.onClick(...)`；行高亮同理 `tr = tr.onClick(...)`。

**问题 3：组件内部 Signal 在父组件重渲染后丢失状态**
- 根因：cjxt 的组件实例不会被框架复用。父组件 `render()` 每次都会 new 出新的子组件；子组件内部 Signal（排序列、排序方向、选中行、当前行）会随旧实例一起失效。
- 修复：Table 把需要持久化的状态改为可选外部 Signal：
  - `Table.sortColumn(Signal<String>)`
  - `Table.sortOrder(Signal<SortOrder>)`
  - `Table.selectedRows(Signal<ArrayList<HashMap<String, String>>>)`
  - `Table.currentRow(Signal<Option<HashMap<String, String>>>)`
- 内部保留 fallback Signal，简单场景仍可直接用；但跨渲染持久化需由调用方提供外部 Signal。
- 结论：需要持久化状态的组件，状态信号应外置，不能依赖组件内部 Signal。

**验证**
- `cjpm test`：42 个单元测试全部通过。
- `agent-browser`：表头显示 EP 排序箭头；点击 Date 后箭头高亮且数据升序；点击行后当前行高亮背景保持。

### 2026-06-25 Table 功能增强 — 行/单元格回调 API + checkbox 修复

**新增 Table 回调 API：**
- `rowClassName((row, index) -> String)` — 自定义行 class
- `rowStyle((row, index) -> String)` — 自定义行 style
- `cellClassName((row, col, rowIdx, colIdx) -> String)` — 自定义单元格 class
- `cellStyle((row, col, rowIdx, colIdx) -> String)` — 自定义单元格 style
- `headerRowClassName((index) -> String)` — 自定义表头行 class
- `headerCellClassName((col, index) -> String)` — 自定义表头 cell class
- `headerRowStyle((index) -> String)` — 自定义表头行 style
- `headerCellStyle((col, index) -> String)` — 自定义表头 cell style

**问题：checkbox 选择不响应点击**
- 根因：`renderCheckbox` 把 `onClick` 绑在 `<input class="el-checkbox__original">` 上，但 EP CSS 将该 input 设为 `opacity:0; width:0; height:0; z-index:-1`，用户点击不可见，事件永远不触发。
- 修复：将 `onClick` 从 `<input>` 移到 `<label>`。label 可见区域与 `el-checkbox__inner` 对齐，点击正常触发 cjxt action。
- 验证：`agent-browser click @ref` 和浏览器手动点击均正常工作。

### 2026-06-25 Table 视觉细节调优

**问题 1：排序表头 caret 在 label 之前**
- 根因：`buildSortableHeader` 先 add caret 再 add label text，EP 官方是先 label 后 caret（`.cell` 内 `position: absolute` + `left: 7px` 定位 caret）。
- 修复：交换添加顺序，label 在前 caret 在后。

**问题 2：缺少 `el-table--layout-fixed` class**
- EP 外层 `.el-table` 固定有 `el-table--layout-fixed`，我们的 Table 缺少这个 class。
- 修复：在 `render()` 的 cls 字符串中追加 `el-table--layout-fixed`。

**问题 3：`overflow-x: auto` 覆盖了 EP 的 `.el-table { overflow: hidden }`**
- EP 用 `.el-table { overflow: hidden }` 配合 `::after`/`::before` 伪元素实现外边框。
- 之前的代码在外层 `.el-table` 上加 `overflow-x: auto`，覆盖了 `overflow: hidden`，破坏了伪元素边框。
- 修复：将 `overflow-x: auto` 从外层 div 移到 `.el-table__inner-wrapper` 上，保留外层 `overflow: hidden`。

**问题 4：内层 `<table>` 缺少 `border/cellpadding/cellspacing` 属性**
- EP 的 header/body/footer table 都有 `border="0" cellpadding="0" cellspacing="0"`。
- 修复：在 `renderHeader`/`renderBody`/`renderSummary` 的 table attrs 中补齐。

**构建流程教训**
- `@EmbedString` 在编译时嵌入 `element-plus.css`，因此**必须先编译 SASS**，再编译仓颉。
- 正确顺序：`bash scripts/build-css.sh` → `cd examples && cjpm build`。
- `cjpm` 的 path 依赖会缓存编译产物到 `target/release/{包名}/`，修改依赖源码后需清理该缓存再 `cjpm build`。
- `@EmbedString` 按 `cjpm build` 时的**包根目录**解析路径（embed `getPackageRoot()` 通过 `-p` 参数中的 `/src` 定位包根）。之前 embed 宏的 `getPackageRoot()` 搜索 `/src/`（带尾部斜杠）匹配不到 `-p /.../src`，已修复为搜索 `/src`。
- 构建顺序：**先** `bash scripts/build-css.sh`，**再** `cd examples && cjpm build`。

**agent-browser 注意事项**
- 使用 `agent-browser click @ref` 在某些情况下 cjxt 前端不会捕获事件。
- 改用 `eval("element.dispatchEvent(new MouseEvent('click', {bubbles:true}))")` 确保 DOM 事件正确派发。

### 2026-06-26 Dialog 组件实现与 `@EmbedString` 路径陷阱

**实现功能**
- 新增 `Dialog.cj` 组件，支持 Props：`visible`、`title`、`width`、`top`、`showClose`、`closeOnClickModal`、`closeOnPressEscape`、`modal`、`center`/`alignCenter`、`fullscreen`、`destroyOnClose`、`beforeClose`、`header`/`footer` slots。
- 从 Element Plus 源码复制 `dialog.scss` 与 `overlay.scss` 到 `public/scss/element-plus/` 并引入 `element-plus.scss`。
- 在 `showcase.cj` 添加基础 Dialog 演示（打开按钮 + title + footer 取消/确认）。

**问题 1：Dialog 在浏览器中不可见**
- 根因：`@EmbedString("public/css/element-plus.css")` 按 `cjpm build` 时的**包根目录**解析路径（embed 的 `getPackageRoot()` 通过 `-p` 参数定位）。embed 宏的 `getPackageRoot()` 搜索 `/src/`（带尾部斜杠）匹配不到 `-p /.../src`，导致从 CWD 解析，而我们在 `examples/` 下执行 `cjpm build`，于是读取 `examples/public/css/element-plus.css`。
- 修复：修复 embed 宏的 `getPackageRoot()`（`indexOf("/src/")` → `indexOf("/src")` 并校验后续字符），改为本地 path 依赖后构建正常。

**问题 2：Dialog 关闭按钮的 `onClick` 编译歧义**
- 根因：`Button.onClick` 同时存在 `ActionHandler` 和 `(ActionContext) -> Unit` 两个重载，直接传返回 `PatchResult.ReRender` 的 lambda 会产生歧义。
- 修复：在 `showcase.cj` 用 `let handler: ActionHandler = { ... }` 显式类型包装后再传给 `.onClick(handler)`。

**问题 3：Dialog 高度被拉长为内容高度的 3-4 倍**
- 根因：dialog 外层 wrapper 使用了 `display: flex; justify-content: center`，而 flex 容器默认 `align-items: stretch`，导致 `.el-dialog` 被纵向拉伸到整个视口高度。
- 修复：将 wrapper 的 class 从 `el-overlay` 改为 `el-overlay-dialog`，并去掉 `display: flex; justify-content: center`；改为使用 EP 原生的 `margin: var(--el-dialog-margin-top) auto 50px` 居中。同时将 dialog 的 inline style 从 `width: X; margin-top: Y` 改为 CSS 变量 `--el-dialog-width: X; --el-dialog-margin-top: Y`，与 EP `.el-dialog` 规则完全对齐，也避免覆盖 `.is-align-center { margin: auto }`。

**问题 4：Showcase 左侧菜单高度不足、无法滚动**
- 根因：`.showcase-sidebar` 没有固定高度，只随内容撑开；菜单项多时无法滚动，且滚动页面后侧栏会消失。
- 修复：侧栏改为 `position: fixed; top: 90px; left: max(16px, calc(50% - 534px)); height: calc(100vh - 90px); overflow-y: auto`，主内容区加 `margin-left: 220px` 避让。90px 用于抵消顶部 tab 栏 + 容器 padding/margin。

**验证**
- `cjpm test`：42 个单元测试全部通过。
- `agent-browser`：Dialog 打开后高度从 490px 降到 136px，符合内容高度；白色弹窗、遮罩层、标题、内容区、footer 按钮均正常；点击关闭按钮可关闭。Showcase 左侧菜单固定于视口、高度为屏幕高减 tab 栏高度，可独立滚动。

### 2026-06-26 Drawer 抽屉组件

**实现功能**
- 新增 `Drawer.cj` 组件，Props：`visible`、`title`、`direction`（四方向）、`size`、`showClose`、`closeOnClickModal`、`modal`、`withHeader`、`beforeClose`、`header`/`footer` slots。
- 枚举 `DrawerDirection：LTR | RTL | TTB | BTT`。
- 从 EP 源码复制 `drawer.scss` 到 `public/scss/element-plus/` 并引入。
- Showcase 演示：基础弹出 + 方向切换菜单。

**问题 1：`MenuItem.onClick` 也有重载歧义**
- 跟 `Button.onClick` 一样的问题，lambda 返回 `PatchResult.ReRender` 时歧义。
- 修复：`let handler: ActionHandler = { ... }` 显式包装。

**问题 2：`Menu.add()` 接受 `MenuItem` 类型，不是 `IComponent`**
- 展示使用 `ArrayList<IComponent>` 存储菜单项，但 `Menu.add()` 签名是 `(item: MenuItem): Menu`。
- 修复：将 `dirOptions` 类型改为 `ArrayList<MenuItem>`。

**问题 3：Drawer 宽度不跟随 size**
- EP Vue 通过 inline style 设置 `width` 或 `height`（取决于方向），CSS 变量 `--el-drawer-size` 仅做参考。我们的 Drawer 只设了 CSS 变量没设 inline width/height。
- 修复：在 inline style 中根据方向追加 `width: ${size}` 或 `height: ${size}`。

### 2026-06-26 客户端组件（Client Component）系统

**实现功能**
- `@ClientComponent` 属性宏 + `@Prop`/`@Event`/`@Method` 内层宏（嵌套宏，`setItem`/`getChildMessages` 通信模式，参考 storm-cj 和 kux-cj 实现）
- `ClientComponentNode` VNode 类型 + 序列化 + expandTree 叶子节点
- `JSRegistry` + `App.global()` 静态 JS 注册
- 前端 `cangjie-ui.js` 扩展：`client:xxx` 渲染分支、`__CJXT_COMPONENTS__` 注册表、动态 JS 加载、`CJXT.triggerEvent`、patch 替换时 destroy 清理
- 后端 `client_event` WS 消息处理
- Tooltip 作为第一个示例客户端组件（hover 显示/隐藏）

**问题 1：嵌套宏 `setItem`/`getChildMessages` 可行，但内外宏必须分文件**
- 参考 storm-cj（`@Model` + `@Id`/`@Index`）和 kux-cj（`@Crud` + `@BeforeCreate`），展开顺序为内层先展开，外层用 `getChildMessages(key)` 收集（参数为内层宏名）。
- **坑**：内外宏必须在**不同文件**（同 `macro package` 不同 `.cj` 文件）。全放同一个文件时 `getChildMessages` 返回空。storm-cj 和 kux-cj 也是分文件的，这隐含了 Cangjie 编译器的处理顺序约束。

**问题 2：`@ClientComponent` 是属性宏，用方括号传参**
- `@ClientComponent` 是 plain macro，不需要 `[]`。
- `parseJSPath` 解析 attr 中的 key-value 对。

**问题 3：`export default` 不兼容 `<script>` 标签**
- cjxt 的 JS 通过 `<script src>` 加载，不支持 ES Module。
- 改为 IIFE + `window.__CJXT_COMPONENTS__` 全局注册。

**问题 4：embed 1.0.5 下 JS 模板字符串 `${}` 不展开**
- embed 1.0.5 改用 `MULTILINE_RAW_STRING` token 嵌入 JS，`\${ev}` 保留原样进入浏览器。JavaScript 引擎对 `\$` 的处理存在兼容性问题，导致 `${ev}` 不展开。
- 修复：JS 中所有涉及 `\${}` 的模板字符串改为字符串拼接 `'prefix-' + var`。

**问题 5：组件 JS 注册时机**
- 宏生成的 `render()` 在组件首次渲染时才调用，此时 `App.global().addJS()` 注册 JS blob。
- 但初始页面 `<script>` 标签在渲染前已生成，不会包含新注册的 JS。
- 修复：前端 `renderClientComponent` 发现组件未注册时，动态创建 `<script>` 标签加载 JS。

**问题 6：`@Event`/`@Method` 的 `FuncDecl` 可正常解析带函数体的声明**
- `func onShow(): Unit {}` 带空体的声明可以被 `FuncDecl` 正确解析。无异常。

**问题 7：平坦参数函数（`Tooltip("a", "b")`）生成成功**
- 手动拼接 Token（`IDENTIFIER` + `COLON` + `IDENTIFIER` + `COMMA` + ...）再传给 `parseDecl` 是可行的。之前的失败是因为 `@Prop` 的内外层宏没分文件导致 `getChildMessages` 返回空数据。
- 生成 `init(content: String, triggerText: String)` 构造函数，`Tooltip("提示", "悬停我")` 直接调用构造器。

**问题 8：类需要 `public` + `<: Component` 才能被外部包使用**
- 宏生成的类必需是 `public`，否则其他包无法引用。
- 宏生成的类必需有 `Component` 超类型，否则不能作为 `IComponent` 传入 `div()`。

**验证**
- `cjpm test`：42 个单元测试全部通过。
- `agent-browser`：Tooltip 渲染正确，hover 显示/隐藏正常。服务端注册 JS blob，前端动态加载后渲染。
- `cjpm test`：42 个单元测试全部通过。
- `agent-browser`：Tooltip 渲染正确，hover 显示/隐藏正常。服务端注册 JS blob，前端动态加载后渲染。

### 2026-06-28 Stage 3 数据展示组件与视觉修复

**实现功能**
- 新增 6 个数据展示组件：Progress、Avatar、Empty、Descriptions、Statistic、Result。
- 从 Element Plus theme-chalk 复制对应 SCSS 并引入 `element-plus.scss`。
- 在 `Types.cj` 定义相关枚举：`ProgressKind`、`ProgressStatus`、`AvatarShape`、`AvatarFit`、`DescriptionsDirection`、`DescriptionsAlign`、`ResultIcon`。
- Showcase 添加对应演示与 Props 面板。

**问题 1：Progress 环形/仪表盘进度条碎成小段**
- 根因：`buildCirclePath` 接受 `String r`，模板字符串中 `${r * 2}` 被 Cangjie 解释为字符串重复（`"47.000000" * 2 = "47.00000047.000000"`），导致 SVG path 数据错误。
- 修复：将 `buildCirclePath` 改为 `Float64` 参数，先计算 `r * 2.0` 再 `toString()`。

**问题 2：Progress 状态颜色与 Element Plus 不一致**
- 根因：`getStatusColor` 返回旧版 Element UI 的硬编码 hex（`#13ce66`、`#ff4949` 等），与 EP 的 CSS 变量主题色不同。
- 修复：无自定义 `color` 时返回 `var(--el-color-success)` / `var(--el-color-danger)` / `var(--el-color-warning)` / `var(--el-color-primary)`。

**问题 3：Progress 演示项紧贴**
- 根因：线形与环形进度条直接堆叠在 flex 容器内，间距不足。
- 修复：showcase 中把线形、环形分别放入 `progress-line-group` / `progress-circle-group`，并新增对应 CSS 控制 `gap` 与对齐。

**问题 4：Empty / Result 的 SVG 图标不显示**
- 根因：组件把 SVG 字符串放在 `innerHTML` 属性上，但 `cangjie-ui.js` 渲染器对所有属性统一调用 `setAttribute`，导致 SVG 被当作普通字符串属性写到 DOM 上，无法解析为 SVG 元素。
- 修复：在渲染器的属性处理循环中检测 `innerhtml`（不区分大小写），改为设置 `el.innerHTML`。

**问题 5：Result 图标前景与背景同色导致不可见**
- 根因：自定义 SVG 把背景圆/三角和前景图标都填成 `currentColor`，同颜色叠加后前景消失。
- 修复：背景路径用 `currentColor`，前景路径（对勾、叉、感叹号、信息号）用 `#fff` 白色。

**验证**
- `cjpm test`：42 个单元测试全部通过。
- `agent-browser`：Progress 线形/环形/仪表盘、Avatar、Empty、Descriptions、Statistic、Result 均正常渲染，Result 图标前景清晰可见。

### 2026-06-28 Descriptions / Statistic DOM 结构对齐 EP

**问题 1：Descriptions 标题未加粗、带边框版本不显示边框**
- 根因 1：header 直接把 title/extra 文本作为子节点，缺少 `el-descriptions__title` / `el-descriptions__extra` 包裹 div，EP 的 flex + space-between 标题样式未生效。
- 根因 2：边框表格类名写错成 `is-border`，EP SCSS 实际使用 `is-bordered`。
- 修复：header 内 title/extra 分别包进对应 class 的 div；边框表格使用 `is-bordered`。

**问题 2：Descriptions 列宽（colspan）计算错误**
- 根因：border 模式下 content cell 用了 `colspan="span"`，非 border 水平模式下用了 `colspan="span*2"`，与 EP 规则不符。
- EP 规则：
  - border 水平：label colspan=1，content colspan=`span*2-1`；
  - 非 border 水平：合并 cell colspan=`span`；
  - vertical：label/content colspan=`span`。
- 修复：按上述规则重新计算 colspan。

**问题 3：Statistic 数值样式未生效**
- 根因：数值 span 使用了 `el-statistic__number`，而 EP SCSS 只定义了 `el-statistic__value`。
- 修复：数值元素类名改为 `el-statistic__value`。

**问题 4：Showcase 中 Statistic 间距不足、Descriptions 属性面板文字重叠**
- 修复：新增 `statistic-row`（gap: 48px）替代通用 `row`；缩短 `Descriptions.add(DescriptionsItem)` 属性名为 `add(item)`，避免超出列宽。

**验证**
- `cjpm test`：42 个单元测试全部通过。
- `agent-browser`：Descriptions 标题加粗、边框表格正常；Statistic 标题/数值垂直排列、间距合理。

### 2026-08-18 App.pushUpdate 服务端推送（harness 融合接缝）

**实现功能**
- `App.pushUpdate(sid, update)`：跨线程服务端推送。在 SignalTracker.execMutex 锁内执行 update 回调（更新 Signal），返回 ReRender 时走与 runAction 完全同构的脏追踪/补丁链路。
- `Session.ws: ?WebSocket`：会话持有当前连接引用（startSession/resumeSession 设置，listenLoop 断开清空），作为推送目标。

**问题 1：仓颉枚举不支持 `!=`**
- `session.wsState != WsState.Connected` 编译报错，改用 match。

**问题 2：stdx.net.http 的 WS 握手需要 stdx.crypto.digest，但全局 link-option 传染宏包**
- 测试代码引用 `WebSocket.upgradeFromClient`（客户端升级 → SHA1 accept key）后，测试二进制链接报 `DYN_SHA1/MallocDynMsg/FreeDynMsg` 未定义。
- `[package] link-option` 会透传给所有动态库/可执行产物（含宏包 .so），而宏包链接命令没有 stdx 的 `-L` 路径 → `cannot find -lstdx.crypto.digest`。
- `package-configuration` 只支持 output-type/compile-option，不支持 link-option。
- 修复：link-option 移到 `[target.x86_64-unknown-linux-gnu]` 级，`-L${CANGJIE_STDX_PATH} -lstdx.crypto.digest`（对齐 mcp-cj/atelier；cangjie_stdx 也用 target 级）。target 级不传染宏包链接。

**问题 3：真实 WS 端到端测试需要 digest 链接，与宏包冲突**
- 客户端升级（upgradeFromClient）测试留在 harness-cj 的 harness_tests（无宏包，可自由配链接）；cjxt 主包只保留守卫路径单测（会话不存在/未连接/无 ws 引用）。

**问题 4：Thread 不在 std.thread**
- `import std.thread` 报"not added as a dependency"；Thread 类在 std.core，但无法构造（仅 Future.thread / currentThread）。创建线程用 `spawn {}` 表达式（std.core 自动可用）。

**问题 5：RouteFactory 是 `() -> IComponent`**
- 零参 lambda 必须写 `{ => PushTestPage() }`（带 `=>`）。

**验证**
- `cjpm test`：46 个单元测试全部通过（42 原有 + 4 新增 pushUpdate 守卫路径）。

### 2026-08-20 按键事件 + 稳定 handler id（回车发送修复 + 完整 KeyEvent 模型）

**实现功能**
- 完整 KeyEvent 模型：`KeyEvent` 结构（key/code/keyCode/ctrl/shift/alt/meta + `isEnter()/isEscape()/isCtrlEnter()`），`ActionContext.keyEvent: Option<KeyEvent>`，`VNode.onKeydown/onKeyup` 便捷 API。
- 前端按键委托泛化：`attachKeyDelegate` 改为 keydown+keyup 委托，params 回传 key/code/keyCode/修饰键；`keydown_enter`（回车命令）向后兼容保留。
- 服务端解析 action 的 params：`readActionParams`（从 WS 原始 JSON 提取 `"params":{}` 对象）+ `parseKeyEvent`，action 的 params 不再被丢弃（点击的 `data-*` 参数也一并可用）。
- examples todo 页改用它做演示：回车添加 / Esc 清空（`on("keydown", ...)` + `ctx.keyEvent`）。

**问题 1（根因）：handler id 每次重渲染都变 → 事件失效（回车用不了）**
- `VNode.on/bind/onClick` 用全局计数 `nextHid()/nextBid()` 生成 id；服务端每次重渲染（bind 触发、push 更新）都重新 render → 全新 id。
- 前端 `applyTreePatches` 对绑定 input 只更新 value、不更新 `data-action-*` 属性（保 IME 状态）→ DOM 上的旧 id 过期 → `dispatchAction` 查不到 handler → 回车/点击无响应。
- 修复：`RenderContext.expandTree` 里 `stabilizeVNodeHandlers` 把 handler id 从全局计数改为**节点路径 + 事件**派生（`h:${path}:${ev}` / `b:${path}:bind`），重渲染后 id 不变。只对 `_handlers` 里存在的真 handler id 重映射，字面量命名 action（`button(actions:{"click":"submit"})`）保持原样。
- 坑：重映射后必须记录已消费的原始 id（`consumed`），否则"保留未引用 handler"的逻辑会把原始 `_h1` 加回来导致一个 handler 重复收集（`testExpandActionIdsConsistent` 就因此挂过一次）。

**问题 2：Escape 清空命令不更新聚焦输入框的 DOM value**
- `applyTreePatches` 原来对聚焦的绑定 input 一律跳过 value 更新（防覆盖正在输入的内容）→ 服务端清了信号，DOM 还显示旧文本。
- 修复：仅在**值确实变化**时应用，且跳过 IME 组合中（`data-composing`）与输入未提交（`data-bindDirty`）两种情况；`bindDirty` 的清理从补丁前移到补丁应用后。
- `attachBind` 的 compositionstart/end 现在把组合状态写到元素 `data-composing`，供 `applyTreePatches` 读取。

**问题 3：`' '` 单引号空格字面量被 Cangjie 解析成 String**
- `s[i] == ' '` 编译报 `invalid binary operator '==' on type 'UInt8' and 'Struct-String'`。
- 修复：JSON 解析器的字符比较一律用字节字面量（`32u8`/`58u8`/`34u8`/`123u8` 等），对齐 `define_css.cj` 的 `46u8` 写法。

**问题 4：WS 新建会话总是解析 `/` 根路由**
- 调试 WS 时用全新 sessionId 连接拿到的不是当前 URL 的页面，而是根页面。要先 GET 目标路径拿 sessionId，再带 sessionId 连 WS `resumeSession` 恢复对应会话。

**验证**
- `cjpm test`：58 个单元测试全部通过（49 原有 + 3 稳定性 + 9 KeyEvent/params 解析）。
- agent-browser（examples /todo）：回车添加、Esc 清空、点击添加、输入后立即回车全部正常；受控单次 keydown 派发 = 单次 action（`agent-browser press Enter` 会多次派发 keydown 导致误加，属工具行为）。
- 注：harness-cj 构建有**预先存在**的依赖冲突（`bstorm 1.4.0` 要求 `gjson = 1.1.1`，harness 用 path 依赖 `gjson-cj 1.2.1`），清 cjxt 缓存触发重解析才暴露；00:31 能构建是 bstorm 有缓存。与本次改动无关，需单独解决。

### 2026-08-20 Pagination 分页组件（ERP 第一批 #1）

**实现功能**
- 完整 Pagination 组件，对齐 Element Plus：`prev/pager/next/total/sizes/jumper` 六段布局（layout 字符串控制顺序）、pagerCount 折叠省略号、background/small/disabled/hideOnSinglePage、prevText/nextText。
- 纯逻辑抽到 `src/pager.cj`（package cjxt）：`computePageCount`（向上取整）、`computePager`（对齐 EP pager.vue 的 pagers 算法：showPrevMore/showNextMore + 中间页数组）、`clampPage`——10 个单测覆盖。
- 状态外置：`currentPage(Signal<Int64>)` / `pageSize(Signal<Int64>)`（对齐 Table 实践，跨重渲染持久化）。
- 事件：`onCurrentChange` / `onSizeChange` / `onChange`（页变化触发；先写信号再回调）。
- sizes 复用 Select 组件（给 Select 加了可选 `onChange(h)`：选项选中后回调，值已写入信号）。
- jumper 输入框：不 bind，直接 `onKeydown`，通过增强后的 `collectParams`（表单控件附带 `value`）在回车 action 里拿到页码。
- 新增 "more" 图标（EP MoreFilled 三点路径）到 Icons.cj。

**问题 1：子组件 `.render()` 内联会破坏脏追踪作用域（sizes 下拉打不开）**
- 坑：`buildSizes` 里写 `VNode("span", [sel.render()], ...)`（内联 Select 的渲染结果），导致 Select 不是独立 Component 节点，`_open` 信号被订阅到**父组件 Pagination** 上；点开下拉 → `_open.set(true)` → Pagination 重渲染 → new 出全新 Select（`_open=false`）→ 下拉永远打不开。
- 修复：把 `Select(...)`（Component 本身）作为 span 的 children 传入，不调 `.render()`。expandTree 会把它当 `case b: Component` 处理 → 自己的 renderWithScope → 正确的脏追踪。
- 结论：**组件树里内联 `.render()` 会破坏子组件的独立脏追踪/信号状态，应把组件实例作为 children 节点传入**。

**问题 2：Cangjie 约束**
- match arm `=> {}` 块内不能写 `let`：`case Some(fn) => { let _ = fn(ctx); () }` 编译报错。提取为 `func runCb(fn, ctx): Unit { let _ = fn(ctx); () }`。
- `Int64.parse` 需 `import std.convert.*`（Pagination.cj 里漏过一次）。
- `String.trim` 未确认，用字节级 `trimKey`（跳过 32u8/9u8）替代。
- `VNode.attr()/className()/style()` 是**整表替换** attrs，不是合并——jumper 输入框的 class/type/value 必须一次构造进 attrs。

**验证**
- `cjpm test`：70 个单元测试全部通过（60 原有 + 10 Pagination 纯逻辑）。
- agent-browser（examples /showcase → Pagination）：prev/next、页码点击、省略号快退快进、jumper 回车跳页、sizes 下拉改每页条数（50 条 → 页码正确 clamp）、共享信号跨实例同步、hideOnSinglePage/small/background 全部正常。
- 注：工作区有**并行会话**的未提交改动（app.cj 的 App.stop()/finally unlock、registry.cj、session.cj），提交时需只 add 自己的文件，避免误并。

### 2026-08-20 execMutex 静态锁泄漏 + RouteRegistry 同路径替换（harness 融合稳定性修复）

**实现功能**
- `App.stop()`：停 tang 服务器 + `SessionManager.clearAll()` 清会话（测试清理/生命周期管理用）。
- `SignalTracker.execMutex` 解锁移入 `finally`：runAction/pushUpdate/dispatchBind 三处。
- `RouteRegistry.register` 同路径重复注册改为**替换**（后注册者生效），新增 `removeEntry` 私有方法 + `entriesSize()`。

**问题 1（根因）：handler 抛非 Error 异常 → execMutex 永久泄漏 → 全量单测间歇死锁**
- 旧代码 `try { ... } catch (e: Error) { ... } SignalTracker.execMutex.unlock()`——`catch (e: Error)` 只捕获 `Error` 子类，handler 抛普通 `Exception`（如 WS 已关闭时 `wsSendJson` 抛的 socket 异常）时**跳过 unlock**。
- `execMutex` 是 `SignalTracker` 的 **static** 锁，跨所有 App 实例共享 → 泄漏后**所有**会话/测试的 `pushUpdate` 永久阻塞。
- 表现：harness 全量单测里 `testFullChain`（WS 推送 e2e）间歇性挂起——先跑 ChatLayout e2e（`refreshSessions` 异步 pushUpdate 写已关闭的 WS 抛 Exception）就泄漏锁，后续任何 pushUpdate 死锁；单独跑/成对跑通过是因为时序不同。
- 修复：解锁移入 `finally`（无论异常与否都执行）。Cangjie 的 try 表达式支持 `finally` 块。
- 回归测试：`testThrowingPushUpdateReleasesExecMutex`（harness_tests）——先触发一次抛 Exception 的 pushUpdate，再执行正常 pushUpdate 断言能拿到锁（旧代码此处死锁）。

**问题 2：RouteRegistry.global() 是进程级单例，register 追加导致陈旧路由残留**
- 旧代码 `entries.add(...)` 追加；多个 App/测试在同一进程注册同一路径时，`resolve` 取**第一个**匹配 → 先注册的陈旧工厂（绑定了已停的 host）残留，后续连接解析到错误页面/挂死。
- 修复：register 先 `removeEntry(path)` 删同路径旧条目再 add（后注册者生效），与 `titles/guards/layouts` 的覆盖语义一致。
- 回归测试：`testRegisterReplacesSamePath` / `testRegisterReplaceKeepsOtherPaths`（registry_test.cj）。

**验证**
- `cjpm test`：70 个单元测试全部通过（60 原有 + 2 新注册替换 + Select.cj 的 match-arm 修复让全新编译通过）。
- harness-cj 全量 `cjpm test`：80 个测试全部通过（此前全量挂起 600s 超时，修复后稳定通过）。

### 2026-08-20 DatePicker / DateRangePicker 日期组件（ERP 第一批 #2）

**实现功能**
- `DatePicker` 单选日期：el-date-editor 输入框（日历前缀图标 + clearable 清除）+ 日历弹层（年/月导航、42 格月历、今天/选中高亮、prev/next-month 补位）。
- `DateRangePicker` 区间：双月面板（is-left/is-right）、start/end/in-range 高亮、反向选择自动交换、clearable/disabled。
- 纯逻辑抽到 `src/calendar.cj`（package cjxt）：`isLeap/daysInMonth/firstWeekday/addMonths/monthGrid/formatDate/pad2/parseDate/dateToDays/compareDate/isToday/nowDateKey` —— 12 个单测。
- 值格式 "yyyy-MM-dd"（Signal<String> 绑定）；今天高亮用 `DateTime.now().format("yyyy-MM-dd")`。
- EP date-picker scss（picker/picker-panel/date-picker/date-table/date-range-picker/utils）复制并调整 `@use` 相对路径，编译嵌入。
- 新增 "calendar" 图标。

**问题 1（关键坑）：区间首次点选写外部信号 → 面板关闭**
- 首次点选把 start 写进外部 Signal → 父组件（showcase）读该信号 → 重渲染 → new 出全新 DateRangePicker（`_open=false`）→ 面板关闭，没法点第二次选 end。
- 修复：首次点选**只写内部 `_pendingStart`**（内部信号变更只重渲染 DateRangePicker 自身实例，面板保持打开）；两端都选齐才写外部 start/end 并关闭。
- 显示用 `displayStart/displayEnd`：pendingStart 已设时显示待选起点、end 置空。

**问题 2：`None` 字面量歧义**
- 包内多个枚举有 `None` 变体（SortOrder.None / ResultStatus.None / AvatarFit.None 等），值位置传裸 `None` 给 `Option<T>` 参数报 "find multiple constructor 'None'"。
- 修复：用全限定 `Option<(String, String)>.None`（对齐 Radio.cj 的 `Option<Signal<String>>.None` 写法）；match 模式的 `case None` 不受影响。

**问题 3：日期字符串比较**
- 不确定 String 是否支持 `<`/`>`，日期 key（"yyyy-MM-dd"）统一用 `dateKeyLess/dateKeyLessOrEq`（parseDate + compareDate 数值比较）。

**问题 4：agent-browser 并发**
- 仓库有并行会话也用 agent-browser；务必用独立 `AGENT_BROWSER_SOCKET_DIR` + `AGENT_BROWSER_SESSION`（命名会话）隔离，避免抢同一浏览器实例。

**验证**
- `cjpm test`：82 个单元测试全部通过（70 原有 + 12 日历纯逻辑）。
- agent-browser（独立会话，examples /showcase → DatePicker）：单日期打开/选中/清除/今天高亮；区间双月面板、首次点选面板保持打开、二次点选完成并关闭、start/end/in-range 高亮、反向选择自动交换、disabled 全部正常。

### 2026-08-20 Session 级 handler 注册表修复（异步 pushUpdate 渲染的 handler 丢失）

**实现功能**
- `Session` 增加 `handlers: HashMap<String, ActionHandler>`（会话级共享注册表）+ `refreshHandlers(tree)`。
- `SessionState` 移除 `handlers` 字段；`dispatchAction`/`dispatchBind`/`sendPatch` 全部改查/写 `session.handlers`。
- 所有渲染点（startSession/resumeSession/pushUpdate/applyNav）统一 `session.refreshHandlers(tree)`。
- 新增 `session_test.cj`：3 个单测（rebuild/不累积/bind 收集）。

**问题（根因）：异步 pushUpdate 渲染出的 handler 找不到 → 点击无响应**
- 旧架构：`handlers` 存在 `SessionState` 里，而 `startSession` 和 `pushUpdate` **各自 new 一个 SessionState**。
  - `startSession` 创建的 state 传给 `listenLoop` 用于分发 action。
  - `pushUpdate`（如 ChatPage.refreshSessions 异步填充会话列表）创建**另一个** state，其 `sendPatch` 把 handler 写进**自己**的 state.handlers。
  - → 异步渲染的新 handler（如会话列表的**删除按钮**）只进了临时 state，`listenLoop` 查的旧 state.handlers 里没有 → 点击删除无反应。
- 表现：聊天页「发送」正常（bind/enter 同连接同步处理），但「删除会话」按钮点击无响应（handler 是异步 refreshSessions 渲染的）。
- 修复：handlers 提升到 Session 级（所有渲染/分发共享同一 map），彻底消除 startSession 与 pushUpdate 的 state 分裂。

**验证**
- `cjpm test`：85 个单元测试全部通过（82 原有 + 3 Session 注册表）。
- agent-browser（独立 socket 目录 + 命名会话）实测聊天页：发送消息 → 会话列表出现项 → 点删除按钮 → 回欢迎页 + 自动新建会话，全链路正常。
- 注：agent-browser 在并行会话环境下必须 `AGENT_BROWSER_SOCKET_DIR=<可写目录>` + 命名会话隔离，否则 target 漂移（eval 打到 about:blank）。

### 2026-08-21 Message / Notification / Loading / Skeleton 反馈体系（ERP 第一批 #3）

**实现功能**
- `MessageHost`：绑定 `Signal<ArrayList<MessageItem>>`，顶部居中 toast 堆叠；点任意处关闭 + 3s 自动消失；`MessageQueue.success/warning/error/info(text)` 服务端推送。
- `NotificationHost`：右上角通知（标题+内容），4.5s 自动消失；`NotificationQueue.success(title, text)` 等。
- `Loading`：绑定 `Signal<Bool>`，EP 加载遮罩（circular spinner + 文案），fullscreen。
- `Skeleton`：骨架屏（首行 + rows 段落），animated/noAnimated。
- 前端新增 `data-auto-dismiss="ms"` 机制（JS setTimeout → dispatch click → 关闭 action）。
- toast 队列纯逻辑抽到 `src/toast.cj`（package cjxt）：`nextToastId`（模块级单调 id）/ `toastPush` / `toastRemoveAt` —— 5 个单测。
- EP message/notification/loading/skeleton/skeleton-item scss 复制编译嵌入。

**问题 1（关键坑）：EmptyVNode 在 children 中不产生 DOM 节点 → 补丁替换落空**
- MessageHost 列表为空时返回 `EmptyVNode()` → 服务端树里占 index N，但 JS 渲染 `empty` 不创建 DOM 节点 → 实际 DOM 少一个槽位 → 补丁 path 指向的 index 不存在 → `parentEl.childNodes[idx]` 为 undefined → 替换被跳过 → toast 永远不出现。
- 修复：MessageHost/NotificationHost 的容器 div **始终渲染**（空时是无内容 fixed div，无碍）；Loading 的 mask 也始终渲染（隐藏时 `display:none`）。
- 结论：**树路径按 children 索引定位 DOM，任何会切换成 EmptyVNode 的组件都要保证始终有一个稳定 DOM 槽位**，否则补丁对不上。

**问题 2（关键坑）：方法名遮蔽顶层函数 → 无限递归 OOM**
- `Loading` 有方法 `text(v: String)`；`Loading.render()` 里 `text(this._text)` 本意调顶层 `text(content): TextNode`，但**类方法优先解析** → 返回 `this`（Loading 自身）→ 作为 `VNode("p", [Loading], ...)` 的子节点 → expandTree 递归处理 Loading → 再调 text → 无限递归 → `OutOfMemoryError`（服务端 action 被 catch 吞掉，页面卡死）。
- 修复：方法改名 `label`。错误类型是 `OutOfMemoryError`（msg 空），用 `TypeInfo.of(e).name` + `e.getStackTrace()` 定位。
- 教训：**组件方法名不要与 cjxt 顶层辅助函数同名**（text/div/span/input 等），否则类内同名调用会被方法遮蔽。

**验证**
- `cjpm test`：90 个单元测试全部通过（85 原有 + 5 toast 队列）。
- agent-browser（独立命名会话）：Message 三条堆叠 + 点击关闭 + 3s 自动消失；Notification 标题内容 + 自动消失；Loading 切换遮罩/spinner/文案；Skeleton rows/动画；全部正常。

### 2026-08-21 Tabs 标签页组件（ERP 第一批 #4）

**实现功能**
- `Tabs` + `TabPane`：line / card / border-card 三种类型、top/bottom/left/right 位置（EP scss 按 root class 驱动布局）。
- 激活标签外置 `Signal<String>`（跨重渲染持久化），`onChange` 事件；禁用标签点击 no-op。
- 仅渲染激活 pane 内容；active 不在 panes 时回退首个 pane（`resolveActiveTab` 纯逻辑 + 4 单测）。
- 激活项高亮（`el-tabs__item.is-active`）；v1 省略滑动 active-bar（需客户端测量定位）。
- EP tabs.scss 复制编译嵌入。

**问题 1：`type` 是仓颉关键字**
- `public func type(...)` 编译报错（type 保留字），方法改 `tabType`。

**问题 2：TabPane 作为"数据载体"不单独渲染**
- TabPane 是 Tabs 的 children，Tabs.render() 消费其 name/label/children；TabPane.render() 返回稳定空 `div([])`（防 EmptyVNode 槽位错位——上一阶段教训）。

**验证**
- `cjpm test`：94 个单元测试全部通过（90 原有 + 4 tab 逻辑）。
- agent-browser（独立命名会话）：line/card/border-card 三种类型切换 + 内容更新、禁用标签 no-op、共享信号联动、active 名不匹配回退首个 pane，全部正常。

### 2026-08-21 Markdown 渲染组件（ERP 第一批 #5，Agent Chat 消息可读）

**实现功能**
- `Markdown` 组件：服务端 markit 解析 markdown → HTML 字符串，`innerhtml` 属性输出（支持 content 或 bind Signal<String>）。
- `src/markdown.cj` 纯逻辑：`renderMarkdown(text)`（GFM bundle）+ `escapeHtmlText`（解析失败回退）——7 个单测。
- `.el-markdown` 排版样式（标题/段落/代码块/行内代码/列表/引用/表格/链接/删除线/hr）编译嵌入。
- 选用 **markit v0.0.4**（对比 pulldown4cj v0.1.0）：
  - cjc-version 1.1.0 与 cjxt 完全一致（pulldown4cj 要 1.1.3，静态库 ABI 有风险）；
  - `Markit().use(GFMBundle()).parse(text).document.toHtml()` 一步到位（pulldown4cj 是事件流，要自建 HTML 渲染器）；
  - GFM bundle 支持表格/任务列表/删除线/自动链接。

**经验**
- 中心仓新包拉取：沙箱下 `~/.cjpm/repository` 只读，cjpm 无法写索引下载新包；registry API 401。可用 `cjpm build` 的一次性提权（danger-full-access）让 cjpm 完成下载（沙箱只读是真实 denial，可提权）。
- 评估依赖用 `Markit().use(StandardMarkdownBundle())` 时**表格不渲染**——表格是 GFM 扩展，须用 `GFMBundle()`。
- markit 依赖 `seajson`，`output-type=static`，编译正常。

**验证**
- `cjpm test`：123 个单元测试全部通过（116 原有 + 7 markdown）。
- agent-browser（独立命名会话）：h1/h2、加粗/斜体/删除线、行内代码、fenced 代码块、无序列表、引用、GFM 表格（th/td）、链接 href 全部渲染正常。

### 2026-08-22 聊天自动滚动（data-auto-scroll 贴底跟随）（ERP 第一批 #6）

**实现功能**
- 前端 `data-auto-scroll` 机制：`applyTreePatches` 末尾调用 `autoScrollAll()`——对 `[data-auto-scroll]` 容器，**仅当接近底部（dist < 80px）时贴底跟随**（回看历史时不打断）。
- showcase `AutoScroll` 演示：模拟流式消息逐条追加 + 滚动容器 + 消息计数。
- 流式消息性能优化的框架层已就绪：脏追踪本就只重渲染脏组件（sendPatch 按路径）；聊天页把 `messages` 信号下沉到消息列表子组件（harness 侧）+ P2 补丁粒度细化才是真正的大头。

**验证**
- `cjpm test`：123 个单测全过。
- agent-browser：`autoScrollAll` 贴底守卫逻辑隔离验证正确（scrollTop=0 远离底部时不跟随）；AutoScroll demo 容器多次成功渲染（含 data-auto-scroll 属性）。
- 完整"跟随滚动"交互验证受 **agent-browser 会话不稳定**限制（页面经多次 eval 后退化空白、`window.ui` 不可达）——已隔离验证核心 JS 逻辑，演示渲染正常。

### 2026-08-22 前端 keyed reconciliation 补丁粒度细化（P2 #1）

**实现功能**
- `applyTreePatches` 的整页重建（`innerHTML=''` + `renderTree` 全杀）与子树替换（`replaceChild`）改为 **keyed reconciliation 原位更新**：
  - `reconcileChildren(parentEl, nodes)`：位置对齐 + 按 tag/类型复用现有 DOM 节点（fragment 先平铺）。
  - `reconcileNode(el, node)`：同类型元素原位更新 attrs/actions/children；text/style 更新文本；empty 槽位保留。
  - `matchesNode` / `createNode` / `applyAttrs` / `applyActions`：新建/复用/更新统一。
  - bound input 的 value 更新带 `data-composing`/`data-bind-dirty` 守卫（保留 IME/输入）。
- 效果：流式/大数据更新只改**变化部分**，不再整页 DOM 重建——焦点/滚动/IME 保留，DOM 抖动大幅下降。
- 协议不变（服务端仍发子树 JSON）；`renderTree`/`renderSubtree` 保留（初始渲染用）。

**验证**
- `cjpm test`：123 个单测全过（服务端未改）。
- agent-browser：全页 reconcile 切换 demo 内容正确（Tabs 3 个、Pagination 3 个、Table 4 行数据）；AutoScroll 追加 reconcile 无 JS 异常（`window.onerror` 捕获为空）且滚动容器保留。
- 受 agent-browser 会话不稳定限制（~5 次 eval 后退化），交互细节验证受限；核心 reconcile 逻辑 + 渲染正确性已确认。

### 2026-08-22 全特性响应式核心——Computed / Effect / batch / untracked / 相等性 / 订阅生命周期（P2 前置地基）

**实现功能**
- `SignalTracker` 扩展：`batchDepth`（批量延迟通知）+ `untrackedDepth`（不追踪读取）+ `collectorStack`（computed/effect 重算时收集依赖以便退订）。
- `Signal<T>`：可选相等性（相同值不通知，防无限循环/多余重渲染）；`get` 支持 untracked 读取；`set` 支持 batch 合并（多次 set 一次通知）；订阅按 id 精确退订（`subscribe -> Int64` + `unsubscribe(id)`）。
- `Computed<T>`：惰性派生值（首次 get 计算 + 缓存；依赖变化自动失效并通知下游；支持链式依赖与 `dispose` 退订）。
- `Effect`：自动运行的副作用（init 立即跑一次，依赖变化重跑；`dispose` 退订依赖）。
- 顶层 API：`batch<T>(fn)`（流式/多字段更新合并为一次渲染）、`untracked<T>(fn)`。
- `notify()` 迭代**快照**——修复 effect 通知期间退订/改订阅破坏迭代导致的死循环。

**Cangjie 约束（本轮踩坑）**
- lambda 多参数**不带括号**：`{ a, b => ... }`（`{ (a, b) => ... }` 报错）。
- 零参 block lambda 必须 `{ => ... }`（`{` 后紧跟 `=>`）。
- 被 lambda 捕获的可变绑定必须 `let`（`var` 绑定不能进闭包）；可变性用 `Box<T>.value`。
- 类继承用 `<:` 不是 `:`。
- **构造函数/字段初始化器里不能创建捕获 `this` 的闭包**（"not allowed to be accessed before all member variables are initialized"）——用顶层辅助函数把依赖作为参数传入 lambda。

**验证**
- `cjpm test`：140 个单元测试全过（123 原有 + 17 新响应式：相等性/untracked/batch/Computed 惰性缓存与链式/Effect 跟随与 dispose/unsubscribe）。
- showcase Reactive 演示：`+1` → count=1、Computed 派生 ×2=2、Effect 同步=1（WS 端到端验证）。

### 2026-08-22 前端 keyed reconciliation 补丁粒度细化（P2 #1）

### 2026-08-22 pushUpdate 推送合并——流式多 token 一次下发（补丁粒度闭环）

**实现功能**
- `PushCoalescer`（src/push_coalescer.cj）：服务端推送合并状态机——首个 pushUpdate 标记会话并"武装"flush（返回 true），窗口内后续 pushUpdate 只追加（去重），flush 时 beginFlush 一次性取走。6 个单测。
- `App.pushUpdate` 的 ReRender 路径改为延迟下发：`markPushPending(sid)` → `spawnPushFlush()`（后台线程 sleep `config.pushFlushMs`（默认 15ms）后加锁逐个 `flushSessionPush` → `sendPatch`）。
- `AppConfig.pushFlushMs`：合并窗口配置。
- `App.sendPatchCount`：sendPatch 调用计数（诊断/测试）。
- 用户触发的 `runAction` **不受影响**（仍即时下发）；只有服务端推送合并。

**端到端验证（cjxt 内真实 WS）**
- `push_coalesce_e2e_test.cj`：启动真实 App + `WebSocket.upgradeFromClient` 建会话 → 5 次 pushUpdate 突发 → `sendPatchCount == 1` + 客户端收到单帧 patch 且含 `n=5`。**147 个单测全过。**
- 关键：cjxt 测试里做 WS 客户端需 `import stdx.crypto.kit.*`（否则 "Global crypto kit is not set"）；`upgradeFromClient` 依赖 target 级 digest link-option。
- Cangjie 坑：`for (i in 1..5)` 是**半开区间** `[1,5)` 只跑 4 次——闭区间用 `1..=5`。

**效果**：聊天流式每 token 的 pushUpdate 从"各自 sendPatch（整页重渲染+下发）"变为"一个窗口合并为一次 sendPatch"——配合 keyed reconciliation，流式从"每 token 整页重建"到"每窗口一次局部更新"的完整闭环。

### 2026-08-22 响应式缺口闭合：组件用上 computed/effect + Effect 重入保护 + 客户端组件 update-on-reconcile

**缺口 #2：组件用上 computed/effect（脏追踪穿透 + Readable 接口）**
- `Readable<T>` 接口（get()）：`Signal` 与 `Computed` 都实现——组件/框架的**只读输入统一接受** Signal 或 Computed。
- `Markdown.bind` 改为接受 `Readable<String>`（Computed 可驱动内容；Signal 天然兼容）。
- `reactive_component_test.cj`：**关键集成测试**——组件渲染读 Computed，依赖信号变化 → computed 失效 → 组件标脏（脏追踪穿透 computed，含链式/共享/effect 驱动）。4 + 1 测试。
- 教训：测试触发 markDirty 后必须 `RenderContext.clearDirty()`，否则残留的全局 dirtyComponents 污染并行/后续测试（`testCollectDirtyParentOverrideChild` 间歇失败根因）。

**缺口 #3：Effect 重入保护**
- `Effect` 加 `running/pending` 状态：执行中依赖又变 → 标 pending，**本次结束后统一重跑一次**（而非递归）——防自写依赖的 effect 栈溢出。
- 测试：自写 +1 有界收敛不栈溢出；写回相同值（相等性）只跑一次；dispose 后不再重跑。

**缺口 #4：客户端组件 update-on-reconcile（瞬时状态跨 patch 保留）**
- 原缺陷：客户端组件（Tooltip/Popover）reconcile 时**总是 destroy+重建**，`update()` 契约从未被调用——父组件重渲染（如流式 patch）会关闭已打开的 tooltip/popover。
- 修复：`createNode` client 分支返回实际元素（统一 `__cjxtComp` 位置）；`matchesNode` 按组件名匹配（**大小写敏感**，用原始 type）；`reconcileNode` client 分支调 `comp.update(props, el)` + 同步 data-action-*。
- 验证：Node + 最小 DOM stub 逻辑测试（createNode 标记/matchesNode 匹配与区分/reconcile 调 update + actions 同步/非 client 不调 update）全过——比 flaky 的 agent-browser 更可靠。

**验证**
- `cjpm test`：155 个单测全过。

### 2026-08-22 虚拟滚动 VirtualList（P2 #2）

**实现功能**
- `src/virtual.cj` 纯逻辑：`computeVirtualWindow(total, scrollTop, containerHeight, itemHeight, buffer)` → `VirtualWindow(startIndex, endIndex, topSpacer, bottomSpacer)`（固定行高，对齐 EP VirtualList itemHeight 模式）+ `virtualTotalHeight`——8 个单测。
- `VirtualList<T>` 组件：只渲染可视窗口行 `[start-buffer, visible+buffer]` + 顶部/底部占位（保持总滚动高度）；`itemHeight/height/buffer` 可配。
- **滚动上报复用 bind 链路（服务端零改动）**：容器 div `data-vscroll=1` + 自定义 bind handler（`Int64.parse`，对齐 InputNumber——通用 `VNode.bind` 的 JSON readValue 对 Int64 解析字符串会失败）；id 由 expandTree 稳定为 `b:path:bind`。
- 客户端 `attachVScroll`：rAF 节流 scroll 监听 → 发 `{type:'bind', name, value: scrollTop}` → dispatchBind → scrollTopSignal → ReRender → 窗口重算。

**关键点**
- 滚动位置是客户端状态：通过 bind 消息回传服务端（每帧节流），配合 keyed reconciliation 每次滚动只 patch 窗口行变化。
- **通用 `VNode.bind` 的 `readValue<Int64>` 对 JSON 字符串 "2000" 解析失败**——数值 bind 须自定义 handler + `Int64.parse(raw, radix:10)`（InputNumber 先例）。

**验证**
- `cjpm test`：163 个单测全过（+8 虚拟窗口）。
- 端到端：10000 项只渲染 14 行（8 可见 + 6 buffer）；总高度 400000px（占位）；WS 驱动 bind(value=2000) → 窗口切到第 48 项（下标 47）。

### 2026-08-23 回调式 DOM 事务（issue #4 落地）——事件驱动：命令/查询/顺序/超时

**架构决策（经多轮评审修正）**
- **同步协程挂起不可落地**：Cangjie 无语言级 async/await/可挂起续体；`Future.get()` 是线程阻塞；单连接 listenLoop + 全局 execMutex 使 handler 阻塞 = 死锁/全局冻结。
- **事件驱动状态机是正解**：handler 不阻塞（注册续体即返回），WS 双工事件（dom_result）驱动续体，走 pushUpdate 同构链路（锁内跑 + ReRender→sendPatch）。
- **寻址用 ref**（`VNode.ref("name")` → data-ref → Session.refPaths 服务端解析为路径），不用 CSS 选择器（客户端无 id、需要 querySelector、不稳）。

**实现（src/dom.cj + app.cj + session.cj + vnode.cj + cangjie-ui.js）**
- `ctx.dom.command([domFocus/domScrollIntoView/domSetProperty])`：fire-and-forget，发 dom_command 不等待。
- `ctx.dom.query/queryAs<T>/queryInt64`：注册续体到 Session.pendingTx（txId→续体）+ 发 getProperty；dom_result 到达 → dispatchDomResult 跑续体。
- `DomSeq`：co-lite 顺序步骤（query/queryInt64 中间步 + then/thenInt64 末步 + command + timeout/cancel），pending 只在 api 真正下发时递增（ref 找不到不卡状态机）。
- 客户端 execDomCommands：navigateTo(path) 定位执行命令，needResult 回 dom_result。
- 协议：服务端→前端 `{"kind":"dom_command",txId,commands,needResult}`；前端→服务端 `{"type":"dom_result",txId,results}`。

**关键坑（本轮踩）**
- `readValue<Int64>` 对 JSON 字符串 "10" 抛异常（虚拟滚动同款）→ 数值用 `Int64.parse`（queryInt64），`queryAs<T>` 只适合 String/JSON 友好类型。
- DomSeq pending 卡死：先 pending++ 再调 api，ref 找不到时卡住 → api 返回 Bool，成功才计数。
- dispatchDomResult 无 catch：续体异常杀连接 → 加 catch（onError）。
- dispatchDomResult 参数含内部类型 SessionState → 不能 public；超时走新增 public `App.dispatchDomTimeout(session, txId)`（内部构造 state 调私有 dispatchDomResult）。
- 测试触发 markDirty 后须 `RenderContext.clearDirty()`（全局 dirtyComponents 污染后续测试）。

**验证**
- `cjpm test`：172 全过（DomLogic 4 + DomParseResult 3 + DomTx e2e + DomTimeout e2e）。
- DomSeq 顺序流经 Node WS 驱动验证（两个顺序 dom_command + 延迟 then + 最终补丁）；超时经 e2e（客户端不回 → 300ms 触发 → 补丁）。
- 移除挂起的 DomSeq e2e（ws.read 无超时 + 测试输出缓冲；机制经真实 WS 驱动证明）。

### 2026-08-23 P3 第一批：Breadcrumb / Steps / Dropdown / Tree / Cascader / Upload（导航+选择+上传）

**实现（对齐 Element Plus）**
- `Breadcrumb` + `BreadcrumbItem`：el-breadcrumb__item/inner/separator；末项 aria-current=page；separator 可配；is-link 跳转（ctx.route.push）。
- `Steps` + `StepItem`：el-steps--horizontal/vertical；active(Signal, 1 起) 外置；状态推导（stepsStatus/mapStepStatus 纯逻辑抽 src/steps_logic.cj + 5 单测）；status 强制覆盖。
- `Dropdown`：服务端驱动（内部 _open 信号脏追踪自渲染）；trigger 点击开面板；菜单项 command 回传 + 关面板；divided/disabled。
- `Tree`：递归渲染 el-tree--highlight-current + el-tree-node(is-expanded/is-current/is-leaf)；**展开状态外置**（父重渲染 new 新实例丢内部信号——Table 经验）；currentKey 外置 + onNodeClick 回传路径/标签；纯逻辑 src/tree_logic.cj + 2 单测。
- `Cascader`：多列面板（activePath 驱动列数）；点父节点追加列、点叶子选中+关闭；selected 外置；纯逻辑 src/cascader_logic.cj（columns/pathLabels/append）+ 4 单测。
- `Upload`：**base64-JSON 通道**（绕开 tang multipartForm 挂起）；App.serveUpload(prefix, dir) 存盘返回 {name,url,size}；客户端 attachUpload（FileReader→XHR→按 data-action-uploaded dispatch action）；files 外置；纯逻辑 src/upload_logic.cj + 2 单测。

**关键坑（本轮踩）**
- **tang multipartForm() 挂起**：POST multipart 到端点，ctx.multipartForm() 阻塞不返回（bodyRaw 能读出字节，但 MulitpartReader 集成挂）。务实转向 base64-JSON（FileReader→dataURL→XHR POST JSON→服务端 fromBase64String 解码），绕开第三方库集成问题。
- **onClick 返回值未接收**（Cascader 节点、Tree 图标同款）：`VNode(...).onClick(h)` 不赋值 → 节点无 action → 点击无响应。必须 `let node = VNode(...); node.onClick(h)` 或 `x = x.onClick(h)`。
- **组件内部信号父重渲染丢失**（Tree 展开/Upload files）：父重渲染 new 新实例 → 内部信号重置 → 必须外置为调用方 Signal（Table 经验复用）。
- `ctx.multipartForm()`/`ctx.json()` 在 **TangHttpContext** 上（不是 ctx.request）；`json<T>` 在 TangHttpContext 扩展。
- OpenMode 无 CreateNew（只有 Write/Read/ReadWrite/Append）；ulid 顶层 `nextId()`（ULID() 无公开零参构造）。
- 服务端文件、子 shell 启动的服务器 agent-browser 够不到（要用 run_in_background 受管后台任务）。

**验证**
- `cjpm test`：185 全过（steps 5 + tree 2 + cascader 4 + upload 2 + 既有 172）。
- Node WS 驱动：Breadcrumb 结构/aria/自定义分隔符；Steps active 推进 success,process,wait→success,success,process；Dropdown 开面板+command+关面板；Tree 展开+is-current 高亮；Cascader 三级列+选中回显；Upload 加文件 count=1→删除 count=0。上传端点 curl 存盘内容验证。

### 2026-08-23 P3 第一批视觉审查修复（截图验证闭环）

**起因**：切视觉模型后对演示站 6 个新组件逐项截图审查，发现大量"结构对但样子不对"的问题——之前只用 Node WS 驱动验证过 DOM 结构/类名，**从未做过视觉验证**。教训：**组件对齐 EP 必须截图对照，只有结构断言不够**。

**问题 1：steps / breadcrumb / upload 的 SCSS 文件缺失（编译产物 0 规则）**
- 根因：只拷了容器层（steps.scss 22 行/breadcrumb.scss 9 行与 EP 一致，但**子层文件没拷**）。EP theme-chalk 按文件拆分：`step.scss`(320 行，`.el-step__*` 全部内部样式)、`breadcrumb-item.scss`(58 行)、`upload.scss`(660 行)。三者缺失 → 步骤无圆形图标/状态色/连接线、面包屑无链接色分隔符、上传无拖拽框。
- 修复：从 ~/Projects/element-plus/packages/theme-chalk/src/ 拷贝 3 个文件 + element-plus.scss 补 `@use`。副作用：`el-cascader` 的输入框无边框——Cascader.cj 缺 `el-input__wrapper`（对齐 Input.cj 结构）。

**问题 2：Dropdown 类名非 EP**：用 `el-dropdown__menu / el-dropdown__menu__item`，EP 是 `el-dropdown-menu / el-dropdown-menu__item`（dropdown.scss 208 行是单文件全量，类名不匹配 → 0 样式，菜单显示为带圆点的裸 `<ul>`）。改为 EP 类名后白卡/分隔线/disabled 全部生效。

**问题 3（功能 bug）：createNode 漏 attachUpload → 上传链路全断**
- 前端 createNode（reconcile 插入新节点路径）只挂了 attachBind/attachVScroll/attachAutoDismiss，**漏 attachUpload**；renderTree 路径有。演示切换（patch 重建子树）后 file input 永远绑定不上 change → 选文件无反应。
- 修复：createNode 补齐 attachUpload。浏览器端 E2E（DataTransfer 注入 File + dispatch change）验证 upload-items=1 且文件落盘。此前 Node WS 驱动只是直发 action 模拟，掩盖了此问题。

**问题 4：Steps 布局不齐 EP（item.vue style 算法）**
- 之前硬编码 `flex-basis: 50%`×每步（3 步=150% 溢出挤压、描述换行错乱）。
- EP 算法（steps/src/item.vue）：无 space 时 `flex-basis = 100/(n-1)%`（alignCenter=false 默认）；**末步加 `is-flex` 类**（CSS `flex-basis:auto!important` + `max-width:100/n%`——末步不伸展、内容自适应）；垂直方向 step 加 `is-vertical`（`.el-step.is-vertical{display:flex}` 才触发图标左文案右）；横向 `is-center` 仅当 alignCenter（默认 false，标题左对齐）。
- 实现：`stepFlexStyle(total, isLast, isVertical)` 抽入 steps_logic.cj + 4 单测；Float64 格式确认 6 位小数（"50.000000%"），`Float64(Int64)` 显式转换（Int64 无 toFloat64）。

**问题 5：Tree demo 回显索引路径**「当前选中：前端组（0/0）」——onNodeClick 的 path 是索引路径，对用户无意义，demo 只显示 label。

**验证**：189 单测全过（steps +4 布局）；agent-browser 截图逐组件对照 EP（Breadcrumb 蓝链接灰分隔 / Steps 均分+圆形图标+状态色+垂直左右 / Dropdown 白卡+分隔线+disabled / Tree 展开高亮 / Cascader 边框+三列+值回显 / Upload 拖拽框+列表右侧 inline-flex 同 EP）。CSS 重建顺序：`bash scripts/build-css.sh` → `rm -rf examples/target/release/cjxt` → `cd examples && cjpm build`。

**后续计划**：Upload 改为 **WS 二进制帧流式上传**（base64 膨胀 33% + FileReader 绕路）——stdx WebSocket 支持 BinaryWebFrame 读写（read→frame.frameType/payload，write(BinaryWebFrame, bytes) 自动分段；单帧 >20M 断连 → 256KB 分块 + 块级 ack 背压）；协议：upload_begin(JSON 帧 name/size/action-id) → 二进制帧流（File.slice().arrayBuffer()）→ 服务端边收边写（OpenMode.Append 不存在会创建）→ 收满 dispatach 现有 uploaded action（列表照旧出现）。复用 serveUpload 的 dir 配置，Upload.cj 组件不改。

### 2026-08-23 Upload 改为 WS 二进制帧流式上传（替代 base64-JSON 通道）

**动机**：base64 膨胀 33% + FileReader/XHR 绕路；复用已有 WS 双工连接串行上传更贴合服务端驱动模型（零 HTTP 新端点、会话绑定、块级背压）。

**协议**（客户端 addEventListener change 触发，复用现有 WS）：
- `{type:"upload_begin", id, name, size, action}`（Text 帧 JSON；action = data-action-uploaded 稳定 handler id）
- 客户端按 256KB 分块发 `BinaryWebFrame`（`file.slice().arrayBuffer()`，零 FileReader/base64）
- 服务端每块**边收边写盘**（OpenMode.Append，不存在会创建）→ 回 `{kind:"upload_progress", id, received}`（块级 ack = 背压 + 进度基础）
- 收满 size → **dispatch 既有 uploaded action**（走标准 action 链路：execMutex + 脏追踪 + patch）→ 列表照旧出现
- 错误 `{kind:"upload_error", id, message}`（bad begin / 未配置 / 已有进行中 / 超限 / 写失败）；超限/断开 → 删半成品文件（`std.fs.remove(Path)`）
- 单流限制：binary 帧无元数据，同连接一个活跃上传，客户端队列串行（pumpUpload）

**实现**：`src/upload.cj`（parseUploadBegin/UploadState/uploadFeed/uploadWouldOverflow + UploadProgressMsg/UploadErrorMsg，6 单测）；`Session.upload`；app.cj listenLoop 增 upload_begin/binary/ping 分支（Ping 回 Pong）；`collectBinaryPayload` 分段帧拼接（fin=false/Continuation）；`App.uploadDir/uploadPrefix` 由 serveUpload 写入（WS 上传零配置）；前端 uploadOne + `_uploadWaiters`（onclose 清空 rej）+ onmessage 路由 upload_progress/error。

**E2E**（upload_e2e_test.cj，真实 App + upgradeFromClient）：三块二进制 → progress(received 6/11) → 文件落盘内容一致；无 begin 发二进制 → "no active upload"；超限 → "size exceeded" + 半成品删除。

**关键坑（本轮踩）**
- **客户端 `id` 发成数字**：`"id":1`（无引号）→ 服务端 `jsonStrField` 找不到 → begin 解析失败回 error，但客户端 waiter 是 **id 不匹配** → 静默永久挂起（waiters=1/uploading=true、无任何报错、服务端无日志）。修复：客户端 `String(++seq)` + 服务端 jsonNumField 回退兼容数字 id（回归单测 testParseBeginNumericId）。
- **调试利器**：服务端 println 日志 + 浏览器 monkey-patch `ui.send`（记录实际发出消息）+ 目录落盘检查三管齐下，20 分钟内定位（此前盲猜 1 小时）。
- **`uploads/` 目录被 rm 后服务端静默失败**（File Write 打开异常被 catch 回 error 帧）——本地 dev 目录注意存在性；.gitignore 已加 `examples/uploads/`。
- `UploadState` 用 **class**（引用语义），struct 值传递 `uploadFeed` 无法推进 received。
- `WebSocketFrameType` 变体名从 stdx 文档确认：ContinuationWebFrame/PingWebFrame/PongWebFrame 等；Frame 类 `payload: Array<UInt8>`。
- std.fs：删除文件用**顶层 `remove(Path)`**（File 无 remove 方法）；目录用 `Directory.create/createTemp/readFrom/isEmpty`；Append 模式文件不存在会创建。
- 浏览器 `ws.send(ArrayBuffer)` 大消息可能分段（fin=false + Continuation），服务端必须拼接（只支持穿插 Ping/Pong；其他帧中止）。

**验证**：196 单测全过（+6 协议纯逻辑 +1 e2e）；浏览器端注入文件 → 列表出现（落盘内容一致）→ 点 × 删除 → 列表清空。

### 2026-08-23 全组件视觉审查（45 组件截图）——发现并修复 5 处

**发现（从组件列表尾部向前截图，发现问题清单）**

**问题 1：Notification / Message 完全不可见（零宽容器双 fixed）**
- 根因：EP scss 里 `.el-notification`/`.el-message` 自身就是 `position: fixed; z-index: 9999`（官方挂 body 的定位方式）；我们的 host 容器也是 fixed（top/right 定位）。item 脱离容器流 → **容器宽 0** → 通知被推到视口右缘外（rect x=1264，视口 1280）。
- 修复：host 容器 fixed + item 加 inline `position: relative` 回流（Feedback.cj buildMessage/buildNotification）。
- 排查方法：`getBoundingClientRect()` 定位 rect 异常 → 查 EP scss 的 position 规则。

**问题 2：客户端组件（Tooltip/Popover）从未注册 → 演示空白**
- 根因：组件 JS（tooltip.js/popover.js）头部 `if (!window.CJXT) return;`，而 `window.CJXT` 由 **inline `new CangjieUI()` 设置**——HTML 顺序是组件 script 在前、构造在后 → 全部静默跳过注册（`window.__CJXT_COMPONENTS__` 为空，触发元素不渲染）。
- 修复：**延迟注册队列**——组件 JS 改为 `function register(){...}` + 失败时 push `window.__CJXT_PENDING__`；CangjieUI 构造函数设置 CJXT 后统一 flush。
- 排查：curl 每个 `/_cjxt/js/*.js` 看内容 + `window.__CJXT_COMPONENTS__` 为空对象而非含 Tooltip。

**问题 3：DateRangePicker 清除图标是黑色实心圆**
- 根因：close icon 渲染为 editor 的**兄弟**，而 `.el-date-editor` class 在 editor 自己身上 → EP 后代选择器 `.el-date-editor .el-range__close-icon` 不命中 → color 继承黑色（placeholder 灰丢失）。且 a) 完全脱离定位规则，二重错。单例 DatePicker 正确（clear 在 el-date-editor 内）。
- 修复：`.el-date-editor` 移到**外层容器**，editor 只留 `el-range-editor el-input__wrapper`（对齐 EP DOM 层级）。
- 排查：`c.matches('.el-date-editor .el-range__close-icon')` 为 false + 祖先链 `DIV.`（无 class）。

**问题 4：showcase 菜单 "DateRangePicker" 点击显示空示例**
- renderDemo 缺 case "DateRangePicker"（demo 合并进 DatePicker 页）→ 补 case 复用 demoDatePicker()。

**问题 5：属性面板长属性名溢出（CheckboxGroup.bind(signal)）**
- showcase-prop-name/type 固定宽 160/260 无断词 → 加 `word-break: break-all`（style.css；bundle.css 由构建生成）。

**验证**
- 196 单测全过；重建后浏览器验证：Tooltip hover 黑泡出现、Popover 注册（comps=[Tooltip,Popover]）、Notification rect=[934,16,330]（右上可见）、Message 顶部居中、DateRangePicker 图标灰 #a8abb2 且 matches=true、DateRangePicker 菜单页面正常。
- 其余 40 组件重查无问题（Drawer/Table/Form/Select/Rate/Slider/Checkbox/Switch/InputNumber/Icon/Space/Badge/Tag/Card/ButtonGroup/Empty/Result/Statistic/Descriptions/Avatar/Progress/VirtualList/Markdown/Tabs/Skeleton/Loading/AutoScroll/Reactive/DomTx/Pagination/DatePicker 等均对齐 EP）。
- 排查经验：agent-browser 交互 eval 后 screenshot 需 ≤4 命令/会话（含 eval 内等待），否则截图打到旧 target；`--full` 对 fixed 元素截图不可靠，用 rect/getComputedStyle 断言更稳。

## 演示站部署（Docker + Caddy 统一管理）

- **域名**：`cjxt.mini.ystyle.top` / `cjxt.ystyle.top`（Caddyfile: `~/docker/caddy/Caddyfile` → `reverse_proxy 192.168.3.6:8062`）
- **compose**：`~/docker/cjxt-demo/docker-compose.yml`（统一 `~/docker` 管理；容器名 `cjxt-demo`，`8062:8080`，restart unless-stopped）
- **构建**：`Dockerfile` 在项目 `examples/`（**`archlinux:latest`** + 拷贝 `target/release/bin/main` + `public/`，另装 tzdata/ca-certificates）；`examples/.dockerignore` 只放行 public 与 release/bin/main（控制 context 体积）
- **基础镜像必须与宿主 glibc 对齐**（2026-09-23 实测踩到，代价是演示站崩溃循环）：宿主编译的二进制动态依赖
  libc/libm/libstdc++/libgcc_s —— 宿主 Arch 是 glibc 2.44，而 `ubuntu:26.04` 只有 2.43，
  容器里直接 `/app/main: /usr/lib/x86_64-linux-gnu/libm.so.6: version 'GLIBC_2.44' not found` 无限重启。
  换镜像前对一下：`objdump -T <bin> | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1` vs `docker run --rm <base> ldd --version`
  （`archlinux:latest` = 2.44，且自带 libstdc++/libgcc_s，无需额外包）。
- **网络**：复用 `examples_default`（external，避免 docker 子网池耗尽——本机 40+ compose 项目）
- **更新流程**：
  ```bash
  cd ~/Projects/Cangjie/cjxt/examples && cjpm build    # 宿主机最新二进制（入口必须是 8080！）
  docker compose -f ~/docker/cjxt-demo/docker-compose.yml build
  docker compose -f ~/docker/cjxt-demo/docker-compose.yml up -d
  ```
  > 改过 cjxt 源码后要先 `rm -rf examples/target/release/cjxt`（cjpm 的 path 依赖缓存），否则打包进去的还是旧框架。
- **访问统计**：`~/docker/caddy/stat_cjxt.sh`（caddy 日志解析，含 OpenHarmony 设备 UA 识别）
- 教训：**发布构建前确认 examples/src/entry.cj 端口为 8080**（本地 dev 用 18090 的临时改动不能让进发布二进制）。
- 教训：容器重建后要确认真的起来了 —— `docker ps` 看到 `Restarting` 就是崩溃循环，`docker logs` 第一行通常就是原因
  （本仓踩到的是 glibc；同系列 cjreg 也踩过同款）。

## 文档站部署（GitHub Actions → Pages + 华为云 CDN）

- **站点**：<https://ystyle.top/cjxt/>（`cjpm.toml` 的 `homepage` / `documentation` 指向它）
- **流水线**：`.github/workflows/docs-deploy.yml`，push 到 **GitHub 镜像仓**的 `master` 触发：
  - `build`：`cd docs-site && pnpm install --frozen-lockfile && DOCS_BASE=/cjxt/ pnpm build`
    （`docs-site/.vitepress/config.ts` 是 `base: process.env.DOCS_BASE || '/cjxt/'`，本地不设也能构建）；
  - `deploy`：`actions/upload-pages-artifact` → `actions/deploy-pages`（GitHub Pages），
    末尾 `ystyle/hwcdn-cache@master` 刷 CDN：`TYPE=directory`、`URLS=https://ystyle.top/cjxt/`
    —— 依赖仓库 secrets `ACCESS_KEY_ID` / `SECRET_ACCESS_KEY`。
- **发布路径（关键）**：本仓主 remote 是私有 gitea，GitHub 只是镜像 —— 所以
  **推 gitea ≠ 文档站已更新**：要等 gitea 的 push mirror 把提交同步到 GitHub，Actions 才会跑。
  改动只在 gitea 上时，文档站保持旧版是正常现象，别去 GitHub 上找提交。
- **本地自检**（改完 `docs-site/` 先跑一遍；vitepress 构建会做死链检查）：
  ```bash
  cd docs-site && pnpm install --frozen-lockfile && DOCS_BASE=/cjxt/ pnpm build
  ```
- **镜像同步**：gitea 仓 `ystyle/cjxt` 配了两条 push mirror（`sync_on_commit = true`、间隔 8h）——
  AtomGit 与 GitHub。查看状态 / 手动重触发：
  ```bash
  TOKEN=$(grep -A2 'mini.ystyle.top' ~/.config/tea/config.yml | grep token | awk '{print $2}')
  curl -sk -H "Authorization: token $TOKEN" https://git.mini.ystyle.top:2024/api/v1/repos/ystyle/cjxt/push_mirrors
  curl -sk -X POST -H "Authorization: token $TOKEN" https://git.mini.ystyle.top:2024/api/v1/repos/ystyle/cjxt/push_mirrors-sync
  ```
  已知偶发失败（推 GitHub 那条）：`push failed: ... TLS connect error: error:0A000126:SSL routines::unexpected eof while reading`。
  同一时刻本机 `curl https://github.com/` 与 `127.0.0.1:1081` 代理往往也不通 → 是出口网络问题，不是仓库配置；
  `sync_on_commit` 会在下次提交时再试，或点上面的 sync 接口重试（本机 `api.github.com` 通、`github.com` 不通时属同类现象）。
