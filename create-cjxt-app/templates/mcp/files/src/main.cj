package {{packageName}}

import cjxt.*
import cjxt.macros.*
import jsonvalue.*
import mcp.*
import mcp.transport.*
import std.collection.HashMap
import std.convert.*
import std.env.getVariable
import stdx.log.LogLevel
import stdx.net.http.ServerBuilder
import tang.compose.ComposeDistributor

let css = @importCSS("style.css")

public func cls(name: String): String { css.get(name) }

public func siteCss(): String { css.get("_css") }

main() {
    let port = UInt16(Int64.parse(getVariable("PORT") ?? "8080"))
    let transport = SessionHttpServerTransport()
    let mcpServer = McpServer("{{projectName}}", "0.1.0", transport)
    mcpServer.instructions = "{{projectName}} MCP 服务"

    let schema = ToolInputSchema("object", HashMap<String, JsonValue>(), [])
    schema.addField("name", "string", "要问候的名字", required: true)
    mcpServer.addTool(Tool("hello", "Say hello", schema), { params =>
        let name = match (params.arguments.get("name")) {
            case Some(JsonValue.String(n)) => n
            case _ => "World"
        }
        CallToolResult.text("Hello, ${name}!")
    })

    let uiApp = App()
        .configure(AppConfig(title: "{{projectName}}"))
        // <cjxt:features>
        // </cjxt:features>
        .addCSS(siteCss())

    // 单端口：MCP 挂 /mcp，其余路径交给 cjxt Web UI。
    // 合并模式下宿主不会走 serve()，页面路由要自己 setupRoutes() 注册（否则 404）。
    uiApp.setupRoutes()
    let compose = ComposeDistributor()
        .mount("/mcp", McpRouteDistributor(transport))
    compose.setFallback(uiApp.router())

    let httpServer = ServerBuilder().addr("0.0.0.0").port(port).distributor(compose).build()
    httpServer.logger.level = LogLevel.ERROR
    mcpServer.start()
    println("MCP: http://0.0.0.0:${port}/mcp    UI: http://0.0.0.0:${port}/")
    httpServer.serve()
}
