package {{packageName}}

import cjxt.*
import cjxt.macros.*
import cjTauri.*
import cjxt_cjtauri.*

@Page["/"]
class Home <: Component {
    var count = Signal<Int64>(0)

    public func render(): IComponent {
        div([
            h1([text("{{projectName}}")]),
            p([text("cjxt + cj-tauri 桌面示例")]),
            p([text("计数: ${this.count.get()}")]),
            button(text("+1")).onClick({ ctx =>
                this.count.update({ v => v + 1 })
                PatchResult.ReRender
            }),
        ])
    }
}

main(): Int64 {
    let app = App()
        .configure(AppConfig(title: "{{projectName}}"))
        .UseComponent()
        // <cjxt:features>
        // </cjxt:features>
    let bridge = CjxtBridge(app)
    TauriApp()
        .window(WindowConfig("{{projectName}}", 1000, 700))
        .register(CJXT_COMMAND, CjxtCommand(bridge))
        .run(cjtauriPage(app))
    0
}
