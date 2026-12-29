package cjxt.components

import cjxt.*
import std.collection.{HashMap, ArrayList}

// ============ TableV2 虚拟表格（对照 Element Plus table-v2） ============
//
// 数据驱动 + island 虚拟滚动：表头由服务端渲染，行数据转成 VirtualRow（cells）交给
// VirtualListIsland，滚动/窗口/行点击在 wasm 内本地完成。
// 使用前应用需调用 `App.UseComponent().UseIslands()`。
//
// 能力边界：当前支持文本列（accessor/formatter）、列宽/自适应、对齐、行点击；
// 固定列、展开行、排序、自定义单元格 render 暂未实现。

public class TableV2Column<T> {
    var _key: String = ""
    var _title: String = ""
    var _width: Int64 = 0
    var _flexGrow: Int64 = 0
    var _align: TableAlign = TableAlign.Left
    var _accessor: Option<(T) -> String> = None
    var _formatter: Option<(String) -> String> = None
    var _className: String = ""

    public init() {}

    public func key(v: String): TableV2Column<T> { this._key = v; this }
    public func title(v: String): TableV2Column<T> { this._title = v; this }
    public func width(v: Int64): TableV2Column<T> { this._width = v; this }
    public func flexGrow(v: Int64): TableV2Column<T> { this._flexGrow = v; this }
    public func align(v: TableAlign): TableV2Column<T> { this._align = v; this }
    public func accessor(fn: (T) -> String): TableV2Column<T> { this._accessor = Some(fn); this }
    public func formatter(fn: (String) -> String): TableV2Column<T> { this._formatter = Some(fn); this }
    public func className(v: String): TableV2Column<T> { this._className = v; this }
}

public class TableV2<T> <: Component {
    var _data: Signal<ArrayList<T>>
    var _columns: ArrayList<TableV2Column<T>>
    var _height: Int64 = 400
    var _width: Int64 = 0
    var _rowHeight: Int64 = 50
    var _headerHeight: Int64 = 50
    var _rowKey: Option<(T) -> String> = None
    var _onRowClick: Option<(T, Int64, ActionContext) -> PatchResult> = None
    var _emptyText: String = "No Data"
    var _border: Bool = false
    var _stripe: Bool = false

    public init() {
        this._data = Signal<ArrayList<T>>(ArrayList<T>())
        this._columns = ArrayList<TableV2Column<T>>()
    }

    public func data(signal: Signal<ArrayList<T>>): TableV2<T> { this._data = signal; this }
    public func add(col: TableV2Column<T>): TableV2<T> { this._columns.add(col); this }
    public func height(v: Int64): TableV2<T> { this._height = v; this }
    public func width(v: Int64): TableV2<T> { this._width = v; this }
    public func rowHeight(v: Int64): TableV2<T> { this._rowHeight = v; this }
    public func headerHeight(v: Int64): TableV2<T> { this._headerHeight = v; this }
    public func rowKey(fn: (T) -> String): TableV2<T> { this._rowKey = Some(fn); this }
    public func onRowClick(fn: (T, Int64, ActionContext) -> PatchResult): TableV2<T> { this._onRowClick = Some(fn); this }
    public func emptyText(v: String): TableV2<T> { this._emptyText = v; this }
    public func border(): TableV2<T> { this._border = true; this }
    public func stripe(): TableV2<T> { this._stripe = true; this }

    func colFlexStyle(c: TableV2Column<T>): String {
        if (c._width > 0) {
            "flex:0 0 ${c._width}px;width:${c._width}px;"
        } else {
            let g = if (c._flexGrow > 0) { c._flexGrow } else { 1 }
            "flex:${g} 1 0;min-width:0;"
        }
    }

    func rowKeyOf(row: T): String {
        match (this._rowKey) {
            case Some(fn) => fn(row)
            case None => ""
        }
    }

    public func render(): IComponent {
        var rootCls = "el-table-v2"
        if (this._border) { rootCls = "${rootCls} el-table-v2--border" }
        if (this._stripe) { rootCls = "${rootCls} el-table-v2--striped" }
        let widthCss = if (this._width > 0) { "width:${this._width}px;" } else { "width:100%;" }
        let rootStyle = "height:${this._height}px;${widthCss}"

        let children = ArrayList<IComponent>()
        let headerCells = ArrayList<IComponent>()
        for (c in this._columns) {
            let style = "${this.colFlexStyle(c)}text-align:${c._align.asClass()};"
            headerCells.add(div([text(c._title)], attrs: Some(HashMap<String, String>([("class", "el-table-v2__header-cell"), ("style", style)]))))
        }
        let headerRow = div(headerCells.toArray(), attrs: Some(HashMap<String, String>([
            ("class", "el-table-v2__header-row"), ("style", "height:${this._headerHeight}px"),
        ])))
        children.add(headerRow)

        let data = this._data.get()
        let bodyHeight = if (this._height > this._headerHeight) { this._height - this._headerHeight } else { 1 }
        if (data.size == 0) {
            children.add(div([text(this._emptyText)], attrs: Some(HashMap<String, String>([
                ("class", "el-table-v2__empty"), ("style", "height:${bodyHeight}px;display:flex;align-items:center;justify-content:center"),
            ]))))
        } else {
            let rows = ArrayList<VirtualRow>()
            let keys = ArrayList<String>()
            for (i in 0..data.size) {
                let row = data[i]
                let rawKey = this.rowKeyOf(row)
                let key = if (rawKey != "") { rawKey } else { i.toString() }
                let cells = ArrayList<VirtualCell>()
                for (c in this._columns) {
                    let raw = match (c._accessor) { case Some(fn) => fn(row); case None => "" }
                    let textVal = match (c._formatter) { case Some(fn) => fn(raw); case None => raw }
                    cells.add(VirtualCell(textVal, width: c._width, flexGrow: c._flexGrow,
                        align: c._align.asClass(), className: c._className))
                }
                var rowCls = "el-table-v2__row"
                if (this._stripe && i % 2 == 1) { rowCls = "${rowCls} is-striped" }
                rows.add(VirtualRow(key, "", cells: cells, className: rowCls, paddingLeft: 0))
                keys.add(key)
            }
            let rowSignal = Signal<ArrayList<VirtualRow>>(rows)
            let list = VirtualListIsland(rowSignal)
                .itemHeight(this._rowHeight)
                .height(bodyHeight)
                .buffer(3)
                .onSelect({ ctx =>
                    let key = match (ctx.params.get("key")) { case Some(v) => v case None => "" }
                    let idx = findIndex(keys, key)
                    if (idx >= 0) {
                        match (this._onRowClick) {
                            case Some(fn) =>
                                let _ = fn(data[idx], idx, ctx)
                            case None => ()
                        }
                    }
                    PatchResult.ReRender
                })
            children.add(div([list], attrs: Some(HashMap<String, String>([("class", "el-table-v2__body")]))))
        }
        VNode("div", children.toArray(), attrs: Some(HashMap<String, String>([("class", rootCls), ("style", rootStyle)])))
    }
}
