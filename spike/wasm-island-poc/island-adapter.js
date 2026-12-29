// Phase 3 adapter: 把 wasm Counter island 挂进 cjxt 壳的 island 容器。
// 服务端调用走 cjxt 壳的 bridge.call（与页面共用同一条 WS）；wasm 侧仍用 hostCall/
// islandOnCallResult 导出接口。

let mountSeq = 0;
const instances = new Map(); // numeric instanceId -> { api, bridge, listeners }

function log(message) {
  console.log("[island-adapter]", message);
  if (typeof window !== "undefined") {
    window.__islandLog = window.__islandLog || [];
    window.__islandLog.push(message);
  }
}

function installHost() {
  if (globalThis.cjxtIslandHost && globalThis.cjxtIslandHost.__cjxtMultiHost) return;
  globalThis.cjxtIslandHost = {
    __cjxtMultiHost: true,
    hostListen(instanceId, el, event, handlerId) {
      const entry = instances.get(instanceId);
      if (!entry) return;
      const fn = (e) => {
        const payload = JSON.stringify({ type: e.type, clientX: e.clientX || 0, clientY: e.clientY || 0 });
        const flags = entry.api.islandOnEvent(instanceId, handlerId, payload);
        if (flags & 1) e.preventDefault();
        if (flags & 2) e.stopPropagation();
      };
      el.addEventListener(event, fn);
      entry.listeners.push({ el, event, fn });
    },
    hostLog(message) {
      log(message);
    },
    hostCall(instanceId, requestId, method, argsJson) {
      const entry = instances.get(instanceId);
      if (!entry) return;
      let args;
      try {
        args = JSON.parse(argsJson || "[]");
      } catch (err) {
        entry.api.islandOnCallResult(instanceId, requestId, false,
          JSON.stringify({ code: "bad_args", message: "invalid args json" }));
        return;
      }
      entry.bridge.call(method, args).then((value) => {
        if (!instances.has(instanceId)) return;
        entry.api.islandOnCallResult(instanceId, requestId, true, JSON.stringify(value));
      }).catch((err) => {
        if (!instances.has(instanceId)) return;
        entry.api.islandOnCallResult(instanceId, requestId, false,
          JSON.stringify(err || { code: "error", message: "call failed" }));
      });
    },
  };
}

export async function mount(container, props, bridge) {
  const instanceId = ++mountSeq;
  // 每个 island 实例一个 wasm 模块实例（模块 URL 带 query 区分模块映射；
  // wasm 文件本身仍按相对路径缓存/复用）。
  const modUrl = new URL("./build/poc.mjs", import.meta.url);
  modUrl.searchParams.set("instance", String(instanceId));
  const mod = await import(modUrl.href);
  const api = await mod.load();
  installHost();
  container.id = "cjxt-island-mount-" + instanceId;
  container.replaceChildren();
  const entry = { api, bridge, listeners: [] };
  instances.set(instanceId, entry);
  log("mount id=" + instanceId);
  api.islandInit(instanceId, container.id, JSON.stringify(props || {}));
  return {
    update(nextProps) {
      if (!instances.has(instanceId)) return;
      api.islandUpdate(instanceId, JSON.stringify(nextProps || {}));
    },
    destroy() {
      log("destroy id=" + instanceId);
      for (const h of entry.listeners.splice(0)) {
        h.el.removeEventListener(h.event, h.fn);
      }
      api.islandDestroy(instanceId);
      instances.delete(instanceId);
      container.replaceChildren();
    },
  };
}
