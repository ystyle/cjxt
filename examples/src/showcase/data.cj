// 数据组件演示：Table / Pagination / DatePicker / DateRangePicker / Tree / Cascader / Upload
package examples.showcase

import cjxt.*
import cjxt.components.*
import std.collection.{ArrayList, HashMap}

public func demoCollapse(st: ShowcaseState): Array<IComponent> {
    [
        demoSection("折叠面板", [
            Collapse([
                CollapseItem([Text([text("第一节的内容区域")])], "第一节", "1"),
                CollapseItem([Text([text("第二节的内容区域")])], "第二节", "2").disabled(true),
                CollapseItem([Text([text("第三节的内容区域")])], "第三节", "3"),
            ]).bind(st.collapseActive),
        ]),
        demoSection("手风琴模式（单开）", [
            Collapse([
                CollapseItem([Text([text("A 组内容")])], "组 A", "a"),
                CollapseItem([Text([text("B 组内容")])], "组 B", "b"),
                CollapseItem([Text([text("C 组内容")])], "组 C", "c"),
            ]).accordion(),
        ]),
    ]
}

public func propsCollapse(): IComponent {
    div([
        propRow("accordion", "false", "手风琴模式（单开）"),
        propRow("CollapseItem.title", "String", "面板标题"),
        propRow("Collapse.bind", "Signal<ArrayList<String>>", "激活项集合（外置可跨渲染持久化）"),
        propRow("CollapseItem.name", "String", "唯一标识"),
        propRow("CollapseItem.disabled", "false", "禁用面板"),
    ], attrs: Some(HashMap<String, String>([("class", cls("row"))])))
}

