// 图表示例页：由独立库 cjxt-charts 提供（不内置在 cjxt 核心包）
package examples

import cjxt.*
import cjxt.macros.*
import cjxt.components.*
import cjxt_charts.*
import examples.showcase.cls
import std.collection.{ArrayList, HashMap}

let chartPicked = Signal<String>("点击数据点查看详情")

func chartCard(title: String, chart: IComponent): IComponent {
    let style = "background:#fff;border:1px solid #ebeef5;border-radius:8px;padding:16px;margin:16px 0;box-shadow:0 1px 4px rgba(0,0,0,.04);"
    div([h2([text(title)]), chart], attrs: Some(HashMap<String, String>([("style", style)])))
}

func lineBarOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "月度销售趋势"
    opt.animation = true
    opt.xAxis = AxisOption.category(["1月", "2月", "3月", "4月", "5月", "6月"])
    opt.add(SeriesOption.line("销量", [120.0, 200.0, 150.0, 180.0, 240.0, 210.0]))
    opt.add(SeriesOption.bar("利润", [40.0, 70.0, 55.0, 80.0, 95.0, 88.0]))
    opt
}

func pieOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "渠道占比"
    opt.animation = true
    opt.add(SeriesOption.pie([
        ChartDataPoint("线上", 45.0),
        ChartDataPoint("门店", 30.0),
        ChartDataPoint("分销", 25.0)
    ]))
    opt
}

func scatterOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "评分分布"
    opt.animation = true
    opt.xAxis = AxisOption.category(["A", "B", "C", "D", "E", "F"])
    opt.add(SeriesOption.scatter("评分", [72.0, 85.0, 63.0, 91.0, 78.0, 88.0]))
    opt
}

func bigDataOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "大数据折线（1000 点，分块加载）"
    opt.animation = true
    opt.chunkSize = 250
    opt.maxPoints = 2000
    let cats = ArrayList<String>()
    let vals = ArrayList<Float64>()
    for (i in 0..1000) {
        cats.add(i.toString())
        vals.add(50.0 + Float64((i * 37) % 100))
    }
    opt.xAxis = AxisOption.category(cats.toArray())
    opt.add(SeriesOption.line("采样值", vals.toArray()))
    opt
}

func stackedBarOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "季度成本构成（堆叠柱状图）"
    opt.animation = true
    opt.xAxis = AxisOption.category(["Q1", "Q2", "Q3", "Q4"])
    let a = SeriesOption.bar("人力", [30.0, 40.0, 35.0, 50.0])
    a.stack = "cost"
    let b = SeriesOption.bar("云资源", [20.0, 25.0, 30.0, 28.0])
    b.stack = "cost"
    let c = SeriesOption.bar("市场", [15.0, 18.0, 22.0, 20.0])
    c.stack = "cost"
    opt.add(a)
    opt.add(b)
    opt.add(c)
    opt
}

func percentStackedOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "渠道占比（百分比堆叠柱状图）"
    opt.animation = true
    opt.percentStack = true
    opt.xAxis = AxisOption.category(["Q1", "Q2", "Q3", "Q4"])
    let a = SeriesOption.bar("线上", [45.0, 50.0, 55.0, 60.0])
    a.stack = "share"
    let b = SeriesOption.bar("门店", [35.0, 30.0, 28.0, 25.0])
    b.stack = "share"
    let c = SeriesOption.bar("分销", [20.0, 20.0, 17.0, 15.0])
    c.stack = "share"
    opt.add(a)
    opt.add(b)
    opt.add(c)
    opt
}

func comboOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "组合图（柱 + 线 + 点，双轴）"
    opt.animation = true
    opt.xAxis = AxisOption.category(["1月", "2月", "3月", "4月", "5月", "6月"])
    opt.yAxis2 = Some(AxisOption.value())
    opt.add(SeriesOption.bar("收入(万)", [120.0, 200.0, 150.0, 180.0, 240.0, 210.0]))
    let rate = SeriesOption.line("转化率(%)", [12.0, 15.0, 13.0, 16.0, 18.0, 17.0])
    rate.yAxisIndex = 1
    opt.add(rate)
    let pts = SeriesOption.scatter("目标(%)", [14.0, 14.0, 14.0, 17.0, 17.0, 17.0])
    pts.yAxisIndex = 1
    opt.add(pts)
    opt
}

func horizontalBarOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "部门人数（条形图）"
    opt.animation = true
    opt.xAxis = AxisOption.value()
    opt.yAxis = AxisOption.category(["研发", "产品", "运营", "销售"])
    opt.add(SeriesOption.bar("人数", [48.0, 12.0, 20.0, 35.0]))
    opt
}

func radarOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "能力雷达图"
    opt.animation = true
    let radar = RadarOption()
    radar.indicators.add(RadarIndicator("攻击", 100.0))
    radar.indicators.add(RadarIndicator("防御", 100.0))
    radar.indicators.add(RadarIndicator("速度", 100.0))
    radar.indicators.add(RadarIndicator("生命", 100.0))
    radar.indicators.add(RadarIndicator("暴击", 100.0))
    opt.radar = Some(radar)
    opt.add(SeriesOption.radar("角色A", [80.0, 60.0, 90.0, 70.0, 75.0]))
    opt.add(SeriesOption.radar("角色B", [65.0, 85.0, 70.0, 90.0, 60.0]))
    opt
}

func boxplotOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "延迟分布（箱线图）"
    opt.animation = true
    opt.xAxis = AxisOption.category(["读", "写", "删"])
    opt.add(SeriesOption.boxplot("延迟", [
        [12.0, 18.0, 25.0, 34.0, 60.0],
        [20.0, 28.0, 38.0, 52.0, 90.0],
        [8.0, 12.0, 16.0, 22.0, 40.0]
    ]))
    opt
}

func funnelOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "转化漏斗"
    opt.animation = true
    opt.add(SeriesOption.funnel("转化", [
        ChartDataPoint("访问", 1000.0),
        ChartDataPoint("注册", 600.0),
        ChartDataPoint("下单", 320.0),
        ChartDataPoint("支付", 210.0)
    ]))
    opt
}

func sunburstOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "磁盘占用（旭日图）"
    opt.animation = true
    opt.add(SeriesOption.sunburst([
        ChartNode("root", "磁盘", "", 0.0),
        ChartNode("app", "应用", "root", 0.0),
        ChartNode("log", "日志", "root", 0.0),
        ChartNode("app-src", "源码", "app", 120.0),
        ChartNode("app-dep", "依赖", "app", 180.0),
        ChartNode("log-err", "错误日志", "log", 60.0),
        ChartNode("log-info", "访问日志", "log", 90.0)
    ]))
    opt
}

func wordCloudOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "用户反馈（标签云）"
    opt.animation = true
    opt.add(SeriesOption.wordCloud("关键词", [
        ChartDataPoint("易用", 90.0), ChartDataPoint("稳定", 80.0), ChartDataPoint("性能", 70.0),
        ChartDataPoint("文档", 55.0), ChartDataPoint("价格", 40.0), ChartDataPoint("生态", 35.0),
        ChartDataPoint("响应快", 30.0), ChartDataPoint("可扩展", 25.0)
    ]))
    opt
}

func wordNetworkOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "词网络图"
    opt.animation = true
    opt.add(SeriesOption.wordNetwork("关联", [
        ChartNode("a", "性能", "", 20.0),
        ChartNode("b", "内存", "", 12.0),
        ChartNode("c", "GC", "", 8.0),
        ChartNode("d", "并发", "", 10.0),
        ChartNode("e", "延迟", "", 9.0)
    ], [
        ChartLink("a", "b", value: 3.0), ChartLink("a", "d", value: 2.0),
        ChartLink("b", "c", value: 4.0), ChartLink("d", "e", value: 3.0)
    ]))
    opt
}

func flameNodes(): Array<ChartNode> {
    [
        ChartNode("root", "main", "", 100.0),
        ChartNode("a", "parse", "root", 60.0),
        ChartNode("b", "render", "root", 40.0),
        ChartNode("a1", "lex", "a", 35.0),
        ChartNode("a2", "ast", "a", 25.0),
        ChartNode("b1", "layout", "b", 25.0),
        ChartNode("b2", "paint", "b", 15.0)
    ]
}

func flameOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "CPU 火焰图"
    opt.animation = true
    opt.add(SeriesOption.flame("CPU", flameNodes()))
    opt
}

func diffFlameOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "差分火焰图（红=变慢，蓝=变快）"
    opt.animation = true
    opt.add(SeriesOption.diffFlame("对比", [
        ChartNode("root", "main", "", 100.0, baseline: 100.0),
        ChartNode("a", "parse", "root", 60.0, baseline: 70.0),
        ChartNode("b", "render", "root", 40.0, baseline: 30.0),
        ChartNode("a1", "lex", "a", 35.0, baseline: 40.0),
        ChartNode("a2", "ast", "a", 25.0, baseline: 30.0),
        ChartNode("b1", "layout", "b", 25.0, baseline: 18.0),
        ChartNode("b2", "paint", "b", 15.0, baseline: 12.0)
    ]))
    opt
}

func offlineFlameOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "离线火焰图（聚焦 parse 子树，深度 2）"
    opt.animation = true
    opt.add(SeriesOption.offlineFlame("离线", [
        ChartNode("root", "main", "", 100.0),
        ChartNode("a", "parse", "root", 60.0),
        ChartNode("b", "render", "root", 40.0),
        ChartNode("a1", "lex", "a", 35.0),
        ChartNode("a2", "ast", "a", 25.0),
        ChartNode("a2x", "visit", "a2", 20.0),
        ChartNode("b1", "layout", "b", 25.0)
    ], root: "a", maxDepth: 2))
    opt
}

func heatFlameOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "热火焰图（按 self 着色）"
    opt.animation = true
    opt.add(SeriesOption.heatFlame("热点", [
        ChartNode("root", "main", "", 100.0, self: 2.0),
        ChartNode("a", "parse", "root", 60.0, self: 5.0),
        ChartNode("b", "render", "root", 40.0, self: 8.0),
        ChartNode("a1", "lex", "a", 35.0, self: 30.0),
        ChartNode("a2", "ast", "a", 25.0, self: 25.0),
        ChartNode("b1", "layout", "b", 25.0, self: 25.0),
        ChartNode("b2", "paint", "b", 15.0, self: 15.0)
    ]))
    opt
}

func timeWheelOption(): ChartOption {
    let opt = ChartOption()
    opt.title = "调用次数 · 小时分布"
    opt.animation = true
    let wheel = WheelOption()
    wheel.centerTitle = "区间合计"
    wheel.centerValue = "3,122"
    wheel.centerSub = "当天 · 峰值 15:00"
    wheel.ticks = 4
    wheel.highlight = 16
    opt.wheel = Some(wheel)
    opt.add(SeriesOption.hourly("调用次数", [
        120.0, 80.0, 60.0, 40.0, 30.0, 20.0, 25.0, 35.0,
        50.0, 70.0, 90.0, 130.0, 110.0, 95.0, 80.0, 220.0,
        140.0, 85.0, 65.0, 55.0, 45.0, 35.0, 30.0, 28.0
    ]))
    opt
}


class ChartPickedText <: Component {
    public func render(): IComponent {
        VNode("p", [text("当前点击：" + chartPicked.get())], attrs: Some(HashMap<String, String>([("class", cls("chart-picked"))])))
    }
}

@Page["/charts", "图表", noGuard, siteLayout]
class ChartsPage <: Component {
    public func render(): IComponent {
        let cards = ArrayList<IComponent>()
        cards.add(chartCard("折线图 + 柱状图", Chart(lineBarOption()).height(320).theme("light").onPointClick({ ctx =>
            let name = match (ctx.params.get("name")) { case Some(v) => v case None => "" }
            let value = match (ctx.params.get("value")) { case Some(v) => v case None => "" }
            chartPicked.set(name + " = " + value)
            PatchResult.ReRender
        })))
        cards.add(chartCard("饼图（暗色主题）", Chart(pieOption()).height(300).theme("dark")))
        cards.add(chartCard("散点图", Chart(scatterOption()).height(260)))
        cards.add(chartCard("大数据分块加载", Chart(bigDataOption()).height(280)))
        cards.add(chartCard("堆叠柱状图", Chart(stackedBarOption()).height(320)))
        cards.add(chartCard("百分比堆叠柱状图", Chart(percentStackedOption()).height(320)))
        cards.add(chartCard("组合图（柱/线/点、双轴）", Chart(comboOption()).height(340)))
        cards.add(chartCard("条形图", Chart(horizontalBarOption()).height(280)))
        cards.add(chartCard("雷达图", Chart(radarOption()).height(340)))
        cards.add(chartCard("箱线图", Chart(boxplotOption()).height(320)))
        cards.add(chartCard("漏斗图", Chart(funnelOption()).height(340)))
        cards.add(chartCard("旭日图", Chart(sunburstOption()).height(360)))
        cards.add(chartCard("标签云", Chart(wordCloudOption()).height(320)))
        cards.add(chartCard("词网络图", Chart(wordNetworkOption()).height(340)))
        cards.add(chartCard("火焰图", Chart(flameOption()).height(320)))
        cards.add(chartCard("差分火焰图", Chart(diffFlameOption()).height(320)))
        cards.add(chartCard("离线火焰图", Chart(offlineFlameOption()).height(320)))
        cards.add(chartCard("热火焰图", Chart(heatFlameOption()).height(320)))
        cards.add(chartCard("时间轮（每小时调用次数）", Chart(timeWheelOption()).height(380)))
        div([
            div([text("图表示例")], attrs: Some(HashMap<String, String>([("class", cls("chart-page-title"))]))),
            ChartPickedText(),
            div(cards.toArray(), attrs: Some(HashMap<String, String>([("class", cls("chart-grid"))])))
        ], attrs: Some(HashMap<String, String>([("class", cls("chart-page"))])))
    }
}
