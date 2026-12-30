# cjxt 动效设计（Motion）

> 状态：设计稿（2026-12-30）  
> 范围：cjxt 组件库、JS 客户端组件、wasm island 的进入/离开与状态过渡。

## 1. 结论

cjxt 的动效不新增一套协议，也不引入动画框架，按「谁拥有 DOM、谁负责动画」拆成三层：

1. **状态变化用 CSS transition**：节点不销毁，只改 class / attribute / CSS 变量；服务端只下发最终状态。
2. **节点进入/离开用客户端生命周期**：JS 客户端组件或保持挂载的浮层负责 enter/leave class，等 `transitionend` 后再移除。
3. **连续动画用本地 rAF**：图表、虚拟列表、拖拽、Canvas 等由 JS 宿主或 wasm 本地驱动，不按帧走服务端往返。

页面级切换可用 View Transitions API 作为渐进增强，不阻塞组件动效。

## 2. 背景

- cjxt 是服务端驱动 UI：服务端渲染 VNode / patch，前端负责 DOM reconcile。
- `ClientComponentNode`（`cjxt_shared/src/vnode.cj`）让 JS 客户端组件拥有自己的 DOM 生命周期；`IslandNode` 让 wasm island 拥有独立渲染区域。
- EP 的 SCSS 已经带了 `--el-transition-*` 变量和部分 transition 规则（`cjxt/public/css/element-plus.css`），但移植组件时主要保留了静态样式：
  - 很多组件没有把 `is-active` / `is-open` / `is-checked` 等状态 class 接到 transition；
  - 浮层关闭时服务端直接移除节点，CSS 没有机会播放 leave；
  - 组件没有统一的 enter/leave helper，也没有 `prefers-reduced-motion` 降级。

## 2.1 EP SCSS 现有动效盘点

结论：**EP SCSS 已经带了一套可复用的动效资产，不需要重新发明 transition 类**；当前问题主要是「组件没接上」。

### 已有资产

- `cjxt/public/scss/element-plus/common/transition.scss`
  - `.fade-in-linear-enter-active / leave-active / enter-from / leave-to`
  - `.el-fade-in-enter-active / leave-active / enter-from`
  - `.el-zoom-in-center-* / zoom-in-top-* / zoom-in-bottom-* / zoom-in-left-*`
  - `.collapse-transition`、`.el-collapse-transition-enter-active / leave-active`
  - `.horizontal-collapse-transition`
  - `.el-list-enter-active / leave-active / enter-from / leave-to`
  - `.el-opacity-transition`
- `common/var.scss` 定义了 `$transition`、`$transition-duration`、`$transition-function-*`，编译后对应 `--el-transition-duration`、`--el-transition-fade`、`--el-transition-md-fade` 等 CSS 变量。
- `common/popup.scss` 有遮罩动画 `v-modal-in / v-modal-out`。
- 组件级 SCSS 已经带了 transition，例如：
  - `button.scss`、`checkbox.scss`、`switch.scss`
  - `collapse-item.scss`、`card.scss`、`calendar.scss`
  - `carousel.scss`、`cascader.scss`、`anchor.scss`、`alert.scss`
- 这些规则已经编进 `cjxt/public/css/element-plus.css`，运行时可直接使用。

### 现状缺口

| 项目 | 现状 | 说明 |
|---|---|---|
| 状态 class | 部分已接 | `Switch` / `Checkbox` / `Collapse` 已有 `is-checked` / `is-active` 等，CSS transition 可直接生效 |
| 组件 hover/focus | 基本可用 | 只要组件输出正确的 `is-focus` / `is-active` / `is-disabled`，SCSS 里的 transition 会自动工作 |
| Collapse 高度动画 | 已有内联实现 | `Collapse.cj` 已用 `max-height` + inline transition；尚未统一到 EP `collapse-transition` 类 / token |
| 浮层 enter/leave | 未接 | EP 的 `el-fade-in` / `el-zoom-in-*` 类需要 JS 切换，cjxt 的浮层目前没有 transition helper |
| `prefers-reduced-motion` | 未加 | SCSS/编译 CSS 都没有降级规则 |

