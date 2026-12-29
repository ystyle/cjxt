package poc

// cjxt_dom 最小子集：仅声明 island 需要的 DOM 成员。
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
    public func querySelector(selector: String): Option<Element>
}

@JS[global, getter, name: "document"]
foreign func getDocument(): Document

// JS island host 提供的最小事件/日志桥（不跨 FFI 传函数类型）。
@JS[global: "cjxtIslandHost"]
foreign func hostListen(instanceId: Int32, el: Element, event: String, handlerId: Int32): Unit

@JS[global: "cjxtIslandHost"]
foreign func hostLog(message: String): Unit

// Phase 2：经 JS host 把 call 帧送到 WS；结果由 host 回调导出的 islandOnCallResult。
@JS[global: "cjxtIslandHost"]
foreign func hostCall(instanceId: Int32, requestId: Int32, method: String, argsJson: String): Unit
