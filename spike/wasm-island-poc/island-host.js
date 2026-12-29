// Phase 1 island host bridge:
// - owns wasm loading / island lifecycle
// - translates DOM listener registration into handlerId callbacks
// - (Phase 2) routes hostCall to cjxt WS call/result
// No VNode patch logic here; island owns its container DOM.

let api = null;
const instanceId = 1;
const listeners = [];
let active = false;
let rootEl = null;

function log(message) {
  const el = document.getElementById("log");
  if (el) el.textContent += message + "\n";
}

window.cjxtIslandHost = {
  hostListen(el, event, handlerId) {
    const fn = (e) => {
      if (!api || !active) return;
      const payload = JSON.stringify({ type: e.type, clientX: e.clientX || 0, clientY: e.clientY || 0 });
      const flags = api.islandOnEvent(instanceId, handlerId, payload);
      if (flags & 1) e.preventDefault();
      if (flags & 2) e.stopPropagation();
    };
    el.addEventListener(event, fn);
    listeners.push({ el, event, fn });
  },
  hostLog(message) {
    log(message);
  },
};

function cleanupListeners() {
  for (const h of listeners.splice(0)) {
    h.el.removeEventListener(h.event, h.fn);
  }
}

async function loadApi() {
  if (!api) {
    const { load } = await import("./build/poc.mjs");
    api = await load();
    window.__islandApi = api;
  }
  return api;
}

async function initIsland(props) {
  rootEl = document.getElementById("island-root");
  if (!rootEl) throw new Error("missing #island-root");
  rootEl.replaceChildren();
  cleanupListeners();
  const a = await loadApi();
  active = true;
  a.islandInit(instanceId, props || "0");
}

function destroyIsland() {
  if (!active) return;
  active = false;
  cleanupListeners();
  if (api) api.islandDestroy(instanceId);
  if (rootEl) rootEl.replaceChildren();
}

window.__islandPoc = {
  init: initIsland,
  update: (props) => { if (api && active) api.islandUpdate(instanceId, props); },
  destroy: destroyIsland,
};

document.getElementById("update-btn").addEventListener("click", () => {
  if (api && active) api.islandUpdate(instanceId, "10");
});
document.getElementById("destroy-btn").addEventListener("click", () => {
  destroyIsland();
});
document.getElementById("reload-btn").addEventListener("click", async () => {
  destroyIsland();
  await initIsland("0");
});

await initIsland("0");
