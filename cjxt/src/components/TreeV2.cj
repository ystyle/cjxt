package cjxt.components

import cjxt.*
import std.collection.{HashMap, ArrayList}

// ============ TreeV2 树形控件（对照 Element Plus tree-v2） ============
//
// 数据驱动 + island 虚拟滚动：服务端只把展开后的可见节点扁平化后下发，
// 滚动/窗口/展开图标/选中在 wasm 内本地完成。
// 使用前应用需调用 `App.UseComponent().UseIslands()`。

public class TreeV2Node {
    public let id: String
    public let label: String
    public let children: ArrayList<TreeV2Node>
    public let disabled: Bool

    public init(id: String, label: String, children!: ArrayList<TreeV2Node> = ArrayList<TreeV2Node>(),
        disabled!: Bool = false) {
        this.id = id
        this.label = label
        this.children = children
        this.disabled = disabled
    }
}

public class TreeV2 <: Component {
    var _data: ArrayList<TreeV2Node>
    var _height: Int64 = 200
    var _itemSize: Int64 = 26
    var _indent: Int64 = 16
    var _expandOnClickNode: Bool = true
    var _highlightCurrent: Bool = false
    var _expanded: Signal<HashMap<String, Bool>> = Signal<HashMap<String, Bool>>(HashMap<String, Bool>())
    var _currentKey: Signal<String> = Signal<String>("")
    var _onNodeClick: Option<(String, String) -> Unit> = None

    public init(data: ArrayList<TreeV2Node>) {
        this._data = data
    }

    public func height(v: Int64): TreeV2 { this._height = v; this }
    public func itemSize(v: Int64): TreeV2 { this._itemSize = v; this }
    public func indent(v: Int64): TreeV2 { this._indent = v; this }
    public func expandOnClickNode(v: Bool): TreeV2 { this._expandOnClickNode = v; this }
    public func highlightCurrent(): TreeV2 { this._highlightCurrent = true; this }

    /// 初始展开的节点 id（EP tree-v2 的 defaultExpandedKeys）。
    public func defaultExpandedKeys(keys: ArrayList<String>): TreeV2 {
        let m = HashMap<String, Bool>()
        for (k in keys) { m[k] = true }
        this._expanded = Signal<HashMap<String, Bool>>(m)
        this
    }

    public func expanded(v: Signal<HashMap<String, Bool>>): TreeV2 { this._expanded = v; this }
    public func currentKey(v: Signal<String>): TreeV2 { this._currentKey = v; this }
    public func onNodeClick(h: (String, String) -> Unit): TreeV2 { this._onNodeClick = Some(h); this }

    public func render(): IComponent {
        let flat = ArrayList<FlatTreeV2Row>()
        flattenTreeV2(this._data, 0, this._expanded.get(), this._currentKey.get(), flat)
        let rows = ArrayList<VirtualRow>()
        for (f in flat) {
            rows.add(VirtualRow(f.id, f.label,
                selected: this._highlightCurrent && f.isCurrent,
                actionValue: f.label,
                expandable: f.expandable,
                expanded: f.expanded,
                indentPx: f.level * this._indent))
        }
        let rowSignal = Signal<ArrayList<VirtualRow>>(rows)
        let list = VirtualListIsland(rowSignal)
            .itemHeight(this._itemSize)
            .height(this._height)
            .buffer(3)
            .onSelect({ ctx =>
                let key = match (ctx.params.get("key")) { case Some(v) => v case None => "" }
                let label = match (ctx.params.get("actionValue")) { case Some(v) => v case None => "" }
                if (key != "") {
                    this._currentKey.set(key)
                    match (this._onNodeClick) {
                        case Some(cb) => cb(key, label)
                        case None => ()
                    }
                    if (this._expandOnClickNode) {
                        for (f in flat) {
                            if (f.id == key && f.expandable) {
                                this._expanded.set(treeToggle(this._expanded.get(), key))
                                break
                            }
                        }
                    }
                }
                PatchResult.ReRender
            })
            .onToggle({ ctx =>
                let key = match (ctx.params.get("key")) { case Some(v) => v case None => "" }
                if (key != "") { this._expanded.set(treeToggle(this._expanded.get(), key)) }
                PatchResult.ReRender
            })
        VNode("div", [list], attrs: Some(HashMap<String, String>([("class", "el-tree-v2")])))
    }
}

class FlatTreeV2Row {
    let id: String
    let label: String
    let level: Int64
    let expandable: Bool
    let expanded: Bool
    let isCurrent: Bool

    init(id: String, label: String, level: Int64, expandable: Bool, expanded: Bool, isCurrent: Bool) {
        this.id = id
        this.label = label
        this.level = level
        this.expandable = expandable
        this.expanded = expanded
        this.isCurrent = isCurrent
    }
}

func flattenTreeV2(nodes: ArrayList<TreeV2Node>, level: Int64, expanded: HashMap<String, Bool>,
    currentKey: String, out: ArrayList<FlatTreeV2Row>): Unit {
    for (node in nodes) {
        let exp = treeIsExpanded(expanded, node.id)
        let expandable = node.children.size > 0
        out.add(FlatTreeV2Row(node.id, node.label, level, expandable, exp, currentKey == node.id))
        if (expandable && exp) { flattenTreeV2(node.children, level + 1, expanded, currentKey, out) }
    }
}
