// cjxt ↔ cj-tauri 协议适配
//
// 本包只做一件事：**把 cjxt 挂到 cj-tauri 的 IPC 上**。cj-tauri 的宿主桥在页面注入
// `window.__CJ_TAURI__`（`invoke` / `listen` / `emit`），本包把这条通路接到 cjxt 的
// 会话与渲染上。cjxt 侧只提供协议无关的能力（喂一条页面消息、取走待发帧），
// cj-tauri 侧的协议细节（命令名、事件名、参数形状）全部在这里组装。
//
// **本包不是应用入口**：cj-tauri 的 `TauriApp.run()` 负责启动宿主线程与事件循环，
// 应用只需注册命令（见 `CjxtCommand`）再调 `run`。
//
// ## 与 cjui 承载的关键差别
//
// cjui 在 Linux 上每条桥消息都新起一个进程，会话状态必须另建常驻进程保存（见
// `cjxt_cjui` 的 UDS 方案），且宿主应答有 16384 固定缓冲、超出静默截断（故要分片）。
//
// cj-tauri 的仓颉代码**与 WebView 同进程**、命令执行在 worker 线程、事件经宿主桥
// 回投。因此这里**不需要常驻进程、不需要本地套接字、也不需要分片**：直接持有 `App`
// 的会话即可，一整批帧一次发完。
//
// ## 两个方向
//
//   页面 → 仓颉：前端 `invoke(CJXT_COMMAND, {sid, frame})`，经 cj-tauri 派发到本包
//   仓颉 → 页面：命令处理完后用 `ipc.emit(CJXT_EVENT, ...)` 把帧推回页面
//
// 推送这一步正是 cjui 上做不到的那件事（其 Linux shim 没有下行注入）。cj-tauri 的
// `IpcContext.emit` 走宿主桥的「加锁队列 + 仅 UI 线程执行」，因此**无用户操作的更新
// 也能主动送达**。
package cjxt_cjtauri

import cjxt.*
import std.collection.{ArrayList, HashMap}
import std.sync.Mutex
import stdx.encoding.json.*
import cjTauri.*

/// 前端调用的命令名。所有交互都打到这一个命令上，帧语义由 cjxt 定义。
public let CJXT_COMMAND = "cjxt"

/// 仓颉 → 页面推送帧时用的事件名。前端 `listen` 它即可。
///
/// 事件载荷是**一条**帧（不是一批）：cj-tauri 的事件通道没有固定缓冲，
/// 且 `emitLatest` 的合并语义会让"批"失去意义。
public let CJXT_EVENT = "cjxt:frame"

/// 会话 id 在载荷里的字段名，供前端与宿主两侧对齐。
public let FIELD_SID = "sid"
/// 页面消息在载荷里的字段名。
public let FIELD_FRAME = "frame"

/// 绑定一个 cjxt 应用，使前端可以驱动它。
///
/// 之所以要一个对象而不是纯函数：cjxt 的会话状态（sid → session）必须跨多次 invoke
/// 存活，而 cj-tauri 的命令处理器接口本身无状态，状态得挂在实例上。
///
/// 线程说明：命令处理发生在 worker 线程，可能并发到达，因此内部用 `Mutex` 串行化
/// 对 cjxt 会话的访问。
public class CjxtBridge {
    private let app: App
    private let lock = Mutex()

    public init(app: App) {
        this.app = app
    }

    /// 跑一轮 cjxt 往返：喂入页面一帧，取回会话 id 与待发帧。
    ///
    /// 返回 `(sid, frames)`；`sid` 为空表示 cjxt 未能分配会话（如帧非法）。
    public func roundTrip(sid: String, frame: String): (String, Array<String>) {
        this.lock.lock()
        try {
            let r = this.app.detachedRoundTrip(sid, frame)
            return (r[0], r[1])
        } finally {
            this.lock.unlock()
        }
    }
}

/// cj-tauri 的 `CommandHandler` 实现：把前端 invoke 转成 cjxt 往返，并把待发帧推回。
public class CjxtCommand <: CommandHandler {
    private let bridge: CjxtBridge

    public init(bridge: CjxtBridge) {
        this.bridge = bridge
    }

