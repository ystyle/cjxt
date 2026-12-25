package island

// cjxt island 最小 PoC：用 cjcj v0.0.7 的 wasm32-js 目标写一个本地交互 Counter。
//
// v0.0.7 实测约束（见 docs/v1-design.md 与 cjcj #956/#957/#958）：
// - @JS foreign interface 作参数会触发 CHIR 崩溃（#957）→ DOM 绑定只用 foreign class；
// - -O2 会剥离返回 String 的 @JSExport（#956）→ 导出函数统一返回 Int32，不返回 String；
// - 函数类型参数不支持 → 事件监听注册在 JS 薄桥，由它调用导出函数 bump()。

@JS[global]
public foreign class Element {
    public mut prop id: String
    public mut prop className: String
    public mut prop textContent: String
    public func setAttribute(name: String, value: String): Unit
    public func appendChild(child: Element): Element
}

@JS[global]
public foreign class Document {
    public func createElement(tag: String): Element
    // 注：cjcj v0.0.7 对返回 Option<foreign class> 的 foreign 方法会触发 sema 错，
    // 这里直接返回 Element（页面保证 #app 存在）。
    public func getElementById(id: String): Element
}

@JS[global, getter, name: "document"]
foreign func getDocument(): Document

// 宿主注入的薄桥：counter 状态变化时把动作送出 island（页面里可转发到 /action）
@JS[global: "cjxtIslandHost"]
foreign func emitAction(name: String, value: Int32): Unit

var count: Int32 = 0
var countEl: Option<Element> = None

@JSExport
public func mount(rootId: String): Int32 {
    let root = getDocument().getElementById(rootId)
    let title = getDocument().createElement("p")
    title.textContent = "Cangjie wasm island (cjcj 0.0.7)"
    let button = getDocument().createElement("button")
    button.id = "inc"
    button.textContent = "+1"
    let value = getDocument().createElement("span")
    value.id = "count"
    value.textContent = "0"
    let _ = root.appendChild(title)
    let _ = root.appendChild(button)
    let _ = root.appendChild(value)
    count = 0
    countEl = Some(value)
    1
}

@JSExport
public func bump(): Int32 {
    count += 1
    match (countEl) {
        case Some(el) => el.textContent = count.toString()
        case None => ()
    }
    emitAction("counter/bump", count)
    count
}

@JSExport
public func reset(): Int32 {
    count = 0
    match (countEl) {
        case Some(el) => el.textContent = "0"
        case None => ()
    }
    emitAction("counter/reset", 0)
    0
}