public func demoTable(st: ShowcaseState): Array<IComponent> {
    let d = st.tableData
    if (d.get().size == 0) {
        d.set(initTableData())
    }
    let table = Table<TableRow>()
        .data(d)
        .border()
        .stripe()
        .highlight()
        .height("300px")
        .rowKey({ r => r.name })
        .sortColumn(st.tableSortColumn)
        .sortOrder(st.tableSortOrder)
        .selectedRows(st.tableSelectedRows)
        .currentRow(st.tableCurrentRow)
        .add(TableColumn<TableRow>().colType(TableColumnType.Expand).width(48)
            .render({ r, i => div([
                text("订单详情： ${r.name} / ${r.address}"),
            ])}))
        .add(TableColumn<TableRow>().colType(TableColumnType.Selection).width(50))
        .add(TableColumn<TableRow>().colType(TableColumnType.Index).label("#").width(60))
        .add(TableColumn<TableRow>().accessor({ r => r.date }).label("Date").width(120).sortable())
        .add(TableColumn<TableRow>().accessor({ r => r.name }).label("Name").width(120).sortable())
        .add(TableColumn<TableRow>().accessor({ r => r.price }).label("Price").width(90).sortable())
        .add(TableColumn<TableRow>().accessor({ r => r.state }).label("State").width(120))
        .add(TableColumn<TableRow>().accessor({ r => r.city }).label("City").width(120))
        .add(TableColumn<TableRow>().accessor({ r => r.address }).label("Address").width(200).showOverflowTooltip())
    [
        demoSection("带边框 / 斑马纹 / 高亮当前行 / 排序 / 多选 / 展开", [
            div([table], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
        demoSection("空数据表格", [
            div([
                Table<TableRow>()
                    .data(Signal<ArrayList<TableRow>>(ArrayList<TableRow>()))
                    .add(TableColumn<TableRow>().accessor({ r => r.name }).label("Name").width(120))
                    .add(TableColumn<TableRow>().accessor({ r => r.city }).label("City").width(200)),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

public func demoPagination(st: ShowcaseState): Array<IComponent> {
    [
        demoSection("基础分页（prev / pager / next / total）", [
            div([
                Pagination()
                    .total(500)
                    .currentPage(st.paginationPage)
                    .pageSize(st.paginationSize)
                    .background(),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
        demoSection("完整布局（prev / pager / next / sizes / jumper / total）", [
            div([
                Pagination()
                    .total(1000)
                    .layout("prev, pager, next, sizes, jumper, total")
                    .pageSizes([10, 20, 50, 100])
                    .currentPage(st.paginationPage)
                    .pageSize(st.paginationSize)
                    .background(),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
        demoSection("小尺寸 + 单页隐藏", [
            div([
                Pagination()
                    .total(3)
                    .pageSizes([5, 10])
                    .currentPage(st.paginationPage)
                    .pageSize(st.paginationSize)
                    .small(),
                Pagination()
                    .total(3)
                    .currentPage(st.paginationPage)
                    .pageSize(st.paginationSize)
                    .hideOnSinglePage(),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
        demoSection("当前状态", [
            div([text("第 ${st.paginationPage.get()} 页，每页 ${st.paginationSize.get()} 条（共 1000 条）")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

public func demoDatePicker(st: ShowcaseState): Array<IComponent> {
    [
        demoSection("日期选择（DatePicker）", [
            div([
                DatePicker().bind(st.dateValue).clearable(),
                div([text("当前选择：${st.dateValue.get()}")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
        demoSection("区间选择（DateRangePicker）", [
            div([
                DateRangePicker()
                    .start(st.rangeStart)
                    .end(st.rangeEnd)
                    .clearable(),
                div([text("当前区间：${st.rangeStart.get()} ~ ${st.rangeEnd.get()}")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
        demoSection("禁用状态", [
            div([
                DatePicker().bind(st.dateValue).disabled(),
                DateRangePicker().start(st.rangeStart).end(st.rangeEnd).disabled(),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

public func demoTree(st: ShowcaseState): Array<IComponent> {
    // 组织架构
    let org = ArrayList<TreeNode>([
        TreeNode("产品部", ArrayList<TreeNode>([
            TreeNode("前端组", ArrayList<TreeNode>([
                TreeNode("框架组"),
                TreeNode("业务组"),
            ])),
            TreeNode("后端组"),
        ])),
        TreeNode("设计部", ArrayList<TreeNode>([
            TreeNode("UI 组"),
            TreeNode("交互组"),
        ])),
        TreeNode("市场部"),
    ])
    [
        demoSection("树形控件（Tree）", [
            div([
                Tree(org).expanded(st.treeExpanded).currentKey(st.treeCurrent).onNodeClick { path, label =>
                    st.treeNodeLabel.set(label)
                    PatchResult.ReRender
                },
            ], attrs: Some(HashMap<String, String>([("style", "width:100%")]))),
            div([text("当前选中：${st.treeNodeLabel.get()}")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([text("点 ▶ 展开/收起子节点；点标签选中高亮并回传路径与标签")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

public func demoCascader(st: ShowcaseState): Array<IComponent> {
    let regions = ArrayList<CascaderNode>([
        CascaderNode("浙江", "zj", ArrayList<CascaderNode>([
            CascaderNode("杭州", "hz", ArrayList<CascaderNode>([
                CascaderNode("西湖区", "xh"),
                CascaderNode("滨江区", "bj"),
            ])),
            CascaderNode("宁波", "nb"),
        ])),
        CascaderNode("江苏", "js", ArrayList<CascaderNode>([
            CascaderNode("南京", "nj"),
        ])),
    ])
    [
        demoSection("级联选择器（Cascader）", [
            div([
                Cascader(regions, st.cascaderSelected).onChange { sel =>
                    let labels = cascaderPathLabels(regions, sel)
                    var t = "未选择"
                    var i = 0
                    for (l in labels) { if (i == 0) { t = l } else { t = "${t}/${l}" }; i += 1 }
                    st.cascaderText.set(t)
                    PatchResult.ReRender
                },
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([
                text("自定义分隔符（>）"),
                Cascader(regions, st.cascaderSelected).separator(" > ").onChange { sel =>
                    let labels = cascaderPathLabels(regions, sel)
                    var t = "未选择"
                    var i = 0
                    for (l in labels) { if (i == 0) { t = l } else { t = "${t} > ${l}" }; i += 1 }
                    st.cascaderText.set(t)
                    PatchResult.ReRender
                },
                text("末级显示"),
                Cascader(regions, st.cascaderSelected).showAllLevels(false),
                text("可清除"),
                Cascader(regions, st.cascaderSelected).clearable(),
                text("禁用"),
                Cascader(regions, st.cascaderSelected).disabled(true),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([text("已选择：${st.cascaderText.get()}")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([text("点输入框开面板；点父节点展开下一列；点叶子选中并关闭")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

public func demoUpload(st: ShowcaseState): Array<IComponent> {
    [
        demoSection("上传（Upload）", [
            div([
                Upload().url("/_cjxt/uploads").files(st.uploadFiles),
            ], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([text("已上传 ${st.uploadFiles.get().size} 个文件")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([text("点上传区选文件 → 客户端 XHR 上传到 /_cjxt/uploads → 服务端存盘并回传 → 列表出现；点 × 删除")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

// ============ Props ============

public func propsTable(): IComponent {
    div([
        propRow("Table<T>.data(signal)", "Signal<ArrayList<T>>", "表格数据源（泛型行类型）"),
        propRow("Table<T>.add(TableColumn<T>)", "Chain", "添加列配置"),
        propRow("stripe / border / highlight", "false", "斑马纹 / 边框 / 高亮当前行"),
        propRow("height / maxHeight", "String", "表格高度 / 最大高度"),
        propRow("size", "Large | Default | Small", "表格尺寸"),
        propRow("showSummary", "false", "是否在表尾显示汇总行"),
        propRow("Table.sortColumn(signal)", "Signal<String>", "当前排序列，外置信号可持久化"),
        propRow("Table.sortOrder(signal)", "Signal<SortOrder>", "当前排序方向，外置信号可持久化"),
        propRow("Table.selectedRows(signal)", "Signal<ArrayList<T>>", "选中的行集合，外置信号可持久化"),
        propRow("Table.currentRow(signal)", "Signal<Option<T>>", "当前高亮行，外置信号可持久化"),
        propRow("Table.rowKey(fn)", "(T) -> String", "行唯一键（选择/当前行功能需提供）"),
        propRow("Table.onRowClick(fn)", "(T, Int64, ActionContext) -> PatchResult", "行点击回调"),
        propRow("Table.rowClassName(fn)", "(T, Int64) -> String", "自定义行 class 回调"),
        propRow("Table.rowStyle(fn)", "(T, Int64) -> String", "自定义行 style 回调"),
        propRow("Table.cellClassName(fn)", "(T, TableColumn<T>, Int64, Int64) -> String", "自定义单元格 class 回调"),
        propRow("Table.cellStyle(fn)", "(T, TableColumn<T>, Int64, Int64) -> String", "自定义单元格 style 回调"),
        propRow("Table.headerCellClassName(fn)", "(TableColumn<T>, Int64) -> String", "自定义表头 cell class 回调"),
        propRow("Table.headerRowStyle(fn)", "(Int64) -> String", "自定义表头行 style 回调"),
        propRow("Table.headerCellStyle(fn)", "(TableColumn<T>, Int64) -> String", "自定义表头 cell style 回调"),
        propRow("Table.headerRowClassName(fn)", "(Int64) -> String", "自定义表头行 class 回调"),
        propRow("TableColumn<T>.accessor", "(T) -> String", "列取值器（文本列 + 排序依据）"),
        propRow("TableColumn<T>.label", "String", "列标题"),
        propRow("TableColumn<T>.width / minWidth", "Int64", "列宽 / 最小列宽"),
        propRow("TableColumn<T>.fixed", "Left | Right", "固定列位置"),
        propRow("TableColumn<T>.sortable", "false", "该列是否可排序（需配 accessor）"),
        propRow("TableColumn<T>.align", "Left | Center | Right", "单元格对齐方式"),
        propRow("TableColumn<T>.colType", "Default | Selection | Index", "列类型：默认 / 多选 / 序号"),
        propRow("TableColumn<T>.showOverflowTooltip", "false", "内容溢出时显示 tooltip"),
        propRow("TableColumn<T>.formatter", "(String) -> String", "对 accessor 结果的格式化函数"),
        propRow("TableColumn<T>.render", "(T, Int64) -> IComponent", "自定义单元格渲染（优先于 accessor）"),
    ])
}

public func propsPagination(): IComponent {
    div([
        propRow("total", "Int64", "总条数"),
        propRow("pagerCount", "Int64", "页码按钮数量（奇数）"),
        propRow("layout", "String", "布局：prev,pager,next,total,sizes,jumper"),
        propRow("pageSizes", "Array<Int64>", "每页条数选项"),
        propRow("background / small", "Bool", "背景色 / 小尺寸"),
        propRow("disabled / hideOnSinglePage", "Bool", "禁用 / 单页时隐藏"),
        propRow("prevText / nextText", "String", "上/下一页文本"),
        propRow("currentPage / pageSize", "Signal<Int64>", "外置信号（跨渲染持久化）"),
        propRow("onCurrentChange / onSizeChange / onChange", "ActionHandler", "页码/条数/变更事件"),
    ])
}

public func propsDatePicker(): IComponent {
    div([
        propRow("bind(signal)", "Signal<String>", "值绑定（yyyy-MM-dd）"),
        propRow("placeholder", "String", "占位文本"),
        propRow("disabled", "Bool", "禁用状态"),
        propRow("clearable", "Bool", "可清除"),
        propRow("onChange", "ActionHandler", "选择变化事件"),
    ])
}

public func propsDateRangePicker(): IComponent {
    div([
        propRow("start / end", "Signal<String>", "起止值绑定"),
        propRow("startPlaceholder / endPlaceholder", "String", "起止占位文本"),
        propRow("disabled", "Bool", "禁用状态"),
        propRow("clearable", "Bool", "可清除"),
        propRow("onChange", "ActionHandler", "区间变化事件"),
    ])
}

public func propsTree(): IComponent {
    div([
        propRow("TreeNode(label, children, disabled)", "String·Array·Bool", "节点数据"),
        propRow("Tree.expanded", "Signal<HashMap<String, Bool>>", "展开状态外置"),
        propRow("Tree.currentKey", "Signal<String>", "选中节点外置"),
        propRow("onNodeClick(path, label)", "(String, String) -> Unit", "节点点击回调"),
    ])
}

public func propsCascader(): IComponent {
    div([
        propRow("CascaderNode(label, value, children)", "String·String·Array", "级联选项（children 可级联）"),
        propRow("Cascader(options, selected)", "Array·Signal<ArrayList<String>>", "选项 + 选中值外置"),
        propRow("placeholder", "String", "占位文本（默认 请选择）"),
        propRow("disabled", "Bool", "禁用状态"),
        propRow("clearable", "Bool", "可清除（选中后显示 ×）"),
        propRow("separator", "String", "路径分隔符（默认 ' / '）"),
        propRow("showAllLevels", "Bool", "显示全部层级（false 只显示末级）"),
        propRow("onChange", "(ArrayList<String>) -> Unit", "选择完成回调"),
    ])
}

public func propsUpload(): IComponent {
    div([
        propRow("url", "String", "上传端点（App.serveUpload 注册）"),
        propRow("files", "Signal<ArrayList<UploadFile>>", "文件列表外置信号"),
        propRow("onUploaded", "(UploadFile) -> Unit", "上传成功回调"),
    ])
}

// TreeV2 演示：1000 个节点，每 50 个带两个子节点。
func manyTreeV2Nodes(): ArrayList<TreeV2Node> {
    let out = ArrayList<TreeV2Node>()
    for (i in 0..1000) {
        if (i % 50 == 0) {
            out.add(TreeV2Node("v2-${i}", "虚拟节点 ${i}", children: ArrayList<TreeV2Node>([
                TreeV2Node("v2-${i}-0", "子节点 ${i}-0"),
                TreeV2Node("v2-${i}-1", "子节点 ${i}-1"),
            ])))
        } else {
            out.add(TreeV2Node("v2-${i}", "虚拟节点 ${i}"))
        }
    }
    out
}

public func demoTreeV2(st: ShowcaseState): Array<IComponent> {
    [
        demoSection("虚拟滚动（1000 节点，island 本地滚动）", [
            TreeV2(manyTreeV2Nodes())
                .height(300)
                .itemSize(26)
                .indent(16)
                .highlightCurrent()
                .expanded(st.treeV2Expanded)
                .currentKey(st.treeV2Current)
                .onNodeClick { id, label =>
                    st.treeV2Label.set(label)
                    PatchResult.ReRender
                },
            div([text("当前选中：${st.treeV2Label.get()}")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([text("默认 expandOnClickNode=true：点标签会选中并展开/收起；点图标只展开/收起")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

public func propsTreeV2(): IComponent {
    div([
        propRow("TreeV2Node(id, label, children, disabled)", "String·String·Array·Bool", "节点数据"),
        propRow("TreeV2.height(px)", "Int64（默认 200）", "虚拟列表高度"),
        propRow("TreeV2.itemSize(px)", "Int64（默认 26）", "行高"),
        propRow("TreeV2.indent(px)", "Int64（默认 16）", "每层缩进"),
        propRow("TreeV2.expandOnClickNode(bool)", "Bool（默认 true）", "点标签时展开/收起"),
        propRow("TreeV2.highlightCurrent()", "方法", "高亮当前节点"),
        propRow("TreeV2.defaultExpandedKeys(keys)", "ArrayList<String>", "初始展开节点"),
        propRow("TreeV2.expanded(signal)", "Signal<HashMap<String, Bool>>", "展开状态外置"),
        propRow("TreeV2.currentKey(signal)", "Signal<String>", "选中节点外置"),
        propRow("TreeV2.onNodeClick(id, label)", "(String, String) -> Unit", "节点点击回调"),
        propRow("依赖", "App.UseIslands()", "启用 island 虚拟滚动必须注册内置资产"),
    ])
}

func initTableV2Data(): ArrayList<TableRow> {
    let base = initTableData()
    let out = ArrayList<TableRow>()
    for (i in 0..250) {
        for (r in base) {
            out.add(TableRow(r.date, "${r.name} ${i}", r.state, r.city, r.address, r.price))
        }
    }
    out
}

public func demoTableV2(st: ShowcaseState): Array<IComponent> {
    if (st.tableV2Data.get().size == 0) { st.tableV2Data.set(initTableV2Data()) }
    let table = TableV2<TableRow>()
        .data(st.tableV2Data)
        .height(400)
        .rowHeight(44)
        .headerHeight(44)
        .border()
        .stripe()
        .rowKey({ r => r.name })
        .onRowClick({ r, i, ctx =>
            st.tableV2Clicked.set("${r.name} / ${r.date}")
            PatchResult.ReRender
        })
        .add(TableV2Column<TableRow>().key("date").title("Date").accessor({ r => r.date }).width(120))
        .add(TableV2Column<TableRow>().key("name").title("Name").accessor({ r => r.name }).width(120))
        .add(TableV2Column<TableRow>().key("price").title("Price").accessor({ r => r.price }).width(90).align(TableAlign.Right))
        .add(TableV2Column<TableRow>().key("state").title("State").accessor({ r => r.state }).width(120))
        .add(TableV2Column<TableRow>().key("city").title("City").accessor({ r => r.city }).flexGrow(1))
        .add(TableV2Column<TableRow>().key("address").title("Address").accessor({ r => r.address }).flexGrow(2))
    [
        demoSection("虚拟滚动（1000 行，island 本地滚动）", [
            div([table], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
            div([text("点击行：${st.tableV2Clicked.get()}")], attrs: Some(HashMap<String, String>([("class", cls("row"))]))),
        ]),
    ]
}

public func propsTableV2(): IComponent {
    div([
        propRow("TableV2Column<T>.key / title", "String", "列 key / 标题"),
        propRow("TableV2Column<T>.accessor", "(T) -> String", "列取值器"),
        propRow("TableV2Column<T>.formatter", "(String) -> String", "文本格式化"),
        propRow("TableV2Column<T>.width / flexGrow", "Int64", "固定列宽 / 自适应权重"),
        propRow("TableV2Column<T>.align", "Left | Center | Right", "对齐方式"),
        propRow("TableV2<T>.data(signal)", "Signal<ArrayList<T>>", "行数据"),
        propRow("TableV2<T>.add(TableV2Column<T>)", "Chain", "添加列"),
        propRow("TableV2.height(px) / rowHeight(px) / headerHeight(px)", "Int64（默认 400 / 50 / 50）", "高度 / 行高 / 表头高"),
        propRow("TableV2.width(px)", "Int64（默认 100%）", "表格宽度"),
        propRow("TableV2.rowKey(fn) / onRowClick(fn)", "回调", "行 key / 行点击"),
        propRow("TableV2.border() / stripe() / emptyText", "方法 / String", "边框 / 斑马纹 / 空态文本"),
        propRow("依赖", "App.UseIslands()", "启用 island 虚拟滚动必须注册内置资产"),
    ])
}
