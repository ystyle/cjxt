package {{packageName}}

import cjxt.*
import cjxt.macros.*
import cjxt.components.*
import std.collection.HashMap

@Page["/", "首页"]
class HomePage <: Component {
    public func render(): IComponent {
        let attrs = HashMap<String, String>([("class", cls("card"))])
        div([
            h1([text("{{projectName}}")]),
            p([text("MCP 端点在 /mcp，其余路径由 cjxt 渲染。")]),
        ], attrs: Some(attrs))
    }
}
