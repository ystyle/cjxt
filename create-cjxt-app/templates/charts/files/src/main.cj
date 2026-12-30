package {{packageName}}

import cjxt.*
import cjxt.macros.*
import cjxt_charts.*

@Page["/"]
class Home <: Component {
    public func render(): IComponent {
        let option = ChartOption()
        option.title = "月度趋势"
        option.animation = true
        option.xAxis = AxisOption.category(["1月", "2月", "3月", "4月"])
        option.add(SeriesOption.line("销量", [120.0, 200.0, 150.0, 180.0]))
        option.add(SeriesOption.bar("利润", [40.0, 70.0, 55.0, 80.0]))
        div([Chart(option).height(360)])
    }
}

main() {
    let app = App()
        .configure(AppConfig(title: "{{projectName}}"))
        // <cjxt:features>
        // </cjxt:features>
    Charts.register(app)
    app.serve()
}
