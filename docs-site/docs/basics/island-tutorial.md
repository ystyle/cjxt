# 教程：使用与编写 WASM 孤岛

WASM 孤岛组件（wasm island）适合需要**浏览器本地状态**的组件：虚拟滚动、拖拽、展开/折叠、大量数据渲染。服务端只下发结构化 props，滚动和窗口计算在 wasm 内完成，只有业务事件才回服务端。

> 口语里也常被直白地称为 **WASM 客户端组件**——更直观好懂，但严格按 Islands Architecture 的含义来说不够准确；本文统一用 **WASM 孤岛**。

## 前置条件：cjcj

**编写/重新编译自定义 WASM 孤岛需要 cjcj**。cjcj 是第三方仓颉自举重写编译器，提供 `wasm32-js` 目标；它不是官方 Cangjie 工具链。

- 仓库：<https://github.com/cjcj-dev/cjcj>
- 发布页：<https://github.com/cjcj-dev/cjcj/releases>
- 文档：<https://github.com/cjcj-dev/cjcj-docs>

本教程使用 **cjcj v0.0.8** 的 wasm SDK。安装/激活后，`cjc --target=wasm32-js` 才能编译 `.wasm` + `.mjs`；官方工具链没有这个目标。

注意：**只使用内置 `VirtualListIsland` / `TreeV2` / `SelectV2` / `TableV2` 时不需要安装 cjcj**——cjxt 已经内置编译好的 `virtual-list.{wasm,mjs,js}`。只有修改 wasm 源码或编写新的 WASM 孤岛才需要 cjcj。

## 方式一：直接用内置 VirtualListIsland

大多数业务不需要自己写 wasm。cjxt 已经内置 `virtual-list` 孤岛，直接组合 `VirtualListIsland` + `VirtualRow` 即可。

```cangjie
import cjxt.*
import cjxt.components.*
import std.collection.ArrayList

let rows = ArrayList<VirtualRow>()
for (i in 0..10000) {
    rows.add(VirtualRow("k${i}", "行 ${i}"))
}

let list = VirtualListIsland(Signal<ArrayList<VirtualRow>>(rows))
    .itemHeight(40)
    .height(400)
    .buffer(3)
    .onSelect({ ctx =>
        let key = match (ctx.params.get("key")) { case Some(v) => v case None => "" }
        // key 是行 key；在这里更新服务端 Signal 或调用业务回调
        PatchResult.ReRender
    })
```

应用入口必须注册孤岛资产：

```cangjie
App()
    .UseComponent()
    .UseIslands()
    .serve()
```

`UseIslands()` 会：

- 注入 `cjxt-island.css`
- 注册 `/_cjxt/islands/virtual-list.{js,mjs,wasm}`
- 在默认 CSP 中加入 `script-src 'wasm-unsafe-eval'`

`VirtualRow` 的字段：

| 字段 | 说明 |
|---|---|
| `key` / `text` | 行 key 与文本 |
| `secondary` | 次要文本 |
| `indent` / `indentPx` | 层级缩进 / 像素缩进 |
| `paddingLeft` | 总左内边距（`-1` 表示按 indent 计算） |
| `disabled` / `selected` | 禁用 / 选中高亮 |
| `className` | 追加 class |
| `expandable` / `expanded` | 展开图标与状态；点击发 `toggle` action |
| `actionValue` | 业务自定义 action 值 |
| `cells` | 表格单元格（`VirtualCell`），用于 TableV2 |

`VirtualListIsland.onToggle(...)` 接收 `toggle` action，适合 TreeV2 这种树形组件。

## 方式二：编写自己的 WASM 孤岛

下面从零写一个最小 `Counter` 孤岛：按钮在浏览器本地计数，同时把变化回传给服务端。

### 1. 目录与 wasm 源码

```text
islands/counter/
  src/dom.cj
  src/counter.cj
  build.sh
```

`src/dom.cj`（只声明需要的最小 DOM / host 接口）：

