package cjxt.components

import cjxt.*
import std.collection.{HashMap, ArrayList}
import stdx.encoding.json.stream.{JsonWriter, JsonSerializable}

// 数据驱动的 island 虚拟列表：滚动/窗口/选中在 wasm 内完成，不逐帧走服务端。
// 与旧 VirtualList<T> 的区别：行是结构化数据（VirtualRow），不是任意 IComponent 渲染闭包。

public class VirtualCell <: JsonSerializable {
    public let text: String
    public let width: Int64
    public let flexGrow: Int64
    public let align: String
    public let className: String

    public init(text: String, width!: Int64 = 0, flexGrow!: Int64 = 0,
        align!: String = "left", className!: String = "") {
        this.text = text
        this.width = width
        this.flexGrow = flexGrow
        this.align = align
        this.className = className
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("text").writeValue(this.text)
        w.writeName("width").writeValue(this.width)
        w.writeName("flexGrow").writeValue(this.flexGrow)
        w.writeName("align").writeValue(this.align)
        w.writeName("className").writeValue(this.className)
        w.endObject()
    }
}

public class VirtualRow <: JsonSerializable {
    public let key: String
    public let text: String
    public let secondary: String
    public let indent: Int64
    public let disabled: Bool
    public let selected: Bool
    public let className: String
    public let actionValue: String
    public let expandable: Bool
    public let expanded: Bool
    public let indentPx: Int64
    public let cells: ArrayList<VirtualCell>
    public let paddingLeft: Int64

    public init(key: String, text: String, secondary!: String = "", indent!: Int64 = 0,
        disabled!: Bool = false, selected!: Bool = false, className!: String = "",
        actionValue!: String = "", expandable!: Bool = false, expanded!: Bool = false,
        indentPx!: Int64 = -1, cells!: ArrayList<VirtualCell> = ArrayList<VirtualCell>(),
        paddingLeft!: Int64 = -1) {
        this.key = key
        this.text = text
        this.secondary = secondary
        this.indent = indent
        this.disabled = disabled
        this.selected = selected
        this.className = className
        this.actionValue = actionValue
        this.expandable = expandable
        this.expanded = expanded
        this.indentPx = indentPx
        this.cells = cells
        this.paddingLeft = paddingLeft
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("key").writeValue(this.key)
        w.writeName("text").writeValue(this.text)
        w.writeName("secondary").writeValue(this.secondary)
        w.writeName("indent").writeValue(this.indent)
        w.writeName("disabled").writeValue(this.disabled)
        w.writeName("selected").writeValue(this.selected)
        w.writeName("className").writeValue(this.className)
        w.writeName("actionValue").writeValue(this.actionValue)
        w.writeName("expandable").writeValue(this.expandable)
        w.writeName("expanded").writeValue(this.expanded)
        w.writeName("indentPx").writeValue(this.indentPx)
        w.writeName("cells").writeValue(this.cells.toArray())
        w.writeName("paddingLeft").writeValue(this.paddingLeft)
        w.endObject()
    }
}

public class VirtualListProps <: JsonSerializable {
    public let items: Array<VirtualRow>
    public let itemHeight: Int64
    public let height: Int64
    public let buffer: Int64
    public let selectedKey: String

    public init(items: Array<VirtualRow>, itemHeight: Int64, height: Int64, buffer: Int64, selectedKey: String) {
        this.items = items
        this.itemHeight = itemHeight
        this.height = height
        this.buffer = buffer
        this.selectedKey = selectedKey
    }

    public func toJson(w: JsonWriter): Unit {
        w.startObject()
        w.writeName("items").writeValue(this.items)
        w.writeName("itemHeight").writeValue(this.itemHeight)
        w.writeName("height").writeValue(this.height)
        w.writeName("buffer").writeValue(this.buffer)
        w.writeName("selectedKey").writeValue(this.selectedKey)
        w.endObject()
    }
}

