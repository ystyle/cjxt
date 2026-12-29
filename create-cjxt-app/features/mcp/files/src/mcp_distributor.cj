package {{packageName}}

import mcp.*
import mcp.transport.*
import stdx.net.http.{HttpRequestDistributor, HttpRequestHandler, HttpContext, FuncHandler}

/** 把 MCP 的 SessionHttpServerTransport 适配成 HttpRequestDistributor（挂在 /mcp）。 */
public class McpRouteDistributor <: HttpRequestDistributor {
    let transport: SessionHttpServerTransport

    public init(transport: SessionHttpServerTransport) {
        this.transport = transport
    }

    public func register(path: String, handler: HttpRequestHandler): Unit {
        ()
    }

    public func register(path: String, handler: (HttpContext) -> Unit): Unit {
        ()
    }

    public func distribute(path: String): HttpRequestHandler {
        let inner = this.transport.asHandler()
        FuncHandler({ ctx => inner.handle(ctx) })
    }
}