```cangjie
package counter

@JS[global]
public foreign class Element {
    public mut prop textContent: String
    public mut prop className: String
    public func appendChild(child: Element): Element
}

@JS[global]
public foreign class Document {
    public func createElement(tag: String): Element
    public func querySelector(selector: String): Option<Element>
}

@JS[global, getter, name: "document"]
foreign func getDocument(): Document

@JS[global: "cjxtIslandHost"]
foreign func hostListen(instanceId: Int32, el: Element, event: String, handlerId: Int32): Unit

@JS[global: "cjxtIslandHost"]
foreign func hostAction(instanceId: Int32, name: String, paramsJson: String): Unit
```

`src/counter.cj`：

```cangjie
package counter

import stdx.encoding.json.{JsonInt, JsonObject, JsonValue}

var activeInstance: Int32 = 0
var count: Int64 = 0
var valueEl: Option<Element> = None

func parseCount(propsJson: String): Int64 {
    let v = try { JsonValue.fromStr(propsJson) } catch (_: Exception) { return 0 }
    match (v) {
        case o: JsonObject =>
            match (o.get("count")) {
                case Some(n) => match (n) {
                    case i: JsonInt => i.getValue()
                    case _ => 0
                }
                case None => 0
            }
        case _ => 0
    }
}

@JSExport
public func islandInit(instanceId: Int32, containerId: String, propsJson: String): Unit {
    activeInstance = instanceId
    count = parseCount(propsJson)
    let root = match (getDocument().querySelector("#" + containerId)) {
        case Some(el) => el
        case None => return
    }
    let value = getDocument().createElement("span")
    value.textContent = count.toString()
    let btn = getDocument().createElement("button")
    btn.textContent = "+1"
    let _ = root.appendChild(value)
    let _ = root.appendChild(btn)
    valueEl = Some(value)
    hostListen(activeInstance, btn, "click", 1)
}

@JSExport
public func islandUpdate(instanceId: Int32, propsJson: String): Unit {
    if (instanceId != activeInstance) { return }
    count = parseCount(propsJson)
    match (valueEl) {
        case Some(el) => el.textContent = count.toString()
        case None => ()
    }
}

@JSExport
public func islandOnEvent(instanceId: Int32, handlerId: Int32, payloadJson: String): Int32 {
    if (instanceId != activeInstance || handlerId != 1) { return 0 }
    count += 1
    match (valueEl) {
        case Some(el) => el.textContent = count.toString()
        case None => ()
    }
    hostAction(activeInstance, "changed", "{\"count\":\"" + count.toString() + "\"}")
    0
}

@JSExport
public func islandDestroy(instanceId: Int32): Unit {
    if (instanceId != activeInstance) { return }
    activeInstance = 0
    valueEl = None
}
```

### 2. 构建 wasm

`build.sh`：

```sh
#!/bin/sh
set -eu
cd "$(dirname "$0")"
SDK="${CJCJ_SDK:-../../../.scratch/cjcj-0.0.8/cangjie}"
export PATH="$SDK/bin:$PATH"
. "$SDK/envsetup.sh"
STDX="$SDK/stdx/wasm32_js_cjnative/static/stdx"
OUT="../../public/islands"
mkdir -p "$OUT"
cjc --target=wasm32-js --output-type=dylib -O2 \
  --import-path "$STDX" -L "$STDX" \
  -l stdx.encoding.json.stream -l stdx.encoding.json -l stdx.serialization.serialization \
  src/dom.cj src/counter.cj -o "$OUT/counter.wasm"
ls -lh "$OUT/counter.wasm" "$OUT/counter.mjs"
```

运行 `sh build.sh`，产物：`counter.wasm` + `counter.mjs`。`cjcj` 的 SDK 路径按本机实际位置调整。

### 3. 写适配器 JS

适配器是浏览器端的「前端组件」，导出 `mount(container, props, bridge)`：

