package {{packageName}}

import cjxt.*
import cjxt.macros.*
import cjxt.components.*
import std.collection.{ArrayList, HashMap}

@Page["/", "组件库演示"]
class ShowcasePage <: Component {
    var switchValue = Signal<Bool>(true)
    var name = Signal<String>("")

    public func render(): IComponent {
        let cardCls = cls("card")
        div([
            h1([text("{{projectName}}")]),
            section("按钮", [
                Button("Default"),
                PrimaryButton("Primary"),
                SuccessButton("Success"),
                WarningButton("Warning"),
                DangerButton("Danger"),
                Button("Disabled").disabled(),
            ]),
            section("输入", [
                Input().placeholder("请输入内容").bind(this.name),
                Input().placeholder("禁用").disabled(),
            ]),
            section("开关与标签", [
                Switch().activeText("开").inactiveText("关").bind(this.switchValue),
                Tag([text("标签")]),
                Tag([text("成功")]).kind(ComponentKind.Success),
                Tag([text("警告")]).kind(ComponentKind.Warning),
                Tag([text("危险")]).kind(ComponentKind.Danger),
            ]),
        ], attrs: Some(HashMap<String, String>([("class", cardCls)])))
    }

    func section(title: String, children: Array<IComponent>): IComponent {
        let items = ArrayList<IComponent>()
        items.add(h2([text(title)]))
        items.add(div(children, attrs: Some(HashMap<String, String>([("class", cls("row"))]))))
        div(items.toArray(), attrs: Some(HashMap<String, String>([("class", cls("section"))])))
    }
}
