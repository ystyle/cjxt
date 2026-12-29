package {{packageName}}

import cjxt.*
import cjxt.macros.*

@Page["/"]
class Counter <: Component {
    var count = Signal<Int64>(0)

    public func render(): IComponent {
        div([
            h1([text("{{projectName}}")]),
            p([text("计数: ${this.count.get()}")]),
            button(text("+1")).onClick({ ctx =>
                this.count.update({ v => v + 1 })
                PatchResult.ReRender
            }),
            button(text("-1")).onClick({ ctx =>
                this.count.update({ v => v - 1 })
                PatchResult.ReRender
            }),
        ])
    }
}

main() {
    App()
        .configure(AppConfig(title: "{{projectName}}"))
        // <cjxt:features>
        // </cjxt:features>
        .serve()
}
