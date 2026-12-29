package {{packageName}}

import cjxt.*
import cjxt.macros.*

let css = @importCSS("style.css")

public func cls(name: String): String { css.get(name) }

public func siteCss(): String { css.get("_css") }

main() {
    App()
        .configure(AppConfig(title: "{{projectName}}"))
        // <cjxt:features>
        // </cjxt:features>
        .addCSS(siteCss())
        .serve()
}
