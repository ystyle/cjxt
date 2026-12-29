// Phase 2 island host bridge:
// - owns wasm loading / island lifecycle
// - translates DOM listener registration into handlerId callbacks
// - owns the single cjxt WS connection: call/result frames + timeout/cancel
// No VNode patch logic here; island owns its container DOM.

let api = null;
const instanceId = 1;
const listeners = [];
let active = false;
let rootEl = null;

let ws = null;
let wsReady = false;
let sessionId = "";
const pendingCalls = new Map(); // requestId -> { timer }

window.cjxtIslandConfig = window.cjxtIslandConfig || { callTimeoutMs: 3000 };

function log(message) {
  const el = document.getElementById("log");
  if (el) el.textContent += message + "\n";
}

function setStatus(text) {
  const el = document.getElementById("ws-status");
  if (el) el.textContent = text;
}

function deliverResult(requestId, ok, payloadJson) {
  if (api && active) {
    api.islandOnCallResult(instanceId, requestId, ok, payloadJson);
  }
}

function deliverError(requestId, code, message) {
  deliverResult(requestId, false, JSON.stringify({ code, message }));
}

function handleResult(msg) {
  const pending = pendingCalls.get(msg.id);
  if (!pending) return; // timeout/cancel 后的迟到结果：忽略
  clearTimeout(pending.timer);
  pendingCalls.delete(msg.id);
  if (msg.ok) {
    deliverResult(msg.id, true, JSON.stringify(msg.value));
  } else {
    const err = msg.error || { code: "error", message: "unknown error" };
    deliverResult(msg.id, false, JSON.stringify(err));
  }
}

function connectWs() {
  const proto = location.protocol === "https:" ? "wss:" : "ws:";
  ws = new WebSocket(proto + "//" + location.host + "/ws");
  ws.onopen = () => {
    ws.send(JSON.stringify({ type: "connect", sessionId: "", token: "" }));
  };
  ws.onmessage = (e) => {
    let msg;
    try { msg = JSON.parse(e.data); } catch (err) { return; }
    if (msg.kind === "connected") {
      wsReady = true;
      sessionId = msg.sessionId || "";
      setStatus("ws connected sid=" + sessionId);
      log("connected sid=" + sessionId);
    } else if (msg.kind === "result") {
      handleResult(msg);
    } else if (msg.kind === "error") {
      log("server error: " + msg.code + " " + msg.message);
    }
  };
  ws.onclose = () => {
    wsReady = false;
    setStatus("ws closed, reconnecting...");
    for (const [id, pending] of pendingCalls) {
      clearTimeout(pending.timer);
      deliverError(id, "connection_lost", "connection lost");
    }
    pendingCalls.clear();
    setTimeout(connectWs, 3000);
  };
}

window.cjxtIslandHost = {
  hostListen(instanceIdArg, el, event, handlerId) {
    const fn = (e) => {
      if (!api || !active) return;
      if (instanceIdArg !== instanceId) return;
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
  hostCall(instanceIdArg, requestId, method, argsJson) {
    if (instanceIdArg !== instanceId) return;
    if (!wsReady || !ws || ws.readyState !== WebSocket.OPEN) {
      setTimeout(() => deliverError(requestId, "disconnected", "websocket not connected"), 0);
      return;
    }
    let args;
    try {
      args = JSON.parse(argsJson || "[]");
    } catch (err) {
      setTimeout(() => deliverError(requestId, "bad_args", "invalid args json"), 0);
      return;
    }
    const timeoutMs = window.cjxtIslandConfig.callTimeoutMs || 3000;
    const timer = setTimeout(() => {
      if (!pendingCalls.has(requestId)) return;
      pendingCalls.delete(requestId);
      if (ws && ws.readyState === WebSocket.OPEN) {
        ws.send(JSON.stringify({ type: "cancel", id: requestId }));
      }
      deliverError(requestId, "timeout", "call timeout after " + timeoutMs + "ms");
    }, timeoutMs);
    pendingCalls.set(requestId, { timer });
    ws.send(JSON.stringify({ type: "call", id: requestId, method, args }));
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
  a.islandInit(instanceId, "island-root", props || "0");
}

function destroyIsland() {
  if (!active) return;
  active = false;
  cleanupListeners();
  for (const [id, pending] of pendingCalls) {
    clearTimeout(pending.timer);
    if (ws && ws.readyState === WebSocket.OPEN) {
      ws.send(JSON.stringify({ type: "cancel", id }));
    }
  }
  pendingCalls.clear();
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

connectWs();
await initIsland("0");