### 对 Phase 1 的影响

- **不要另造一套 transition class**：优先复用 `common/transition.scss` 的类名和 `--el-transition-*` 变量。
- Phase 1 的重点从「写 CSS」变成：
  1. 审计组件是否输出正确的状态 class；
  2. Collapse 已有内联 `max-height` 过渡，后续统一到 EP 类 / token；优先审计其它组件状态 class；
  3. 给浮层接 `el-fade-in` / `el-zoom-in-*` 的 enter/leave class（helper 放到 Phase 2）；
  4. 增加 `prefers-reduced-motion`；
  5. 用 CSS 契约测试锁定这些已有规则没有被破坏。
- 只有 EP 没有覆盖的交互（如新的拖拽/图表动画）才补 cjxt 自有 token。

## 3. 设计原则

1. **服务端只表达目标状态**：不发送 duration、不按帧发送动画状态，不在服务端 sleep。
2. **动画时长由客户端决定**：默认来自 CSS token；组件可局部覆盖。
3. **DOM 生命周期决定动效边界**：节点被服务端 patch 删除后无法可靠播放 leave；需要 leave 的组件必须保持挂载或由客户端组件管理。
4. **优先 transform / opacity**：避免频繁动画 width/height/top/left；必须做高度动画时限定在小范围（Collapse 等）。
5. **可降级**：`prefers-reduced-motion: reduce` 时关闭非必要动画；JS helper 与 CSS 都要处理。
6. **无服务端状态依赖**：动画被打断、页面刷新或宿主断开时，最终状态仍由服务端 patch 决定。

## 4. 分层方案

### 4.1 第一层：CSS 状态过渡

适用：节点持续存在，仅状态 class / attribute 变化。

典型组件：

- Button / Input / InputNumber / Select / Checkbox / Radio / Switch
- Tabs / Menu / Collapse 内容区 / Table 行 hover
- Tag / Badge / Progress / Pagination
- Dialog / Drawer 的持久化 open 状态

做法：

```css
/* 统一 token，优先复用 EP 已有变量 */
:root {
  --cjxt-motion-duration-fast: 150ms;
  --cjxt-motion-duration-base: 200ms;
  --cjxt-motion-duration-slow: 300ms;
  --cjxt-motion-ease-standard: cubic-bezier(0.23, 1, 0.32, 1);
  --cjxt-motion-ease-in-out: cubic-bezier(0.645, 0.045, 0.355, 1);
}

.el-button {
  transition: color var(--cjxt-motion-duration-fast) var(--cjxt-motion-ease-standard),
              background-color var(--cjxt-motion-duration-fast) var(--cjxt-motion-ease-standard),
              border-color var(--cjxt-motion-duration-fast) var(--cjxt-motion-ease-standard);
}

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
    scroll-behavior: auto !important;
  }
}
```

约束：

- 组件状态变化时保持同一个根节点；避免因为服务端重新渲染导致整个子树被替换。
- 对 Collapse / Tabs 等布局变化，优先使用 CSS grid / transform；高度动画只做短时过渡。
- 不在服务端生成 transition 时长或动画帧。

### 4.2 第二层：客户端 enter / leave

适用：节点挂载/卸载，或需要 enter/leave 阶段 class 的浮层。

典型组件：

- Tooltip / Popover
- Dropdown / Select 下拉面板
- DatePicker / TimePicker / Cascader 面板
- MessageBox / Notification
- Dialog / Drawer（需要关闭动画时）

#### 4.2.1 通用 transition helper

在 `cjxt/public/js/cangjie-ui.js` 增加一个无依赖 helper，供 JS 客户端组件和壳层使用：

```js
// 语义草案
CJXT.transition(el, {
  mode: 'enter' | 'leave',
  display: 'block',              // enter 时设置
  enterClass: 'el-fade-in-enter-active',
  enterFromClass: 'el-fade-in-enter-from',
  leaveClass: 'el-fade-in-leave-active',
  leaveToClass: '',
  duration: 200,
  onDone: () => {}
});
```

