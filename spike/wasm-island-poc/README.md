# cjxt wasm island Phase 3 PoC

> 对应 [docs/wasm-island-plan.md](../../docs/wasm-island-plan.md) 阶段 1-3。
> 独立实验目录，不进入 cjxt 主包/默认发布链。

## 范围

- 用 cjcj 0.0.8 wasm32-js 编译 `cjxt_shared` 与 island
- 验证 `cjxt_shared` 的 `Signal` / `Effect` 在 wasm 运行时可用
- typed DOM（`@JS foreign class`）读写 DOM
- JS host 事件桥（handlerId，不跨 FFI 传闭包）
- island 生命周期：`islandInit(instanceId, containerId, propsJson)` / `islandUpdate` / `islandDestroy`
- 服务端调用：`hostCall` → 壳 `CangjieUI.call` → WS `call` → cjxt `@ClientCallable` → `result` → wasm `islandOnCallResult`
- Phase 3：`IslandNode` 占位节点 + JS 壳加载/实例化/props 更新/卸载/fallback/错误边界
- 最小 cjxt 服务端 `server/`（页面 `/` 为 island 演示页，`/poc/*` 为静态资源）

## 构建

需要 cjcj 0.0.8 wasm SDK + cjcj-stdx 0.0.8 wasm（默认路径 `../../../.scratch/cjcj-0.0.8/cangjie`，可用 `CJCJ_SDK` 覆盖）。

```sh
sh build.sh
```

服务端依赖 cjxt 主包（path 依赖），修改 cjxt 后需要先重建 cjxt workspace：

```sh
eval "$(cjvs env zsh)" && eval "$(cjvs stdx env zsh)"
(cd ../../ && cjpm build -j 16)
(cd server && cjpm build -j 16)
./server/target/release/bin/main
```

浏览器打开 <http://127.0.0.1:18083/>。

## 页面可做

- 两个 Counter wasm island 独立挂载：初始显示 0 和 100；各自 `+1` 互不影响
- `server +1`：服务端更新 props，两个 island 收到 `islandUpdate`（1 / 101）
- `call demo.greet`：island 通过壳的 `bridge.call` 调服务端，结果在 island 内显示 `hello, world`
- `toggle island`：移除两个 island（销毁 + 取消 pending 调用），再点一次重新挂载并读到当前 props
- `Broken` island：loader 失败，保留 fallback；点 fallback 里的按钮仍可走服务端 action 并收到补丁更新
- island 包装元素带 `data-ref="counter-island"`，服务端 ref 可寻址到容器

Phase 2 静态页仍可用：<http://127.0.0.1:18083/poc/index.html>（本地计数、`demo.*` 调用、超时/取消）。

Node 探针（不需要 DOM）：

```sh
node probe-call.mjs
```

## 实测（2026-12-29）

- `poc.wasm`：1,638,847 B / gzip 471,644 B / brotli 345,766 B（含 cjxt_shared + stdx JSON 链）
- `poc.mjs`：54,364 B / gzip 14,490 B
- agent-browser：两个 island 独立挂载/本地计数、服务端 props 更新、`demo.greet` 调用、toggle 销毁与重挂、Broken fallback + fallback action、`data-ref` 均通过

## 已知边界

- 每个 island 实例独立 wasm 模块实例（`poc.mjs?instance=N`），共享 runtime/编译缓存待后续
- island 内部 DOM 归 island 所有，服务端不 patch 内部节点；fallback 挂载成功后隐藏，不再随服务端更新
- `propsJson` 目前只解析 `{"count":N}` 或裸数字
- 无 `stream`；取消是协议级 best-effort（服务端不中断正在执行的方法，只抢占结果结算权）
- wasm 侧类型化 stub 为手写（`callGreet` / `callAdd` 等）；宏/代码生成待后续
- 没有 pointermove/rAF 合并（Phase 4 按需）
- CSP 需要 `script-src ... 'wasm-unsafe-eval'`（spike 服务端已配置）