    public func handle(cmd: String, args: JsonObject, ipc: IpcContext): JsonValue {
        let sid = stringField(args, FIELD_SID)
        let frame = stringField(args, FIELD_FRAME)
        if (frame == "") {
            throw CommandException("cjxt: missing ${FIELD_FRAME}")
        }

        let (newSid, frames) = this.bridge.roundTrip(sid, frame)

        // 主动推送：逐帧经宿主桥下发。这是 cjui 承载上无法做到的一步。
        for (f in frames) {
            ipc.emit(CJXT_EVENT, encodeFrame(newSid, f))
        }

        // 同步应答里只回会话 id：帧已走上行推送，避免同一批帧既推又回导致页面重复处理。
        let ack = JsonObject()
        ack.put(FIELD_SID, JsonString(newSid))
        ack.put("frames", JsonInt(frames.size))
        ack
    }
}

/// 一次推送载荷：`{"sid": "...", "frame": "<cjxt 帧>"}`。
///
/// 帧本身是 JSON 文本，这里作为**字符串值**承载（与 cjui 承载一致），
/// 页面侧解析一次即可，不依赖是否对嵌套对象做特殊处理。
func encodeFrame(sid: String, frame: String): JsonValue {
    let obj = JsonObject()
    obj.put(FIELD_SID, JsonString(sid))
    obj.put(FIELD_FRAME, JsonString(frame))
    obj
}

/// 从 JsonObject 取字符串字段；缺失或类型不符返回空串。
func stringField(args: JsonObject, name: String): String {
    match (args.get(name)) {
        case Some(v) =>
            match (v.kind()) {
                case JsonKind.JsString => v.asString().getValue()
                case _ => ""
            }
        case None => ""
    }
}

// ── 页面 ──────────────────────────────────────────────────────────────

/// 页面 CSP。与 cjui 承载同源：样式/脚本全部内联，交互走宿主桥、不发网络请求。
let PAGE_CSP = "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; font-src data:; base-uri 'none'; frame-ancestors 'none'"

/// 生成页面：cjxt 的自包含壳（内联 CSS/JS + 首屏整树）+ cj-tauri 的引导脚本。
///
/// 用 `selfContainedPage` 让**首屏整树内联**进 HTML，首屏不依赖与宿主的往返：
/// 桥一旦没就绪（`__CJ_TAURI__` 未注入、能力清单没放行命令），页面仍是完整的，
/// 而不是全白且无任何报错。
public func cjtauriPage(app: App): String {
    // 引导脚本：把 window.__CJ_TAURI__ 接成 cjxt 前端的 HostTransport。
    // 协议要点（全部只在这里出现）：
    //   出站 invoke(CJXT_COMMAND, {sid, frame})
    //   入站 listen(CJXT_EVENT, payload)  ← cjui 承载上不存在的那条下行通道
    let bootstrap = """
        (function () {
          var T = window.__CJ_TAURI__;
          if (!T) {
            console.error('cjxt: window.__CJ_TAURI__ missing — page renders but nothing is interactive');
            return;
          }
          var sid = '';

          var transport = new HostTransport(null, {
            send: function (text) {
              T.invoke('${CJXT_COMMAND}', { sid: sid, frame: text })
                .then(function (r) { if (r && r.sid) sid = r.sid; })
                .catch(function (e) { console.error('cjxt invoke failed:', e && e.message); });
            }
          });

          var ui = new CangjieUI(
            document.getElementById('app'), '', window.__CJXT_INITIAL_TREE__ || null, transport);
          transport.ui = ui;
          ui.transport = transport;

          T.listen('${CJXT_EVENT}', function (payload) {
            try {
              if (payload && payload.sid) sid = payload.sid;
              if (payload && payload.frame) ui.receive(payload.frame);
            } catch (e) { console.error('cjxt frame error:', e && e.message); }
          });

          T.invoke('${CJXT_COMMAND}', {
            sid: '', frame: JSON.stringify({ type: 'connect', sessionId: '', token: '' })
          }).then(function (r) { if (r && r.sid) sid = r.sid; })
            .catch(function (e) { console.error('cjxt connect failed:', e && e.message); });
        })();
        """

    match (app.selfContainedPage("/", bootstrap, csp: PAGE_CSP)) {
        case Some(h) => h
        case None => app.selfContainedShell(bootstrap, csp: PAGE_CSP)
    }
}
