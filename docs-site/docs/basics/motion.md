# 动效与过渡

cjxt 不引入动画框架。动效按「谁拥有 DOM」分成三层：

1. **CSS 状态过渡**：节点不销毁，只改 class / attribute / CSS 变量。
2. **客户端 enter / leave**：JS 客户端组件或保持挂载的浮层负责过渡类，动画结束后再移除。
3. **本地连续动画**：图表、虚拟列表、拖拽等由 JS / wasm 本地驱动，不走服务端按帧往返。

## CSS 状态过渡

EP SCSS 已经带了 transition 资产，cjxt 直接复用：

- `fade-in-linear-*` / `el-fade-in-*`
- `el-zoom-in-center/top/bottom/left-*`
- `collapse-transition` / `el-collapse-transition-*`
- `el-list-enter/leave-*`
- `el-opacity-transition`

常用 token：

```css
--el-transition-duration
--el-transition-duration-fast
--el-transition-function-ease-in-out-bezier
--el-transition-function-fast-bezier
--el-transition-fade
--el-transition-md-fade
```

组件只要输出正确的状态 class（如 `is-checked` / `is-active` / `is-focus` / `is-open`），对应的 transition 会自动生效。

## 客户端 enter / leave

`CJXT.transition(el, options)` 提供统一的过渡 helper：

```js
CJXT.transition(popper, {
  mode: 'enter',
  display: 'block'
});

CJXT.transition(popper, {
  mode: 'leave',
  onDone: () => popper.remove()
});
```

默认复用 `el-fade-in-enter-active` / `el-fade-in-enter-from` / `el-fade-in-leave-active`。

Tooltip / Popover / Popconfirm 支持组件级时长：

```cangjie
Tooltip("提示", "悬停").duration(400)
Popover("内容", "点击", "").duration(300)
Popconfirm("确认?", "删除").duration(250)
```

helper 会：

- 监听 `transitionend`，超时兜底
- 重复触发时取消旧动画
- `prefers-reduced-motion: reduce` 时直接跳到终态

## 服务端移除节点时的 leave

给需要关闭动画的节点加 `data-cjxt-leave="fade"`。当服务端 patch 删除或替换该节点时，`CangjieUI` 会：

1. 把节点移到 `document.body`
2. 播放 leave 过渡
3. 动画结束后移除

目前已经标记的组件：

- Dialog / Drawer / MessageBox
- Select / DatePicker / Cascader
- Message / Notification

> 服务端条件渲染后立刻删除的节点无法可靠播放 leave；需要关闭动画的组件应保持挂载或由客户端组件管理。

## 持久浮层

Dropdown 和 TimePicker 使用持久节点 + 状态类：

- Dropdown：`is-open`
- TimePicker：`is-open` + `data-cjxt-time-panel`

关闭时通过 `opacity` / `transform` / `visibility` 过渡，不立即移除节点。

## 页面切换

`loadNewPage` 在浏览器支持 `document.startViewTransition` 且未开启 `prefers-reduced-motion` 时，使用 View Transitions API；否则直接切换。

## 无障碍

全局样式包含：

```css
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
    scroll-behavior: auto !important;
  }
}
```

JS helper 也会检测同一个媒体查询，避免只依赖 CSS。

应用也可以通过 `AppConfig(motion: false)` 全局关闭动效：页面 body 会带 `data-cjxt-motion="off"`，CSS 与 JS helper 同时降级。

## 当前覆盖

- Tooltip / Popover / Popconfirm
- Dropdown
- Dialog / Drawer / MessageBox
- Select / DatePicker / Cascader / TimePicker
- Message / Notification
- VirtualList 行状态
- 页面 View Transition

设计细节与后续计划见 [motion-design.md](https://atomgit.com/ystyle/cjxt/blob/master/docs/motion-design.md)。
