// Node 探针：验证 wasm 侧 hostCall 导出与 islandOnCallResult 回调（不需要 DOM）。
const calls = [];
const logs = [];
globalThis.cjxtIslandHost = {
  hostLog(msg) { logs.push(msg); },
  hostCall(instanceId, requestId, method, argsJson) {
    calls.push({ instanceId, requestId, method, argsJson });
  },
  hostListen() {},
};
const { load, islandOnEvent, islandOnCallResult } = await import('./build/poc.mjs');
await load();
// activeInstance 初始为 0；事件 2 = callGreet("world")，事件 3 = callAdd(2,3)。
islandOnEvent(0, 2, '{}');
islandOnEvent(0, 3, '{}');
islandOnCallResult(0, 1, true, '"hello, world"');
console.log(JSON.stringify({ calls, logs }, null, 2));