```javascript
let mountSeq = 0;
const instances = new Map();

function installHost() {
    if (globalThis.cjxtIslandHost && globalThis.cjxtIslandHost.__counterHost) return;
    globalThis.cjxtIslandHost = {
        __counterHost: true,
        hostListen(instanceId, el, event, handlerId) {
            const entry = instances.get(instanceId);
            if (!entry) return;
            const fn = (e) => {
                const flags = entry.api.islandOnEvent(instanceId, handlerId, JSON.stringify({
                    type: e.type, key: e.key || ""
                }));
                if (flags & 1) e.preventDefault();
                if (flags & 2) e.stopPropagation();
            };
            el.addEventListener(event, fn);
            entry.listeners.push({ el, event, fn });
        },
        hostAction(instanceId, name, paramsJson) {
            const entry = instances.get(instanceId);
            if (!entry) return;
            let params = {};
            try { params = JSON.parse(paramsJson || "{}"); } catch (_) {}
            entry.bridge.action(name, params);
        },
        hostLog(message) { console.log("[island-counter]", message); },
    };
}

export async function mount(container, props, bridge) {
    const instanceId = ++mountSeq;
    const modUrl = new URL("./counter.mjs", import.meta.url);
    modUrl.searchParams.set("instance", String(instanceId));
    const mod = await import(modUrl.href);
    const api = await mod.load();
    installHost();
    container.id = "cjxt-island-counter-" + instanceId;
    container.replaceChildren();
    const entry = { api, bridge, listeners: [] };
    instances.set(instanceId, entry);
    api.islandInit(instanceId, container.id, JSON.stringify(props || {}));
    return {
        update(nextProps) {
            if (instances.has(instanceId)) api.islandUpdate(instanceId, JSON.stringify(nextProps || {}));
        },
        destroy() {
            for (const h of entry.listeners.splice(0)) h.el.removeEventListener(h.event, h.fn);
            api.islandDestroy(instanceId);
            instances.delete(instanceId);
            container.replaceChildren();
        },
    };
}
```

### 4. 服务端组件与注册

```cangjie
import cjxt.*
import cjxt.components.*
import std.collection.HashMap
import stdx.encoding.json.stream.JsonSerializable

public class CounterIsland <: Component {
    var _count: Int64
    var _onChanged: Option<ActionHandler> = None

    public init(count: Int64) { this._count = count }
    public func onChanged(h: ActionHandler): CounterIsland {
        this._onChanged = Some(h)
        this
    }
    public func render(): IComponent {
        let props = HashMap<String, JsonSerializable>()
        props["count"] = this._count
        var node = IslandNode("counter",
            props: props,
            src: "/_cjxt/islands/counter.js",
            fallback: Some(div([text("加载中...")])))
        match (this._onChanged) {
            case Some(h) => node = node.on("changed", h)
            case None => ()
        }
        node
    }
}
```

应用入口注册资产：

```cangjie
import embed.macros.*

let _counterJS = @EmbedString("public/islands/counter.js")
let _counterMjs = @EmbedString("public/islands/counter.mjs")
let _counterWasm = @EmbedBytes("public/islands/counter.wasm")

App()
    .UseComponent()
    .addIsland("counter", _counterJS, _counterWasm, mjs: _counterMjs)
    .serve()
```

页面中使用：

```cangjie
var count = Signal<Int64>(0)

CounterIsland(count.get()).onChanged({ ctx =>
    let raw = match (ctx.params.get("count")) { case Some(v) => v case None => "" }
    if (raw != "") { count.set(Int64.parse(raw, radix: 10)) }
    PatchResult.ReRender
})
```

### 5. 生命周期约定

| wasm 导出 / 适配器 | 说明 |
|---|---|
| `islandInit(instanceId, containerId, propsJson)` | 挂载：查容器、建 DOM、注册事件 |
| `islandUpdate(instanceId, propsJson)` | props 更新：不要重建容器，只更新变化部分 |
| `islandOnEvent(instanceId, handlerId, payloadJson)` | 事件回调；返回位掩码（1=preventDefault，2=stopPropagation） |
| `islandDestroy(instanceId)` | 清理 wasm 侧状态 |
| 适配器 `mount` 返回 `{ update, destroy }` | JS 壳负责调用 |

### 6. 验证

1. 页面首次加载：fallback 显示，随后 `data-cjxt-island-ready="1"`。
2. 点击 `+1`：数字本地递增，不产生 WS 滚动/更新；只发一条 `changed` action。
3. 服务端更新 `count` 后重新下发 props，`islandUpdate` 更新数字。
4. 页面切换：`islandDestroy` 被调用，事件监听器清理。

## 什么时候用哪种？

- 轻量交互（Tooltip/Popover/按钮）→ JS 客户端组件。
- 本地状态 + 大数据（虚拟滚动/表格/树/拖拽）→ WASM 孤岛。
- 只是展示数据 → 服务端 VNode，不需要前端组件。
