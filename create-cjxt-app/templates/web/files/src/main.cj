package {{packageName}}

import cjxt.*
import cjxt.macros.*

// 页面样式模块：@importCSS 生成 scoped 类名映射与 CSS 全文。
let css = @importCSS("style.css")

public func cls(name: String): String { css.get(name) }

/// 本模块 CSS 全文，交给 App.addCSS 内联/路由分发（WebView、file:// 与 HTTP 都成立）。
public func siteCss(): String { css.get("_css") }

main() {
    App()
        .configure(AppConfig(title: "{{projectName}}"))
        // <cjxt:features>
        // </cjxt:features>
        .addCSS(siteCss())
        .serve()
}
