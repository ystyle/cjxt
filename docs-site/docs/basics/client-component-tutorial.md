# 教程：写一个 JS 客户端组件

这一节从零写一个 `CounterButton`：服务端持有 `count`，浏览器端用 JS 渲染按钮，点击后通过标准 action 回写服务端。

> 只需要展示、没有交互的组件，直接用 `@ClientComponent` 宏即可；需要自定义事件时用 `ClientComponentNode` 手写 `render()`。

## 1. 服务端组件

```cangjie
import cjxt.*
import cjxt.components.*
import std.collection.HashMap
import stdx.encoding.json.stream.JsonSerializable

public class CounterButton <: Component {
    var _count: Int64
    var _onClickH: Option<ActionHandler> = None

    public init(count: Int64) {
        this._count = count
    }

    public func onClick(h: ActionHandler): CounterButton {
        this._onClickH = Some(h)
        this
    }

    public func render(): IComponent {
        let props = HashMap<String, JsonSerializable>()
        props["count"] = this._count
        var node = ClientComponentNode("CounterButton", props)
        match (this._onClickH) {
            case Some(h) => node = node.on("onClick", h)
            case None => ()
        }
        node
    }
}
```

要点：

- `ClientComponentNode("CounterButton", props)` 的组件名必须和前端注册名一致。
- `.on("onClick", handler)` 生成稳定 handler id，并下发 `actions: {"onClick": "..."}`。
- 服务端不需要知道 DOM 细节，只负责 props 和 action。

## 2. 页面里使用

```cangjie
var count = Signal<Int64>(0)

CounterButton(count.get()).onClick({ ctx =>
    count.set(count.get() + 1)
    PatchResult.ReRender
})
```

`count` 变化后页面重新 `render()`，`CounterButton` 会收到新的 `props.count`，前端调用 `update(props)`。

## 3. 前端 JS 组件

创建 `public/js/counter-button.js`：

```javascript
(function() {
    function register() {
        if (!window.CJXT) return false;
        window.CJXT.registerComponent('CounterButton', class {
            create(props, container) {
                const btn = document.createElement('button');
                btn.className = 'my-counter';
                btn.addEventListener('click', () => {
                    const action = container.getAttribute('data-action-onClick');
                    if (action && window.ui) {
                        window.ui.send({
                            type: 'action',
                            name: action,
                            params: {},
                            sessionId: window.ui.sessionId
                        });
                    }
                });
                container.appendChild(btn);
                this._btn = btn;
                this._render(props);
                return container;
            }
            _render(props) {
                this._btn.textContent = 'Count: ' + (props.count ?? 0);
            }
            update(props) {
                if (this._btn) this._render(props);
            }
            destroy(el) {}
        });
        return true;
    }
    if (!register()) {
        window.__CJXT_PENDING__ = window.__CJXT_PENDING__ || [];
        window.__CJXT_PENDING__.push(register);
    }
})();
```

说明：

- `create(props, container)` 创建 DOM，返回的根元素会被加上 `data-action-*` 属性；所以这里从 `container` 取 `data-action-onClick`。
- `update(props)` 在服务端 props 变化时被调用，**不要重建整个 DOM**，只更新变化部分。
- `destroy(el)` 清理事件监听器、定时器和挂到 body 的浮层。
- 如果 JS 文件比 `new CangjieUI()` 先执行，`window.CJXT` 还不存在，所以用 `__CJXT_PENDING__` 延迟注册；这是内置组件同样的做法。

## 4. 把 JS 接进应用

```cangjie
import embed.macros.*

let _counterButtonJS = @EmbedString("public/js/counter-button.js")

App()
    .UseComponent()
    .addJS(_counterButtonJS)
    .serve()
```

- `@EmbedString` 的路径按**包根目录**解析（包含 `src/` 的目录），不是相对 `.cj` 文件。
- `UseComponent()` 只负责内置的 `CangjieUI`、Tooltip/Popover/Popconfirm 等 JS；自定义组件用 `App.addJS(...)` 追加。
- 如果 JS 文件在 `public/js/components/`，也可以和内置组件一样通过 `UseComponent()` 或自己的注册函数统一 `addJS`。

## 5. 验证

1. 打开页面，按钮应显示 `Count: 0`。
2. 点击按钮，WS 应发送 `type: "action"`，服务端 `count` 变为 1。
3. 页面重渲后按钮显示 `Count: 1`。

## 6. 什么时候不要用 JS 客户端组件

- 需要本地保存大量状态、滚动窗口、复杂列表渲染 → 用 [wasm island 教程](/docs/basics/island-tutorial)。
- 只做纯展示、无交互 → 直接用服务端 VNode，不必引入客户端组件。
