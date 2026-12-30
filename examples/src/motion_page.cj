package examples

import cjxt.*
import cjxt.macros.*
import cjxt.components.*
import examples.showcase.*
import std.collection.HashMap

// 动效演示独立入口，方便直接访问 /motion 查看。
@Page["/motion", "动效演示", noGuard, siteLayout]
class MotionPage <: Component {
    var state: ShowcaseState

    public init() { this.state = ShowcaseState() }
    public func onMount(ctx: LifecycleContext): Unit {
        this.state = ctx.getState<ShowcaseState>()
    }
    public func render(): IComponent {
        div(this.demoMotionSections(), attrs: Some(HashMap<String, String>([("class", cls("showcase-demo"))])))
    }
    func demoMotionSections(): Array<IComponent> {
        demoMotion(this.state)
    }
}
