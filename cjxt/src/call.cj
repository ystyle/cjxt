package cjxt

import std.collection.{ArrayList, HashMap}
import std.io.ByteBuffer
import stdx.encoding.json.{JsonArray, JsonBool, JsonFloat, JsonInt, JsonObject, JsonString, JsonValue}
import stdx.encoding.json.stream.{JsonSerializable, JsonWriter}

/// 客户端可调用方法抛出的可预期错误：code 原样进入 result.error.code。
/// 其它异常统一归一为 internal_error，不把堆栈/内部消息泄漏给客户端。
public class CallException <: Exception {
    public let code: String

    public init(code: String, message: String) {
        super(message)
        this.code = code
    }
}

/// 进行中的调用槽：settled 由取消者或完成者之一原子抢占，保证同一个 id 只回一条结果。
public class CallFlag {
    public var cancelled: Bool = false
    public var settled: Bool = false

    public init() {}
}

/// 调用参数（已解析的 JSON 数组）。索引越界或类型不符抛 bad_args。
public class CallArgs {
    let items: Array<JsonValue>

    public init(items: Array<JsonValue>) {
        this.items = items
    }

    public func size(): Int64 {
        this.items.size
    }

    func item(index: Int64): JsonValue {
        if (index < 0 || index >= this.items.size) {
            throw CallException("bad_args", "missing argument #${index}")
        }
        this.items[index]
    }

    public func str(index: Int64): String {
        match (this.item(index)) {
            case v: JsonString => v.getValue()
            case _ => throw CallException("bad_args", "argument #${index} must be a string")
        }
    }

    public func int(index: Int64): Int64 {
        match (this.item(index)) {
            case v: JsonInt => v.getValue()
            case _ => throw CallException("bad_args", "argument #${index} must be an integer")
        }
    }

    public func float(index: Int64): Float64 {
        match (this.item(index)) {
            case v: JsonFloat => v.getValue()
            case v: JsonInt => Float64(v.getValue())
            case _ => throw CallException("bad_args", "argument #${index} must be a number")
        }
    }

    public func bool(index: Int64): Bool {
        match (this.item(index)) {
            case v: JsonBool => v.getValue()
            case _ => throw CallException("bad_args", "argument #${index} must be a boolean")
        }
    }
}

/// 解析后的调用请求。
public struct CallRequest {
    public let id: Int64
    public let method: String
    public let args: Array<JsonValue>

    public init(id: Int64, method: String, args: Array<JsonValue>) {
        this.id = id
        this.method = method
        this.args = args
    }
}

/// 解析入站 call 帧；结构不合法返回 None（调用方回协议错误帧）。
public func parseCallRequest(raw: String): Option<CallRequest> {
    let parsed = try { JsonValue.fromStr(raw) } catch (e: Exception) { return None }
    let obj = match (parsed) {
        case o: JsonObject => o
        case _ => return None
    }
    let id = match (obj.get("id")) {
        case Some(v) => match (v) {
            case ji: JsonInt => ji.getValue()
            case _ => return None
        }
        case None => return None
    }
    let method = match (obj.get("method")) {
        case Some(v) => match (v) {
            case js: JsonString => js.getValue()
            case _ => return None
        }
        case None => return None
    }
    if (method == "") { return None }
    let args = match (obj.get("args")) {
        case Some(v) => match (v) {
            case a: JsonArray =>
                let out = ArrayList<JsonValue>()
                for (i in 0..a.size()) {
                    match (a.get(i)) {
                        case Some(x) => out.add(x)
                        case None => ()
                    }
                }
                out.toArray()
            case _ => return None
        }
        case None => Array<JsonValue>()
    }
    Some(CallRequest(id, method, args))
}

/// 解析入站 cancel 帧的 id。
public func parseCancelId(raw: String): Option<Int64> {
    let parsed = try { JsonValue.fromStr(raw) } catch (e: Exception) { return None }
    match (parsed) {
        case o: JsonObject => match (o.get("id")) {
            case Some(v) => match (v) {
                case ji: JsonInt => Some(ji.getValue())
                case _ => None
            }
            case None => None
        }
        case _ => None
    }
}

/// 把 JsonSerializable 返回值编码为 JSON 文本（供 @ClientCallable 宏生成的注册代码调用）。
public func callEncodeJson<T>(value: T): String where T <: JsonSerializable {
    let buf = ByteBuffer()
    let w = JsonWriter(buf)
    w.writeValue(value)
    w.flush()
    buf.flush()
    String.fromUtf8(buf.bytes())
}

/// 一次调用的结果（ok 时 valueJson 是 JSON 值文本；失败时带错误码/消息）。
public struct CallOutcome {
    public let ok: Bool
    public let valueJson: String
    public let errorCode: String
    public let errorMessage: String

    public init(ok: Bool, valueJson: String, errorCode: String, errorMessage: String) {
        this.ok = ok
        this.valueJson = valueJson
        this.errorCode = errorCode
        this.errorMessage = errorMessage
    }

    public static func success(valueJson: String): CallOutcome {
        CallOutcome(true, valueJson, "", "")
    }

    public static func failure(code: String, message: String): CallOutcome {
        CallOutcome(false, "null", code, message)
    }
}

/// 服务端可调用方法注册表。方法名全局唯一；@ClientCallable 在启动期注册。
public class CallRegistry {
    let handlers = HashMap<String, CallHandler>()
    private static var inst: Option<CallRegistry> = None

    public static func global(): CallRegistry {
        match (inst) {
            case Some(r) => r
            case None =>
                let r = CallRegistry()
                inst = Some(r)
                r
        }
    }

    /// 注册客户端可调用方法。重名直接报错（启动期暴露，而不是运行期被覆盖）。
    public func register(method: String, handler: CallHandler): Unit {
        if (this.handlers.contains(method)) {
            throw Exception("duplicate @ClientCallable method: " + method)
        }
        this.handlers.add(method, handler)
    }

    public func has(method: String): Bool {
        this.handlers.contains(method)
    }

    public func size(): Int64 {
        this.handlers.size
    }

    public func methodNames(): Array<String> {
        let names = ArrayList<String>()
        for ((k, _) in this.handlers) {
            names.add(k)
        }
        names.toArray()
    }

    /// 测试隔离用：清空全部注册。
    public func reset(): Unit {
        this.handlers.clear()
    }

    /// 执行一次调用；不抛异常，错误归一成 CallOutcome。
    public func dispatch(ctx: ActionContext, method: String, args: CallArgs): CallOutcome {
        match (this.handlers.get(method)) {
            case None => CallOutcome.failure("unknown_method", "unknown callable method: " + method)
            case Some(handler) =>
                try {
                    CallOutcome.success(handler(ctx, args))
                } catch (e: CallException) {
                    CallOutcome.failure(e.code, e.message)
                } catch (e: Exception) {
                    println("cjxt call ERROR method=" + method + " " + e.toString())
                    CallOutcome.failure("internal_error", "internal error")
                }
        }
    }
}

public type CallHandler = (ActionContext, CallArgs) -> String

/// 把 CallOutcome 包装成出站 result 帧。
public func callOutcomeMsg(id: Int64, outcome: CallOutcome): ResultMsg {
    if (outcome.ok) {
        ResultMsg.success(id, outcome.valueJson)
    } else {
        ResultMsg.failure(id, outcome.errorCode, outcome.errorMessage)
    }
}
