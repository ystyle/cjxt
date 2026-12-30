// 图表组件演示：由独立库 cjxt-charts 提供（不内置在 cjxt 核心包）
package examples.showcase

import cjxt.*
import cjxt_charts.*
import std.collection.{ArrayList, HashMap}

public func demoChart(st: ShowcaseState): Array<IComponent> {
    let line = ChartOption()
    line.title = "月度销售趋势（cjxt-charts）"
    line.animation = true
    line.xAxis = AxisOption.category(["1月", "2月", "3月", "4月", "5月", "6月"])
    line.add(SeriesOption.line("销量", [120.0, 200.0, 150.0, 180.0, 240.0, 210.0]))
    line.add(SeriesOption.bar("利润", [40.0, 70.0, 55.0, 80.0, 95.0, 88.0]))
    let pie = ChartOption()
    pie.title = "渠道占比（cjxt-charts）"
    pie.animation = true
    pie.add(SeriesOption.pie([
        ChartDataPoint("线上", 45.0),
        ChartDataPoint("门店", 30.0),
        ChartDataPoint("分销", 25.0)
    ]))
    let scatter = ChartOption()
    scatter.title = "评分分布（cjxt-charts）"
    scatter.animation = true
    scatter.xAxis = AxisOption.category(["A", "B", "C", "D", "E", "F"])
    scatter.add(SeriesOption.scatter("评分", [72.0, 85.0, 63.0, 91.0, 78.0, 88.0]))
    [
        demoSection("图表库 cjxt-charts：折线图 + 柱状图", [
            div([Chart(line).height(320)], attrs: Some(HashMap<String, String>([("style", "width:100%;")]))),
        ]),
        demoSection("饼图（暗色主题）", [
            div([Chart(pie).height(260).theme("dark")], attrs: Some(HashMap<String, String>([("style", "width:100%;")]))),
        ]),
        demoSection("散点图", [
            div([Chart(scatter).height(260)], attrs: Some(HashMap<String, String>([("style", "width:100%;")]))),
        ]),
    ]
}

public func propsChart(): IComponent {
    div([
        propRow("ChartOption", "ChartOption", "图表配置（折线/柱状/饼图/散点）"),
        propRow("Chart", "Component", "图表组件，支持 height/width/theme/onPointClick"),
        propRow("SeriesOption", "line/bar/pie/scatter", "数据系列"),
        propRow("maxPoints", "Int64", "大数据 LTTB 降采样阈值"),
        propRow("chunkSize", "Int64", "大数据分块加载大小"),
    ], attrs: Some(HashMap<String, String>([("class", cls("row"))])))
}
