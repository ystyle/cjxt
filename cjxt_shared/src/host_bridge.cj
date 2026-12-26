package cjxt_shared

import stdx.encoding.json.JsonValue

// 宿主能力桥：把「调用宿主/插件服务」与「订阅/推送宿主事件」抽象出来。
// 具体适配器（cj-tauri 命令/事件、cordis JSON-RPC）留在各宿主，cjxt 只认这个契约。
// 载荷统一用 stdx.encoding.json.JsonValue；宿主若用自己的 JSON 类型，在适配器边界转换。
public interface HostBridge {
    // 同步请求/应答：service.method（或宿主命令名）
    func invoke(service: String, method: String, args: Array<JsonValue>): JsonValue
    // 订阅宿主事件；返回订阅 id，用于精确退订
    func subscribe(event: String, handler: (JsonValue) -> Unit): String
    func unsubscribe(subId: String): Unit
    // 宿主 → 客户端推送（cj-tauri / cordis 都具备；无下行宿主在适配器内降级）
    func push(event: String, payload: JsonValue): Unit
}
