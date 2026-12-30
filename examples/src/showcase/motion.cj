// 动效演示：Tooltip / Popover / Popconfirm / Dropdown / 浮层离开 / Select
package examples.showcase

import cjxt.*
import cjxt.components.*
import std.collection.{ArrayList, HashMap}

let motionDialog = Signal<Bool>(false)
let motionDrawer = Signal<Bool>(false)
let motionMessage = Signal<Bool>(false)
let motionSelectValue = Signal<String>("a")

public func demoMotion(st: ShowcaseState): Array<IComponent> {
    let mq = MessageQueue(st.messageItems)
    let nq = NotificationQueue(st.notificationItems)
    [
        demoSection("Tooltip / Popover / Popconfirm", [
            div([
                VNode("span", [Tooltip("提示内容", "悬停 Tooltip")]),
                VNode("span", [Popover("点击内容", "点击 Popover", "")]),
                VNode("span", [Popconfirm("确定删除？", "Popconfirm")]),
            ], attrs: Some(HashMap<String, String>([("class", cls("motion-row"))]))),
        ]),
        demoSection("Dropdown", [
            div([
                Dropdown(Button("打开 Dropdown")).menu([
                    DropdownItem().content("编辑").command("edit"),
                    DropdownItem().content("删除").command("del"),
                ]),
            ], attrs: Some(HashMap<String, String>([("class", cls("motion-row"))]))),
        ]),
        demoSection("Dialog / Drawer / MessageBox（打开 + 关闭过渡）", [
            div([
                Button("打开 Dialog").onClick({ ctx => motionDialog.set(true) }),
                Button("打开 Drawer").onClick({ ctx => motionDrawer.set(true) }),
                Button("打开 MessageBox").onClick({ ctx => motionMessage.set(true) }),
                Dialog([VNode("p", [text("Dialog 内容")])]).visible(motionDialog).title("Dialog"),
                Drawer([VNode("p", [text("Drawer 内容")])]).visible(motionDrawer).title("Drawer"),
                MessageBox(motionMessage).title("提示").message("MessageBox 内容"),
            ], attrs: Some(HashMap<String, String>([("class", cls("motion-row"))]))),
        ]),
        demoSection("Message / Notification", [
            div([
                Button("Message").onClick({ ctx => mq.success("Message 动效") }),
                Button("Notification").onClick({ ctx => nq.success("通知", "Notification 动效") }),
            ], attrs: Some(HashMap<String, String>([("class", cls("motion-row"))]))),
            MessageHost().bind(st.messageItems),
            NotificationHost().bind(st.notificationItems),
        ]),
        demoSection("Select", [
            div([
                Select([
                    SelectOption([text("选项 A")], "a"),
                    SelectOption([text("选项 B")], "b"),
                    SelectOption([text("选项 C")], "c"),
                ]).bind(motionSelectValue).placeholder("选择一项"),
            ], attrs: Some(HashMap<String, String>([("class", cls("motion-row"))]))),
        ]),
    ]
}

public func propsMotion(): IComponent {
    div([
        propRow("transition", "CSS", "复用 EP el-fade-in / el-zoom-in / pop-in"),
        propRow("CJXT.transition", "JS", "客户端 enter/leave + transitionend 兜底"),
        propRow("prefers-reduced-motion", "CSS/JS", "系统减少动态效果时自动降级"),
        propRow("data-cjxt-leave", "Attr", "节点移除时播放 leave 过渡"),
    ], attrs: Some(HashMap<String, String>([("class", cls("row"))])))
}
