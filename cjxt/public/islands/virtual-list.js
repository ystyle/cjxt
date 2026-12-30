// cjxt 内置 VirtualList island 适配器。
// wasm 内完成滚动窗口/行 DOM/选中；滚动期间不产生 WS 调用。

let mountSeq = 0;
const instances = new Map();

function log(message) {
  console.log("[island-vlist]", message);
  if (typeof window !== "undefined") {
    window.__islandLog = window.__islandLog || [];
    window.__islandLog.push(message);
  }
}

function installHost() {
  if (globalThis.cjxtIslandHost && globalThis.cjxtIslandHost.__cjxtVlistHost) return;
  globalThis.cjxtIslandHost = {
    __cjxtVlistHost: true,
    hostListen(instanceId, el, event, handlerId) {
      const entry = instances.get(instanceId);
      if (!entry) return;
      const fn = (e) => {
        const target = e.target && e.target.closest ? e.target.closest("[data-index]") : null;
        const actionEl = e.target && e.target.closest ? e.target.closest("[data-action]") : null;
        // 高 DPI / 浏览器缩放时 scrollTop 可能是小数；服务端 wasm 按整数解析，
        // 直接传 "364.5" 会 parse 失败变成 0，导致滚动后窗口不更新（空白/卡住）。
        const st = e.target && typeof e.target.scrollTop === "number" ? e.target.scrollTop : 0;
        const payload = JSON.stringify({
          type: e.type,
          index: target ? (target.getAttribute("data-index") || "") : "",
          action: actionEl ? (actionEl.getAttribute("data-action") || "") : "",
          key: e.key || "",
          scrollTop: String(Number.isFinite(st) ? Math.round(st) : 0),
        });
        const flags = entry.api.islandOnEvent(instanceId, handlerId, payload);
        if (flags & 1) e.preventDefault();
        if (flags & 2) e.stopPropagation();
      };
      el.addEventListener(event, fn);
      entry.listeners.push({ el, event, fn });
    },
    hostAction(instanceId, name, paramsJson) {
      const entry = instances.get(instanceId);
      if (!entry || !entry.bridge || typeof entry.bridge.action !== "function") return;
      let params = {};
      try { params = JSON.parse(paramsJson || "{}"); } catch (_) { params = {}; }
      entry.bridge.action(name, params);
    },
    hostLog(message) { log(message); },
  };
}

export async function mount(container, props, bridge) {
  const instanceId = ++mountSeq;
  const modUrl = new URL("./virtual-list.mjs", import.meta.url);
  modUrl.searchParams.set("instance", String(instanceId));
  const mod = await import(modUrl.href);
  const api = await mod.load();
  installHost();
  container.id = "cjxt-island-vlist-" + instanceId;
  container.replaceChildren();
  const entry = { api, bridge, listeners: [] };
  instances.set(instanceId, entry);
  api.islandInit(instanceId, container.id, JSON.stringify(props || {}));
  return {
    update(nextProps) {
      if (!instances.has(instanceId)) return;
      const before = new Map();
      container.querySelectorAll('.cjxt-vlist-row[data-key]').forEach((row) => {
        before.set(row.getAttribute('data-key'), row.getBoundingClientRect());
      });
      api.islandUpdate(instanceId, JSON.stringify(nextProps || {}));
      const raf = window.requestAnimationFrame || ((fn) => setTimeout(fn, 16));
      raf(() => {
        if (!instances.has(instanceId)) return;
        container.querySelectorAll('.cjxt-vlist-row[data-key]').forEach((row) => {
          const old = before.get(row.getAttribute('data-key'));
          if (!old) return;
          const now = row.getBoundingClientRect();
          const dy = old.top - now.top;
          if (Math.abs(dy) < 1) return;
          row.style.transition = 'none';
          row.style.translate = '0 ' + dy + 'px';
          raf(() => {
            row.style.transition = '';
            row.style.translate = '';
          });
        });
      });
    },
    destroy() {
      for (const h of entry.listeners.splice(0)) {
        h.el.removeEventListener(h.event, h.fn);
      }
      api.islandDestroy(instanceId);
      instances.delete(instanceId);
      container.replaceChildren();
    },
  };
}
