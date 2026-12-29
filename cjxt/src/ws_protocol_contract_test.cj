package cjxt

import std.collection.HashMap
import std.io.ByteBuffer
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.stream.{JsonWriter, JsonSerializable}

// 出站 WS 帧的线上契约：kind 与字段名是前端（cangjie-ui.js）依赖的稳定接口。
// 这里锁住消息序列化形状；入站解析/错误帧由 ws_error_test / inline_transport_test 覆盖。
func wsContractJson<T>(msg: T): String where T <: JsonSerializable {
    let buf = ByteBuffer()
    let w = JsonWriter(buf)
    w.writeValue(msg)
    w.flush()
    buf.flush()
    String.fromUtf8(buf.bytes())
}

@Test
public class WsProtocolContractTest {
    @TestCase
    public func testConnectedMsgCarriesSessionId(): Unit {
        let json = wsContractJson(ConnectedMsg(sessionId: "sid-1"))
        @Expect(json.contains("\"kind\":\"connected\""), true)
        @Expect(json.contains("\"sessionId\":\"sid-1\""), true)
    }

    @TestCase
    public func testConnectedMsgOmitsEmptySessionId(): Unit {
        let json = wsContractJson(ConnectedMsg())
        @Expect(json.contains("\"kind\":\"connected\""), true)
        @Expect(json.contains("sessionId"), false)
    }

    @TestCase
    public func testErrorFrameShape(): Unit {
        let json = wsContractJson(ErrorMsg("bad_action", "missing name"))
        @Expect(json.contains("\"kind\":\"error\""), true)
        @Expect(json.contains("\"code\":\"bad_action\""), true)
        @Expect(json.contains("\"message\":\"missing name\""), true)
    }

    @TestCase
    public func testPatchAndPushFrameShape(): Unit {
        let patches = [PatchEntryMsg("replace", "children/0", text("ok"))]
        let patch = wsContractJson(PatchMsg(patches))
        @Expect(patch.contains("\"kind\":\"patch\""), true)
        @Expect(patch.contains("\"patches\":["), true)
        @Expect(patch.contains("\"op\":\"replace\""), true)
        @Expect(patch.contains("\"path\":\"children/0\""), true)
        @Expect(patch.contains("\"value\":{"), true)
        let push = wsContractJson(PushMsg(patches))
        @Expect(push.contains("\"kind\":\"push\""), true)
        @Expect(push.contains("\"patches\":["), true)
    }

    @TestCase
    public func testFullTreeAndTitleFrames(): Unit {
        let full = wsContractJson(FullTreeMsg(div([text("root")]), path: "children/1"))
        @Expect(full.contains("\"kind\":\"fullTree\""), true)
        @Expect(full.contains("\"tree\":"), true)
        @Expect(full.contains("\"path\":\"children/1\""), true)
        let title = wsContractJson(TitleMsg("标题"))
        @Expect(title.contains("\"kind\":\"title\""), true)
        @Expect(title.contains("\"title\":\"标题\""), true)
    }

    @TestCase
    public func testDenyAndAuthFrames(): Unit {
        let deny = wsContractJson(DenyMsg("forbidden", path: "/admin"))
        @Expect(deny.contains("\"kind\":\"deny\""), true)
        @Expect(deny.contains("\"reason\":\"forbidden\""), true)
        @Expect(deny.contains("\"path\":\"/admin\""), true)
        let denyNoPath = wsContractJson(DenyMsg("forbidden"))
        @Expect(denyNoPath.contains("\"path\""), false)
        let auth = wsContractJson(AuthMsg("tok-1"))
        @Expect(auth.contains("\"kind\":\"auth\""), true)
        @Expect(auth.contains("\"token\":\"tok-1\""), true)
    }

    @TestCase
    public func testCallFrameShape(): Unit {
        let call = wsContractJson(CallMsg(42, "orders.search", argsJson: "[\"牛奶\",1]"))
        @Expect(call.contains("\"type\":\"call\""), true)
        @Expect(call.contains("\"id\":42"), true)
        @Expect(call.contains("\"method\":\"orders.search\""), true)
        @Expect(call.contains("\"args\":[\"牛奶\",1]"), true)
    }

    @TestCase
    public func testResultFrameShape(): Unit {
        let ok = wsContractJson(ResultMsg.success(42, "{\"count\":3}"))
        @Expect(ok.contains("\"kind\":\"result\""), true)
        @Expect(ok.contains("\"id\":42"), true)
        @Expect(ok.contains("\"ok\":true"), true)
        @Expect(ok.contains("\"value\":{\"count\":3}"), true)
        let fail = wsContractJson(ResultMsg.failure(7, "forbidden", "no access"))
        @Expect(fail.contains("\"ok\":false"), true)
        @Expect(fail.contains("\"error\":{\"code\":\"forbidden\",\"message\":\"no access\"}"), true)
        @Expect(fail.contains("\"value\""), false)
    }
}
