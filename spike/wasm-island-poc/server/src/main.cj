package island_server

import cjxt.*
import cjxt.macros.*
import std.collection.HashMap
import std.time.*
import stdx.encoding.json.stream.JsonSerializable

class IslandDemoState <: AppState {
    var count = Signal<Int64>(0)
    var show = Signal<Bool>(true)
    var fallbackHits = Signal<Int64>(0)
}

@Page["/", "island host"]
class IslandHostPage <: Component {
    var state: IslandDemoState = IslandDemoState()

    public init() {}

    public func onMount(ctx: LifecycleContext): Unit {
        this.state = ctx.getState<IslandDemoState>()
    }

    public func render(): IComponent {
        let st = this.state
        let props = HashMap<String, JsonSerializable>()
        props["count"] = st.count.get()
        let fallback: IComponent = div([text("island fallback")])
        let islandPart: IComponent = if (st.show.get()) {
            IslandNode("Counter", props: props, src: "/poc/island-adapter.js", fallback: Some(fallback), refName: "counter-island")
        } else {
            text("no island")
        }
        let props2 = HashMap<String, JsonSerializable>()
        props2["count"] = st.count.get() + 100
        let fallback2: IComponent = div([text("island 2 fallback")])
        let islandPart2: IComponent = if (st.show.get()) {
            IslandNode("Counter", props: props2, src: "/poc/island-adapter.js", fallback: Some(fallback2), refName: "counter-island-2")
        } else {
            text("no island 2")
        }
        let brokenFallback: IComponent = div([
            text("broken fallback hits=${st.fallbackHits.get()}"),
            button([text("fallback +1")]).onClick({ _ =>
                st.fallbackHits.update({ v => v + 1 })
                PatchResult.ReRender
            }),
        ])
        let broken = IslandNode("Broken", src: "/poc/missing-island.js", fallback: Some(brokenFallback))
        div([
            text("server-count=${st.count.get()} show=${st.show.get()}"),
            div([
                button([text("server +1")]).onClick({ _ =>
                    st.count.update({ v => v + 1 })
                    PatchResult.ReRender
                }),
                button([text("toggle island")]).onClick({ _ =>
                    st.show.update({ v => !v })
                    PatchResult.ReRender
                }),
            ], attrs: Some(HashMap<String, String>([("id", "server-controls")]))),
            div([islandPart], attrs: Some(HashMap<String, String>([("id", "island-slot")]))),
            div([islandPart2], attrs: Some(HashMap<String, String>([("id", "island-slot-2")]))),
            div([broken], attrs: Some(HashMap<String, String>([("id", "broken-slot")]))),
        ])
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
        .state<IslandDemoState>({ => IslandDemoState() })
        .configure(AppConfig(csp: "default-src 'self'; script-src 'self' 'nonce-{nonce}' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'"))
        .UseComponent()
        .host("127.0.0.1")
        .port(18083)
        .serveStatic("/poc", ".")
        .serve()
}
