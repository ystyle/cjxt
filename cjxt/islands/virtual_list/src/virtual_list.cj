package virtlist

import std.collection.ArrayList
import std.convert.*
import std.io.ByteBuffer
import stdx.encoding.json.{JsonArray, JsonBool, JsonInt, JsonObject, JsonString, JsonValue}
import stdx.encoding.json.stream.JsonWriter

// 虚拟列表 island：固定行高，滚动/窗口/选中都在本地完成，不产生 WS 往返。

class Cell {
    let text: String
    let width: Int64
    let flexGrow: Int64
    let align: String
    let className: String

    init(text: String, width: Int64, flexGrow: Int64, align: String, className: String) {
        this.text = text
        this.width = width
        this.flexGrow = flexGrow
        this.align = align
        this.className = className
    }
}

class Row {
    let key: String
    let text: String
    let secondary: String
    let indent: Int64
    let disabled: Bool
    let selected: Bool
    let className: String
    let actionValue: String
    let expandable: Bool
    let expanded: Bool
    let indentPx: Int64
    let cells: ArrayList<Cell>
    let paddingLeft: Int64

    init(key: String, text: String, secondary: String, indent: Int64, disabled: Bool,
        selected: Bool, className: String, actionValue: String, expandable: Bool, expanded: Bool, indentPx: Int64,
        cells: ArrayList<Cell>, paddingLeft: Int64) {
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
}

var activeInstance: Int32 = 0
var viewportEl: Option<Element> = None
var rows: ArrayList<Row> = ArrayList<Row>()
var selectedIndex: Int64 = -1
var selectedKey: String = ""
var lastSelectedKey: String = ""
var lastPropsJson: String = ""
var itemHeight: Int64 = 28
var containerHeight: Int64 = 320
var buffer: Int64 = 3
var scrollTop: Int64 = 0
var rendering: Bool = false

func jsonString(o: JsonObject, field: String): String {
    match (o.get(field)) {
        case Some(v) => match (v) {
            case s: JsonString => s.getValue()
            case _ => ""
        }
        case None => ""
    }
}

func jsonInt(o: JsonObject, field: String, fallback: Int64): Int64 {
    match (o.get(field)) {
        case Some(v) => match (v) {
            case n: JsonInt => n.getValue()
            case _ => fallback
        }
        case None => fallback
    }
}

func jsonBool(o: JsonObject, field: String, fallback: Bool): Bool {
    match (o.get(field)) {
        case Some(v) => match (v) {
            case b: JsonBool => b.getValue()
            case _ => fallback
        }
        case None => fallback
    }
}

func parseRow(v: JsonValue): Option<Row> {
    match (v) {
        case o: JsonObject =>
            let key = jsonString(o, "key")
            let text = jsonString(o, "text")
            let secondary = jsonString(o, "secondary")
            let indent = jsonInt(o, "indent", 0)
            let disabled = jsonBool(o, "disabled", false)
            let selected = jsonBool(o, "selected", false)
            let className = jsonString(o, "className")
            let actionValue = jsonString(o, "actionValue")
            let expandable = jsonBool(o, "expandable", false)
            let expanded = jsonBool(o, "expanded", false)
            let indentPx = jsonInt(o, "indentPx", -1)
            let cells = parseCells(o)
            let paddingLeft = jsonInt(o, "paddingLeft", -1)
            Some(Row(key, text, secondary, indent, disabled, selected, className, actionValue, expandable, expanded, indentPx, cells, paddingLeft))
        case _ => None
    }
}

func parseCells(o: JsonObject): ArrayList<Cell> {
    let out = ArrayList<Cell>()
    match (o.get("cells")) {
        case Some(v) => match (v) {
            case arr: JsonArray =>
                for (i in 0..arr.size()) {
                    match (arr.get(i)) {
                        case Some(item) => match (item) {
                            case c: JsonObject =>
                                out.add(Cell(jsonString(c, "text"), jsonInt(c, "width", 0),
                                    jsonInt(c, "flexGrow", 0), jsonString(c, "align"), jsonString(c, "className")))
                            case _ => ()
                        }
                        case None => ()
                    }
                }
            case _ => ()
        }
        case None => ()
    }
    out
}

func parseProps(propsJson: String): Option<(ArrayList<Row>, Int64, Int64, Int64, String)> {
    let jv = try { JsonValue.fromStr(propsJson) } catch (_: Exception) { return None }
    let root = match (jv) {
        case o: JsonObject => o
        case _ => return None
    }
    let data = match (root.get("data")) {
        case Some(v) => match (v) {
            case o: JsonObject => o
            case _ => return None
        }
        case None => return None
    }
    let ih = jsonInt(data, "itemHeight", 28)
    let h = jsonInt(data, "height", 320)
    let buf = jsonInt(data, "buffer", 3)
    let sk = jsonString(data, "selectedKey")
    let out = ArrayList<Row>()
    match (data.get("items")) {
        case Some(v) => match (v) {
            case arr: JsonArray =>
                for (i in 0..arr.size()) {
                    match (arr.get(i)) {
                        case Some(item) => match (parseRow(item)) {
                            case Some(r) => out.add(r)
                            case None => ()
                        }
                        case None => ()
                    }
                }
            case _ => ()
        }
        case None => ()
    }
    Some((out, ih, h, buf, sk))
}

func findSelected(rows: ArrayList<Row>, key: String): Int64 {
    if (key != "") {
        for (i in 0..rows.size) {
            if (rows[i].key == key) { return i }
        }
        return -1
    }
    for (i in 0..rows.size) {
        if (rows[i].selected) { return i }
    }
    -1
}

func containsKey(rows: ArrayList<Row>, key: String): Bool {
    for (r in rows) {
        if (r.key == key) { return true }
    }
    false
}

func visibleCount(): Int64 {
    if (itemHeight <= 0) { return 1 }
    (containerHeight + itemHeight - 1) / itemHeight
}

func renderView(): Unit {
    let view = match (viewportEl) {
        case Some(v) => v
        case None => return
    }
    rendering = true
    view.innerHTML = ""
    let total = rows.size
    let visible = visibleCount()
    let buf = if (buffer < 0) { 0 } else { buffer }
    var start = scrollTop / itemHeight - buf
    if (start < 0) { start = 0 }
    var end = start + visible + buf * 2
    if (end > total) { end = total }
    if (start > total) { start = total }
    if (start > 0) {
        let top = getDocument().createElement("div")
        top.className = "cjxt-vlist-spacer"
        top.setAttribute("style", "height:" + (start * itemHeight).toString() + "px")
        let _ = view.appendChild(top)
    }
    for (i in start..end) {
        let r = rows[i]
        let row = getDocument().createElement("div")
        var cls = "cjxt-vlist-row"
        if (r.className != "") { cls = cls + " " + r.className }
        if (r.disabled) { cls = cls + " is-disabled" }
        if (r.selected || i == selectedIndex) { cls = cls + " is-selected" }
        row.className = cls
        row.setAttribute("data-index", i.toString())
        row.setAttribute("data-key", r.key)
        let pad = if (r.paddingLeft >= 0) { r.paddingLeft } else {
            let indentPx = if (r.indentPx >= 0) { r.indentPx } else { r.indent * 16 }
            10 + indentPx
        }
        row.setAttribute("style", "height:" + itemHeight.toString() + "px;padding-left:" + pad.toString() + "px")
        if (r.cells.size > 0) {
            for (c in r.cells) {
                let cell = getDocument().createElement("span")
                var ccls = "cjxt-vlist-cell"
                if (c.className != "") { ccls = ccls + " " + c.className }
                cell.className = ccls
                let grow = if (c.flexGrow > 0) { c.flexGrow } else { 1 }
                let widthCss = if (c.width > 0) { "flex:0 0 " + c.width.toString() + "px;width:" + c.width.toString() + "px;" } else { "flex:" + grow.toString() + " 1 0;min-width:0;" }
                let align = if (c.align != "") { c.align } else { "left" }
                cell.setAttribute("style", widthCss + "text-align:" + align + ";padding:0 12px;box-sizing:border-box;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;")
                cell.textContent = c.text
                let _ = row.appendChild(cell)
            }
        } else {
            let toggle = getDocument().createElement("span")
            toggle.className = "cjxt-vlist-toggle"
            if (r.expandable) {
                toggle.textContent = if (r.expanded) { "▾" } else { "▸" }
                toggle.setAttribute("data-action", "toggle")
            } else {
                toggle.textContent = ""
            }
            let _ = row.appendChild(toggle)
            let label = getDocument().createElement("span")
            label.className = "cjxt-vlist-label"
            label.textContent = r.text
            let _ = row.appendChild(label)
            if (r.secondary != "") {
                let sec = getDocument().createElement("span")
                sec.className = "cjxt-vlist-secondary"
                sec.textContent = r.secondary
                let _ = row.appendChild(sec)
            }
        }
        let _ = view.appendChild(row)
    }
    if (end < total) {
        let bottom = getDocument().createElement("div")
        bottom.className = "cjxt-vlist-spacer"
        bottom.setAttribute("style", "height:" + ((total - end) * itemHeight).toString() + "px")
        let _ = view.appendChild(bottom)
    }
    view.scrollTop = Float64(scrollTop)
    rendering = false
}

func emitAction(action: String, index: Int64): Unit {
    if (index < 0 || index >= rows.size) { return }
    let r = rows[index]
    if (r.disabled) { return }
    let buf = ByteBuffer()
    let w = JsonWriter(buf)
    w.startObject()
    w.writeName("key").writeValue(r.key)
    w.writeName("index").writeValue(index.toString())
    w.writeName("actionValue").writeValue(if (r.actionValue != "") { r.actionValue } else { r.key })
    w.endObject()
    w.flush()
    buf.flush()
    hostAction(activeInstance, action, String.fromUtf8(buf.bytes()))
}

func emitSelect(index: Int64): Unit {
    if (index < 0 || index >= rows.size) { return }
    if (rows[index].disabled) { return }
    selectedIndex = index
    emitAction("select", index)
    renderView()
}

@JSExport
public func islandInit(instanceId: Int32, containerId: String, propsJson: String): Unit {
    activeInstance = instanceId
    lastPropsJson = propsJson
    match (parseProps(propsJson)) {
        case Some((rs, ih, h, buf, sk)) =>
            rows = rs
            itemHeight = if (ih > 0) { ih } else { 28 }
            containerHeight = if (h > 0) { h } else { 320 }
            buffer = buf
            selectedKey = sk
            lastSelectedKey = sk
            selectedIndex = findSelected(rows, sk)
        case None =>
            rows = ArrayList<Row>()
            selectedIndex = -1
    }
    let root = match (getDocument().querySelector("#" + containerId)) {
        case Some(el) => el
        case None => return
    }
    root.innerHTML = ""
    let view = getDocument().createElement("div")
    view.className = "cjxt-vlist"
    view.setAttribute("tabindex", "0")
    view.setAttribute("style", "height:" + containerHeight.toString() + "px")
    let _ = root.appendChild(view)
    viewportEl = Some(view)
    scrollTop = 0
    hostListen(activeInstance, view, "scroll", 1)
    hostListen(activeInstance, view, "click", 2)
    hostListen(activeInstance, view, "keydown", 3)
    renderView()
    hostLog("virtualList init id=" + instanceId.toString() + " rows=" + rows.size.toString())
}

@JSExport
public func islandUpdate(instanceId: Int32, propsJson: String): Unit {
    if (instanceId != activeInstance) { return }
    if (propsJson == lastPropsJson) { return }
    lastPropsJson = propsJson
    match (parseProps(propsJson)) {
        case Some((rs, ih, h, buf, sk)) =>
            // 同一列表内的展开/折叠/选中/移动应保留滚动位置；只有列表整体换了一套
            // （首行 key 在旧列表里存在、却在新列表里消失，例如切换演示组件）才回到顶部。
            let oldFirst = if (rows.size > 0) { rows[0].key } else { "" }
            let newFirst = if (rs.size > 0) { rs[0].key } else { "" }
            let resetScroll = (rows.size == 0 && rs.size > 0) ||
                (rows.size > 0 && rs.size > 0 && newFirst != oldFirst && !containsKey(rs, oldFirst))
            rows = rs
            itemHeight = if (ih > 0) { ih } else { 28 }
            containerHeight = if (h > 0) { h } else { 320 }
            buffer = buf
            if (resetScroll) { scrollTop = 0 }
            if (sk != lastSelectedKey) {
                lastSelectedKey = sk
                selectedKey = sk
                selectedIndex = findSelected(rows, sk)
            }
        case None => ()
    }
    match (viewportEl) {
        case Some(v) => v.setAttribute("style", "height:" + containerHeight.toString() + "px")
        case None => ()
    }
    renderView()
}

@JSExport
public func islandOnEvent(instanceId: Int32, handlerId: Int32, payloadJson: String): Int32 {
    if (instanceId != activeInstance) { return 0 }
    if (handlerId == 1) {
        if (!rendering) {
            let raw = parsePayloadString(payloadJson, "scrollTop")
            var st: Int64 = 0
            if (raw != "") {
                match (Int64.tryParse(raw)) {
                    case Some(n) => st = n
                    case None => st = 0
                }
            }
            if (st != scrollTop) {
                scrollTop = st
                renderView()
            }
        }
    } else if (handlerId == 2) {
        let idx = parsePayloadIndex(payloadJson)
        if (idx >= 0 && idx < rows.size) {
            if (!rows[idx].disabled) {
                match (viewportEl) { case Some(v) => v.focus() case None => () }
                let action = parsePayloadString(payloadJson, "action")
                if (action == "toggle" && rows[idx].expandable) {
                    emitAction("toggle", idx)
                } else {
                    emitSelect(idx)
                }
            }
        }
    } else if (handlerId == 3) {
        let key = parsePayloadString(payloadJson, "key")
        if (rows.size > 0) {
            if (key == "ArrowDown") {
                var next = selectedIndex + 1
                while (next < rows.size && rows[next].disabled) { next += 1 }
                if (next < rows.size) { emitSelect(next) }
            } else if (key == "ArrowUp") {
                var prev = selectedIndex - 1
                if (prev < 0) { prev = 0 }
                while (prev >= 0 && rows[prev].disabled) { prev -= 1 }
                if (prev >= 0) { emitSelect(prev) }
            } else if (key == "Enter") {
                if (selectedIndex >= 0) { emitSelect(selectedIndex) }
            } else if (key == "ArrowRight") {
                if (selectedIndex >= 0 && selectedIndex < rows.size && rows[selectedIndex].expandable && !rows[selectedIndex].expanded) {
                    emitAction("toggle", selectedIndex)
                }
            } else if (key == "ArrowLeft") {
                if (selectedIndex >= 0 && selectedIndex < rows.size && rows[selectedIndex].expandable && rows[selectedIndex].expanded) {
                    emitAction("toggle", selectedIndex)
                }
            }
        }
    }
    0
}

func parsePayloadString(payloadJson: String, field: String): String {
    let jv = try { JsonValue.fromStr(payloadJson) } catch (_: Exception) { return "" }
    match (jv) {
        case o: JsonObject =>
            match (o.get(field)) {
                case Some(v) => match (v) {
                    case s: JsonString => s.getValue()
                    case _ => ""
                }
                case None => ""
            }
        case _ => ""
    }
}

func parsePayloadIndex(payloadJson: String): Int64 {
    let raw = parsePayloadString(payloadJson, "index")
    if (raw == "") { return -1 }
    match (Int64.tryParse(raw)) {
        case Some(n) => n
        case None => -1
    }
}

@JSExport
public func islandDestroy(instanceId: Int32): Unit {
    if (instanceId != activeInstance) { return }
    viewportEl = None
    rows = ArrayList<Row>()
    activeInstance = 0
    hostLog("virtualList destroy id=" + instanceId.toString())
}
