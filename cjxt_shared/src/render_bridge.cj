package cjxt_shared

import std.collection.ArrayList

// 渲染捕获（线程局部）：Component 在渲染作用域开始/结束时由组件基类直接调用，
// 不再需要 cjxt 根包装回调——这样脱离服务端测试组件也能正确登记归属。
public class RenderBridge {
    static let captureTL = ThreadLocal<ArrayList<Component>>()
    static let captureSidTL = ThreadLocal<String>()

    public static func beginCapture(sid: String): Unit {
        captureTL.set(ArrayList<Component>())
        captureSidTL.set(sid)
    }

    public static func endCapture(): ArrayList<Component> {
        let list = match (captureTL.get()) {
            case Some(l) => l
            case None => ArrayList<Component>()
        }
        captureTL.set(ArrayList<Component>())
        captureSidTL.set("")
        list
    }

    public static func registerRendered(c: Component): Unit {
        let sid = match (captureSidTL.get()) {
            case Some(v) => v
            case None => ""
        }
        c.setOwnerSid(sid)
        match (captureTL.get()) {
            case Some(l) => l.add(c)
            case None => ()
        }
    }
}
