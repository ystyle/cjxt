package island_server

import cjxt.*
import cjxt.macros.*
import std.time.*

@Page["/", "island host"]
class IslandHostPage <: Component {
    public init() {}
    public func render(): IComponent {
        div([text("cjxt wasm island host")])
    }
}

@ClientCallable["demo.greet"]
func demoGreet(ctx: ActionContext, name: String): String {
    "hello, " + name
}

@ClientCallable["demo.add"]
func demoAdd(ctx: ActionContext, a: Int64, b: Int64): Int64 {
    a + b
}

@ClientCallable["demo.forbidden"]
func demoForbidden(ctx: ActionContext): String {
    throw CallException("forbidden", "demo forbidden")
}

@ClientCallable["demo.slow"]
func demoSlow(ctx: ActionContext, ms: Int64): String {
    sleep(Duration.millisecond * ms)
    "slept " + ms.toString()
}

@ClientCallable["demo.whoami"]
func demoWhoami(ctx: ActionContext): String {
    match (ctx.getContext().get("username")) {
        case Some(v) => v
        case None => "anonymous"
    }
}

main() {
    App()
        .host("127.0.0.1")
        .port(18083)
        .serveStatic("/poc", ".")
        .serve()
}
