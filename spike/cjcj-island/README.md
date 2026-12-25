# cjcj island spike（Counter）

> 状态：实验分支 `spike/cjcj-island`，不进入 v1 发布包。
> 目的：验证 cjcj v0.0.7 `wasm32-js` 能否承载一个「有本地状态、能操作 DOM、能把动作送出 island」的客户端组件。

## 结论

- **可行**：一个最小 Counter island 已经能编译、在浏览器里挂载、点击更新 DOM、通过薄桥把 action POST 到宿主。
- **但还不适合产品化**：cjcj v0.0.7 有三个与 DOM 绑定直接相关的阻塞（见下），且 wasm + 适配器 gzip 约 117KB；本 PoC 只是独立运行时，**还不能直接复用 cjxt 的 VNode/Signal/服务端模型**。
- **结论不变**：v1 继续 WS 服务端驱动；wasm 只作为未来客户端组件（island）的候选，不阻塞 v1。

## 跑起来

### 1) 构建（需要 cjcj v0.0.7 的 wasm SDK）

```sh
CJCJ_SDK=/path/to/cjcj-wasm/cangjie sh build.sh
```

产物：`counter.wasm` / `counter.mjs` / `counter.d.mts`（已 `.gitignore`，不入库）。

### 2) 本地静态服务 + 动作接收

```sh
python3 serve.py   # http://127.0.0.1:18081/
```

`index.html` 里注入了 `window.cjxtIslandHost.emitAction(name, value)` 薄桥：
- 记录到页面 `#log` 与 `window.__cjxtIslandActions`；
- `fetch('/action', ...)` POST 给 `serve.py`，落到 `actions.log`。

浏览器打开后：初始 count=0，点 `+1` → count=1，页面 log 与服务端 `actions.log` 各出现一条 `counter/bump 1`。

## 实测数据（2026-12-25，linux-x64-wasm SDK）

| 产物 | raw | gzip |
|---|---:|---:|
| `counter.wasm` | 381,283 B | 102,613 B |
| `counter.mjs`（适配器） | 52,230 B | 14,161 B |
| **合计** | **433 KB** | **~117 KB** |

- 浏览器加载（本地 HTTP）：`counter.mjs` ~6.1ms、`counter.wasm` ~4.2ms（资源计时，未含解析/实例化细节）。
- 连续 1000 次同步 `bump()`（只改一个 `textContent`，跳过宿主 fetch）：**5.5ms**（约 5.5µs/次）。这只是文本更新，不是整棵组件树重渲染；真实 island 的 DOM 工作量会大得多。
- 对比现有 cjxt 客户端 JS：106KB raw / 30.6KB gzip（不含 wasm 运行时）。也就是说最小 island 的传输成本已经接近 4 倍现有客户端的 gzip 体积。

## 踩到的 cjcj v0.0.7 问题（都影响 DOM 绑定）

1. **`-O2` 剥离带 String 参数/返回的 `@JSExport`**（[#956](https://github.com/cjcj-dev/cjcj/issues/956)）
   - 本 PoC 的 `mount(rootId: String): Int32` 在 `-O2` 下没有 wasm export，适配器 `load()` 后拿不到 `mount`；`-O1` 正常。
   - 原 issue 只写了「String 返回」，这里补充：**String 参数**也会触发（返回 Int32 也一样）。
2. **`@JS foreign class` 方法返回 `Option<foreign class>` 触发 sema 错**（[#959](https://github.com/cjcj-dev/cjcj/issues/959)）
   - `func getElementById(id: String): Option<Element>` 报 `invalid sema type on lit_const_expr`；改成直接返回 `Element` 才通过。
   - DOM 绑定天然需要 nullable 查询，这是实际阻塞。
3. **`@JS foreign interface` 作参数类型触发 CHIR 崩溃**（[#957](https://github.com/cjcj-dev/cjcj/issues/957)）
4. **函数类型参数不支持**：`addEventListener(type, handler)` 不能直接跨边界；事件监听由 JS 薄桥注册，再调用 wasm 导出 `bump()`。
5. **不能直接复用 cjxt 包**：cjxt 根包依赖 `std.reflect`、`tang`、`std.fs` 等，wasm32-js 不可用；本 PoC 只能独立实现状态与 DOM。

## 如果继续推进，还缺什么

- cjcj 修复上述 1/2（至少让 `-O2` 保留 copy-transport 导出、允许 Optional 返回）。
- `cjxt-shared` 模型层（VNode/Component/Signal/Protocol）拆成 wasm 可编译的独立包；`cjxt.host` 已先行落地（HostBridge/HostContext/HostSignal）。
- DOM 绑定层（`foreign class` 声明 + 集合包装类）与 JS 薄桥（事件委托、WebSocket/fetch、`window.cjxtIslandHost` 类似接口）。
- 构建/分发：wasm 资源路由（`application/wasm`）、CSP 加 `'wasm-unsafe-eval'`、自包含 file:// 内联、JS fallback。

## 复现证据

- 浏览器：count 0 → 1；`window.__cjxtIslandActions=[{name:'counter/bump',value:1}]`。
- 服务端：`actions.log` 收到 `{"name": "counter/bump", "value": 1}`。
- 单元/构建：`cjc --target=wasm32-js --output-type=dylib -O1 counter.cj -o counter.wasm` 成功。
