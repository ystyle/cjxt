# 图表（cjxt-charts）

cjxt 的图表能力由独立库 [cjxt-charts](https://atomgit.com/ystyle/cjxt-charts) 提供，不内置在 cjxt 核心包中。

> 当前为 0.1.0 仓库版本：支持折线/柱状/饼图/散点、SSR SVG fallback、WASM 孤岛 Canvas、tooltip、图例、缩放/拖拽、主题、动画、降采样与分块加载。

![cjxt-charts 示例](/images/cjxt-charts-demo.png)

## 使用方式

```cangjie
import cjxt.*
import cjxt.macros.*
import cjxt_charts.*

@Page["/"]
class Home <: Component {
    public func render(): IComponent {
        let option = ChartOption()
        option.title = "月度趋势"
        option.xAxis = AxisOption.category(["1月", "2月", "3月", "4月"])
        option.add(SeriesOption.line("销量", [120.0, 200.0, 150.0, 180.0]))
        option.add(SeriesOption.bar("利润", [40.0, 70.0, 55.0, 80.0]))
        div([Chart(option).height(320)])
    }
}

main() {
    let app = App().UseComponent().UseIslands()
    Charts.register(app)
    app.serve()
}
```

`Charts.register(app)` 会注册图表孤岛资产和样式，应用不需要配置静态目录。

也可以用脚手架直接创建图表示例：

```shell
create-cjxt-app my-app --template charts --yes
cd my-app
cjpm build
./target/release/bin/main
```

## 示例与源码

- [cjxt-charts 仓库](https://atomgit.com/ystyle/cjxt-charts)
- [仓库内示例](https://atomgit.com/ystyle/cjxt-charts/tree/master/examples/demo)
- [设计文档](https://atomgit.com/ystyle/cjxt-charts/blob/master/docs/design.md)

![cjxt-charts 暗色饼图与散点图](/images/cjxt-charts-demo-dark.png)