helper 要求：

- 监听 `transitionend`，同时用 `setTimeout(duration + buffer)` 兜底，避免 transition 被覆盖时卡死。
- 同一元素重复 enter/leave 时取消上一次 pending 动画，后一次状态优先。
- `prefers-reduced-motion: reduce` 时直接跳到终态并立即执行回调。
- 只操作 class，不写内联动画时长；时长来自 CSS 变量或参数。

#### 4.2.2 客户端组件生命周期

JS 客户端组件目前通过 `create / update / destroy` 管理 DOM。建议：

- `create` 阶段加 enter class；
- `destroy` 阶段如果存在 leave 动画，先挂 leave class，动画结束后再移除；
- 需要异步 `destroy` 时，由壳层支持 `destroy` 返回 Promise 或提供 `beforeDestroy` / `leave` 钩子；
- 不改变服务端协议；服务端仍只发送目标 props / 是否显示。

### 4.3 第三层：本地连续动画

适用：每帧变化或大范围局部交互。

- 图表：当前 `cjxt-charts` 已在 JS 宿主用 `requestAnimationFrame` 驱动 Canvas 命令，继续沿用；
- 虚拟列表：滚动窗口由 island/JS 本地维护，行进入/离开、重排用 CSS transform / FLIP；
- 拖拽、缩放、滚动条、手势：JS 本地更新，松手/结束时再必要时回报服务端；
- 不在服务端按帧发 patch。

## 5. 浮层策略（重点）

浮层是当前最大的缺口，因为关闭时服务端通常会直接删除节点。统一按两种策略处理：

### 5.1 持久节点 + open 状态

适合 Dialog / Drawer / MessageBox：

```html
<div class="el-dialog" data-open="true|false">...</div>
```

- 服务端保留节点，只切换 `data-open` 或 `is-open`；
- CSS 控制 opacity / transform；
- 关闭后节点仍挂载（可配合 `display:none` 在 transition 结束后隐藏）；
- 优点：不需要客户端组件管理整个浮层，关闭动画天然可用。

### 5.2 客户端组件管理 DOM

适合 Tooltip / Popover / Dropdown / DatePicker：

- 这些组件本来就有 JS 客户端逻辑，直接由 `create / update / destroy` 控制显示与销毁；
- 关闭时先播放 leave，再移除 DOM；
- 服务端只传 `visible` / 目标状态，不关心动画何时结束。

**约束**：服务端条件渲染的节点如果在关闭时立刻删除，就不承诺 leave 动画；需要关闭动画的组件必须走以上两种策略之一。

## 6. 页面切换（可选）

在支持 View Transitions API 的浏览器中，路由切换可包一层：

```js
if (document.startViewTransition) {
  document.startViewTransition(() => { /* 应用新页面 patch */ });
}
```

不支持时直接切换；不做强制依赖。

## 7. 组件清单与优先级

| 优先级 | 组件 | 方案 |
|---|---|---|
| P0 | Button / Input / Checkbox / Radio / Switch / Tag / Tabs / Collapse | CSS 状态过渡 |
| P0 | Tooltip / Popover / Dropdown | 客户端 enter/leave |
| P0 | Dialog / Drawer / MessageBox | 持久节点 + open，或客户端生命周期 |
| P1 | Select / DatePicker / TimePicker / Cascader | 客户端 enter/leave |
| P1 | Notification / Message | 客户端 enter/leave |
| P2 | Table / VirtualList 行进入/离开 | 本地 CSS / FLIP |
| P2 | 页面路由切换 | View Transitions API 渐进增强 |

## 8. 测试与验收

### CSS 契约测试

- 按现有测试方式断言关键选择器存在 `transition` / `@keyframes` 规则；
- 断言 `prefers-reduced-motion` 规则存在。

### 浏览器测试

- 触发打开/关闭，检查 `getComputedStyle(el).transitionDuration` 与 `transitionend`；
- 断言关闭动画期间节点仍在 DOM，动画结束后才移除；
- 用 `agent-browser` 模拟 `prefers-reduced-motion`，确认直接到终态；
- 已提供 `scripts/motion-smoke.sh`：覆盖 Tooltip enter/leave、Dialog 打开/关闭 leave、Message 标记；
- 快速重复开关，确认旧动画被取消且不残留。

