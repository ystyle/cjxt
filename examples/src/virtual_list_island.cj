package examples

import cjxt.*
import cjxt.macros.*
import cjxt.components.*
import examples.showcase.*
import std.collection.{ArrayList, HashMap}

class VirtualListDemoState <: AppState {
    var rows: Signal<ArrayList<VirtualRow>>
    var selected: Signal<String>

    public init() {
        let list = ArrayList<VirtualRow>()
        for (i in 0..1000) {
            list.add(VirtualRow("row-${i}", "条目 ${i}", secondary: "第 ${i} 行"))
        }
        this.rows = Signal<ArrayList<VirtualRow>>(list)
        this.selected = Signal<String>("")
    }
}

@Page["/virtual-list-island", "虚拟列表 island", noGuard, siteLayout]
class VirtualListIslandPage <: Component {
    var state: VirtualListDemoState

    public init() { this.state = VirtualListDemoState() }

    public func onMount(ctx: LifecycleContext): Unit {
        this.state = ctx.getState<VirtualListDemoState>()
    }

    public func render(): IComponent {
        let st = this.state
        let list = VirtualListIsland(st.rows)
            .itemHeight(28)
            .height(320)
            .buffer(3)
            .selectedKey(st.selected.get())
            .onSelect({ ctx =>
                let key = match (ctx.params.get("key")) { case Some(v) => v case None => "" }
                st.selected.set(key)
                PatchResult.ReRender
            })
        div([
            div([text("1000 行；滚动由 wasm island 本地完成，滚动期间不应产生 WS 调用。")],
                attrs: Some(HashMap<String, String>([("class", cls("desc"))]))),
            list,
            div([text("当前选中：${st.selected.get()}")],
                attrs: Some(HashMap<String, String>([("class", cls("desc"))]))),
        ], attrs: Some(HashMap<String, String>([("class", cls("container"))])))
    }
}
