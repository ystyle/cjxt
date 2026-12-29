# cjxt wasm island Phase 2 PoC

> 对应 [docs/wasm-island-plan.md](../../docs/wasm-island-plan.md) 阶段 2。
> 独立实验目录，不进入 cjxt 主包/默认发布链。

## 范围

- 用 cjcj 0.0.8 wasm32-js 编译 `cjxt_shared` 与 island
- 验证 `cjxt_shared` 的 `Signal` / `Effect` 在 wasm 运行时可用
- typed DOM（`@JS foreign class`）读写 DOM
- JS host 事件桥（handlerId，不跨 FFI 传闭包）
- island 生命周期：`islandInit` / `islandUpdate` / `islandDestroy`
- 服务端调用：`hostCall` → JS host WS `call` → cjxt `@ClientCallable` → `result` → wasm `islandOnCallResult`
- 客户端超时/取消：pending requestId 表、超时发 `cancel`、断线 `connection_lost`、3s 重连
- 最小 cjxt 服务端 `server/`（只读/示例方法 `demo.greet` / `demo.add` / `demo.forbidden` / `demo.slow` / `demo.whoami`）

## 构建

需要 cjcj 0.0.8 wasm SDK + cjcj-stdx 0.0.8 wasm（默认路径 `../../../.scratch/cjcj-0.0.8/cangjie`，可用 `CJCJ_SDK` 覆盖）。

```sh
sh build.sh
```

## 运行

先构建并启动最小服务端（端口 18083；工作目录必须是本目录，`serveStatic("/poc", ".")` 依赖它）：

```sh
eval "$(cjvs env zsh)" && eval "$(cjvs stdx env zsh)"
(cd server && cjpm build -j 16)
./server/target/release/bin/main
```

浏览器打开 <http://127.0.0.1:18083/poc/index.html>。

页面可做：

- 点 `+1` 本地计数；`islandUpdate(count=10)` 改 props；`islandDestroy` / `reload`
- 点 `call demo.greet` / `call demo.add` / `call demo.forbidden`，结果在 `#island-call-result` 显示
- 点 `call demo.slow`（服务端 sleep 2000ms）：默认超时 3000ms 内成功；
  在控制台执行 `window.cjxtIslandConfig.callTimeoutMs = 500` 后再点，会得到 `timeout`，
  且 2s 后迟到的正常结果不会覆盖超时结果

Node 探针（不需要 DOM）：

```sh
node probe-call.mjs
```

## 实测（2026-12-29）

- `poc.wasm`：1,636,285 B / gzip 471,080 B / brotli 345,101 B（含 cjxt_shared + stdx JSON 链）
- `poc.mjs`：54,258 B / gzip 14,466 B
- agent-browser：`demo.greet` → `hello, world`；`demo.add` → `5`；`demo.forbidden` → `{"code":"forbidden","message":"demo forbidden"}`；`demo.slow` 默认超时成功；500ms 超时后迟到结果不覆盖

## 已知边界

- 单实例 PoC；`Signal` 是模块级状态，未实现多实例表（接口保留 `instanceId`）
- `propsJson` 目前只解析 `{"count":N}` 或裸数字
- 无 `stream`；取消是协议级 best-effort（服务端不中断正在执行的方法，只抢占结果结算权）
- wasm 侧类型化 stub 为手写（`callGreet` / `callAdd` 等）；宏/代码生成待后续
- 没有 pointermove/rAF 合并（Phase 3/4 按需）
