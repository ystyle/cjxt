# cjxt wasm island Phase 1 PoC

> 对应 [docs/wasm-island-plan.md](../../docs/wasm-island-plan.md) 阶段 1。
> 独立实验目录，不进入 cjxt 主包/默认发布链。

## 范围

- 用 cjcj 0.0.8 wasm32-js 编译 `cjxt_shared` 与 island
- 验证 `cjxt_shared` 的 `Signal` / `Effect` 在 wasm 运行时可用
- typed DOM（`@JS foreign class`）读写 DOM
- JS host 事件桥（handlerId，不跨 FFI 传闭包）
- island 生命周期：`islandInit` / `islandUpdate` / `islandDestroy`
- 本阶段不含服务端 `call`/WS 通信；下一阶段接 `call/result`

## 构建

需要 cjcj 0.0.8 wasm SDK + cjcj-stdx 0.0.8 wasm（默认路径 `../../../.scratch/cjcj-0.0.8/cangjie`，可用 `CJCJ_SDK` 覆盖）。

```sh
sh build.sh
```

## 运行

```sh
python3 serve.py   # http://127.0.0.1:18083/
```

页面可做：点 `+1` 本地计数；点 `islandUpdate(count=10)` 改 props；点 `islandDestroy` 销毁；`reload` 重新挂载。

## 已知边界

- 单实例 PoC；`Signal` 是模块级状态，未实现多实例表（接口保留 `instanceId`）
- `propsJson` 目前只解析 `{"count":N}` 或裸数字，Phase 2 接统一 JSON codec
- 没有 `hostCall` / WS 通信（Phase 2）
- 没有 pointermove/rAF 合并（Phase 2/3 按需）