public class VirtualListIsland <: Component {
    var _items: Signal<ArrayList<VirtualRow>>
    var _itemHeight: Int64 = 28
    var _height: Int64 = 320
    var _buffer: Int64 = 3
    var _selectedKey: String = ""
    var _onSelect: Option<ActionHandler> = None
    var _onToggle: Option<ActionHandler> = None
    var _src: String = "/_cjxt/islands/virtual-list.js"

    public init(items: Signal<ArrayList<VirtualRow>>) {
        this._items = items
    }

    public func itemHeight(v: Int64): VirtualListIsland { this._itemHeight = v; this }
    public func height(v: Int64): VirtualListIsland { this._height = v; this }
    public func buffer(v: Int64): VirtualListIsland { this._buffer = v; this }
    public func selectedKey(v: String): VirtualListIsland { this._selectedKey = v; this }
    public func islandSrc(v: String): VirtualListIsland { this._src = v; this }
    public func onSelect(h: ActionHandler): VirtualListIsland { this._onSelect = Some(h); this }
    public func onToggle(h: ActionHandler): VirtualListIsland { this._onToggle = Some(h); this }

    public func render(): IComponent {
        let rows = this._items.get()
        let data = VirtualListProps(rows.toArray(), this._itemHeight, this._height, this._buffer, this._selectedKey)
        let props = HashMap<String, JsonSerializable>()
        props["data"] = data
        var node = IslandNode("VirtualList", props: props, src: this._src, fallback: Some(this.fallbackView(rows)))
        match (this._onSelect) {
            case Some(h) => node = node.on("select", h)
            case None => ()
        }
        match (this._onToggle) {
            case Some(h) => node = node.on("toggle", h)
            case None => ()
        }
        node
    }

    func fallbackView(rows: ArrayList<VirtualRow>): IComponent {
        let kids = ArrayList<IComponent>()
        let visible = if (this._itemHeight > 0) { (this._height + this._itemHeight - 1) / this._itemHeight } else { 1 }
        var count = rows.size
        let limit = visible + 2
        if (count > limit) { count = limit }
        for (i in 0..count) {
            let r = rows[i]
            var cls = "cjxt-vlist-row"
            if (r.className != "") { cls = cls + " " + r.className }
            if (r.disabled) { cls = cls + " is-disabled" }
            if (r.selected) { cls = cls + " is-selected" }
            let pad = if (r.paddingLeft >= 0) { r.paddingLeft } else {
                let indentPx = if (r.indentPx >= 0) { r.indentPx } else { r.indent * 16 }
                10 + indentPx
            }
            let style = "height:${this._itemHeight}px;padding-left:${pad}px"
            if (r.cells.size > 0) {
                let cellKids = ArrayList<IComponent>()
                for (c in r.cells) {
                    let cw = if (c.width > 0) { "flex:0 0 ${c.width}px;width:${c.width}px;" } else {
                        let g = if (c.flexGrow > 0) { c.flexGrow } else { 1 }
                        "flex:${g} 1 0;min-width:0;"
                    }
                    let cs = "${cw}text-align:${c.align};padding:0 12px;box-sizing:border-box;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;"
                    cellKids.add(span([text(c.text)], attrs: Some(HashMap<String, String>([("class", "cjxt-vlist-cell"), ("style", cs)]))))
                }
                kids.add(div(cellKids.toArray(), attrs: Some(HashMap<String, String>([("class", cls), ("style", style)]))))
            } else {
                let prefix = if (r.expandable) { if (r.expanded) { "▾ " } else { "▸ " } } else { "  " }
                kids.add(div([text(prefix + r.text)], attrs: Some(HashMap<String, String>([("class", cls), ("style", style)]))))
            }
        }
        let wrapStyle = "height:${this._height}px;overflow-y:auto"
        div(kids.toArray(), attrs: Some(HashMap<String, String>([("class", "cjxt-vlist"), ("style", wrapStyle)])))
    }
}
