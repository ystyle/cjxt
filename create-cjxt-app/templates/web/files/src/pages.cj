package {{packageName}}

import cjxt.*
import cjxt.macros.*
import cjxt.components.*
import std.collection.HashMap

@Page["/", "首页"]
class HomePage <: Component {
    var count = Signal<Int64>(0)

    public func render(): IComponent {
        let attrs = HashMap<String, String>([("class", cls("card"))])
        // Link 同时有 ActionHandler 与 (ActionContext) -> Unit 两个 onClick 重载，
        // 直接传返回值 lambda 会报 ambiguous match，先显式标类型。
        let goAbout: ActionHandler = { ctx =>
            ctx.router.push("/about")
            PatchResult.ReRender
        }
        div([
            h1([text("{{projectName}}")]),
            p([text("计数: ${this.count.get()}")]),
            // Button 的两个 onClick 重载里用 Unit 返回的那个：带返回值的 lambda 会歧义
            Button("+1").onClick({ ctx =>
                this.count.update({ v => v + 1 })
            }),
            Link([text("关于")]).onClick(goAbout),
        ], attrs: Some(attrs))
    }
}

@Page["/about", "关于"]
class AboutPage <: Component {
    public func render(): IComponent {
        let attrs = HashMap<String, String>([("class", cls("card"))])
        let goHome: ActionHandler = { ctx =>
            ctx.router.push("/")
            PatchResult.ReRender
        }
        div([
            h1([text("关于")]),
            p([text("这是 {{projectName}} 的关于页。")]),
            Link([text("首页")]).onClick(goHome),
        ], attrs: Some(attrs))
    }
}
