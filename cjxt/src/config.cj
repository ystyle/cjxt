package cjxt

public struct AppConfig {
    let title: String
    let favicon: String
    let links: Array<(String, String)>
    let scripts: Array<String>
    let primaryColor: String
    let fontFamily: String
    let borderRadius: String
    let cssBundle: String
    let componentsCss: String
    let basePath: String
    let pushFlushMs: Int64
    /** 是否启用动效；false 时页面根节点标记 data-cjxt-motion="off"，CSS/JS 同时降级。 */
    let motion: Bool
    // CSP 覆盖：空 = 用框架默认策略（nonce 版）。可用 {nonce} 占位符引用本次请求的 nonce。
    let csp: String

    public init(title!: String = "cjxt App", favicon!: String = "/favicon.ico", links!: Array<(String, String)> = [], scripts!: Array<String> = [], primaryColor!: String = "#1890ff", fontFamily!: String = "-apple-system, BlinkMacSystemFont, sans-serif", borderRadius!: String = "6px", cssBundle!: String = "", componentsCss!: String = "", basePath!: String = "", pushFlushMs!: Int64 = 15, csp!: String = "", motion!: Bool = true) {
        this.title = title
        this.favicon = favicon
        this.links = links
        this.scripts = scripts
        this.primaryColor = primaryColor
        this.fontFamily = fontFamily
        this.borderRadius = borderRadius
        this.cssBundle = cssBundle
        this.componentsCss = componentsCss
        this.basePath = basePath
        this.pushFlushMs = pushFlushMs
        this.csp = csp
        this.motion = motion
    }
}