### 回归边界

- 不改变服务端 patch 语义；
- 不影响无动画/低性能设备；
- 不因动画阻塞状态更新或导致节点重复。

## 9. 分阶段实施

### Phase 1：CSS 状态动效

- 统一 motion token；
- 给 P0 非浮层组件补 transition；
- 加 `prefers-reduced-motion` 降级；
- 补 CSS 契约测试。

### Phase 2：transition helper + JS 客户端组件

- 在 `cangjie-ui.js` 加 `CJXT.transition`；
- 接入 Tooltip / Popover / Dropdown；
- 补浏览器测试。

### Phase 3：浮层生命周期

- Dialog / Drawer / MessageBox 改持久节点或客户端管理；
- 验证关闭动画和快速重复开关。

### Phase 4：连续动画与页面切换

- VirtualList FLIP / 行进入离开；
- 路由 View Transitions 渐进增强；
- 视觉回归。

## 10. 非目标

- 不引入动画库（GSAP / Framer Motion 等）；
- 不做服务端按帧动画；
- 不为了动效改变现有组件 API；
- 不承诺在节点被服务端立即删除的情况下播放 leave。

## 11. 待定问题

- `AppConfig` 是否需要全局 motion 开关（首版只做 CSS 变量 + reduced-motion）；
- `ClientComponent.destroy` 是否正式支持 Promise，还是另加 `leave` 生命周期；
- 浮层是统一改为持久节点，还是按组件分别选择客户端管理；
- 是否需要为动效增加组件级 `duration` prop（首版不做，统一走 CSS 变量）。

## 12. 当前落地状态（2026-12-30）

- 已增加 `prefers-reduced-motion` 全局降级；
- 已增加 `AppConfig(motion: false)` 全局动效关闭（body 标记 `data-cjxt-motion="off"`，CSS/JS 同时降级）；
- Tooltip / Popover / Popconfirm 支持 `.duration(ms)` 组件级过渡时长；
- 已增加 `CJXT.transition` helper（enter/leave、取消、超时兜底、reduced-motion）；
- Tooltip / Popover / Popconfirm 已接入 EP `el-fade-in-*` 过渡；
- Dropdown 改为持久节点 + `is-open` 状态类，使用 CSS opacity/transform 过渡；
- Dialog / Drawer / MessageBox 标记 `data-cjxt-leave`，移除时由 CangjieUI 播放 leave 过渡并延迟移除；
- Select / DatePicker / Cascader 面板标记 `data-cjxt-leave`，并复用 pop-in 进入动画；
- TimePicker 持久面板改为 `is-open` 状态类，使用 opacity/transform/visibility 过渡；
- Tooltip / Popover / Popconfirm 的 `destroy` 也会播放 popper leave；
- Message / Notification 条目标记 `data-cjxt-leave` 并增加淡入动画；
- VirtualList 行增加 hover/选中背景与颜色过渡，以及行进入淡入动画（reduced-motion 下关闭）；行节点增加 `data-key`，数据更新后由 JS 做 FLIP 重排；
- Collapse 过渡改用 `.cjxt-collapse-wrap` 类与 `--el-transition-duration` token，不再写内联 transition。
- `loadNewPage` 在支持 View Transitions API 且未启用 reduced-motion 时使用 `document.startViewTransition`，否则直接切换；旧/新 root 的动画时长与缓动复用 `--el-transition-*` token；
- 已补 InputNumber / Tag / Pagination / Dropdown 菜单项 / Select 下拉项的 CSS 状态过渡；Table 启用 EP 行过渡 class；Collapse 内联过渡改用 `--el-transition-duration` token。
- 修复首屏客户端组件注册顺序：先 flush pending，再 init 渲染首屏；
- 后续仍待处理：Dialog / Drawer / MessageBox 的关闭动画，Select / DatePicker / TimePicker / Cascader 面板，VirtualList 与页面切换。

