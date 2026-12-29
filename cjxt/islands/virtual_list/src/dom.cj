package virtlist

// wasm 侧最小 DOM 绑定（虚拟列表内核用）。
@JS[global]
public foreign class Element {
    public mut prop className: String
    public mut prop textContent: String
    public mut prop innerHTML: String
    public mut prop scrollTop: Float64
    public func setAttribute(name: String, value: String): Unit
    public func appendChild(child: Element): Element
    public func focus(): Unit
}

@JS[global]
public foreign class Document {
    public func createElement(tag: String): Element
    public func querySelector(selector: String): Option<Element>
}

@JS[global, getter, name: "document"]
foreign func getDocument(): Document

@JS[global: "cjxtIslandHost"]
foreign func hostListen(instanceId: Int32, el: Element, event: String, handlerId: Int32): Unit

@JS[global: "cjxtIslandHost"]
foreign func hostAction(instanceId: Int32, name: String, paramsJson: String): Unit

@JS[global: "cjxtIslandHost"]
foreign func hostLog(message: String): Unit
