package ystyle::create_cjxt_app

import ystyle::terminal.*
import std.collection.ArrayList

/**
 * 按键来源：真实终端（TerminalKeySource）或测试脚本。
 *
 * 与 Terminal 解耦是为了让向导的交互流程能在无终端的单测里用脚本化按键驱动。
 */
public interface KeySource {
    /** 等一个按键；超时返回 None。 */
    func nextKey(timeoutMs: Int64): ?KeyEvent
}

public class TerminalKeySource <: KeySource {
    let terminal: Terminal
    public init(terminal: Terminal) { this.terminal = terminal }
    public func nextKey(timeoutMs: Int64): ?KeyEvent {
        this.terminal.readKeyTimeout(timeoutMs)
    }
}

public enum WidgetAction {
    | Continue
    | Submit
    | Cancel
}

/** 终端屏幕：备用屏幕 + 整屏重绘 + 退出恢复。 */
public class Screen {
    public init() {}
    public func begin(): Unit {
        enterAlternateScreen()
        cursorHide()
        clearScreen()
    }
    public func end(): Unit {
        cursorShow()
        leaveAlternateScreen()
    }
    public func draw(lines: Array<String>): Unit {
        // 向导界面小，整屏重绘即可（不做 diff 渲染）
        print("\u{1b}[2J\u{1b}[H")
        for (l in lines) {
            print(l + "\r\n")
        }
    }
}

func dropLastRune(s: String): String {
    let rs = s.toRuneArray()
    if (rs.size == 0) { return s }
    let sb = StringBuilder()
    for (i in 0..rs.size - 1) {
        sb.append(String(rs[i]))
    }
    sb.toString()
}

func isCtrlC(r: Rune, mods: KeyModifiers): Bool {
    mods.contains(KeyModifiers.CONTROL) && UInt32(r) == 0x63
}

/** 文本输入（项目名）。 */
public class TextInput {
    let title: String
    var buffer: String = ""
    var hint: String = ""

    public init(title: String) { this.title = title }

    public func prefill(v: String): Unit { this.buffer = v }
    public func setHint(msg: String): Unit { this.hint = msg }
    public func value(): String { this.buffer }

    public func render(): Array<String> {
        let lines = ArrayList<String>()
        lines.add("? ${this.title}: ${this.buffer}")
        if (!this.hint.isEmpty()) {
            lines.add("  ${this.hint}")
        }
        lines.toArray()
    }

    public func handleKey(ev: KeyEvent): WidgetAction {
        match (ev.code) {
            case KeyCode.Enter => WidgetAction.Submit
            case KeyCode.Esc => WidgetAction.Cancel
            case KeyCode.Backspace => this.backspaceAndContinue()
            case KeyCode.Char(r) => this.charAction(r, ev.modifiers)
            case _ => WidgetAction.Continue
        }
    }

    func backspaceAndContinue(): WidgetAction {
        this.buffer = dropLastRune(this.buffer)
        WidgetAction.Continue
    }

    func charAction(r: Rune, mods: KeyModifiers): WidgetAction {
        if (mods.contains(KeyModifiers.CONTROL)) {
            if (isCtrlC(r, mods)) { return WidgetAction.Cancel }
            return WidgetAction.Continue
        }
        this.buffer = this.buffer + String(r)
        WidgetAction.Continue
    }
}

/** 列表项：value 是机器值，label/description 给人看。 */
public class SelectItem {
    public let label: String
    public let value: String
    public let description: String
    public init(label: String, value: String, description: String) {
        this.label = label
        this.value = value
        this.description = description
    }
}

func moveCursor(cursor: Int64, delta: Int64, count: Int64): Int64 {
    if (count <= 0) { return 0 }
    var n = cursor + delta
    if (n < 0) { n = count - 1 }
    if (n >= count) { n = 0 }
    n
}

/** 单选列表。 */
public class Select {
    let title: String
    let items: Array<SelectItem>
    var cursor: Int64 = 0

    public init(title: String, items: Array<SelectItem>, initial!: Int64 = 0) {
        this.title = title
        this.items = items
        if (items.size > 0 && initial >= 0 && initial < items.size) {
            this.cursor = initial
        }
    }

    public func selectedValue(): String {
        if (this.items.size == 0) { return "" }
        this.items[this.cursor].value
    }

    public func cursorIndex(): Int64 { this.cursor }

    public func render(): Array<String> {
        let lines = ArrayList<String>()
        lines.add("? ${this.title}")
        for (i in 0..this.items.size) {
            let it = this.items[i]
            let mark = if (i == this.cursor) { ">" } else { " " }
            var line = "  ${mark} ${it.label}"
            if (!it.description.isEmpty()) { line = line + "  ${it.description}" }
            lines.add(line)
        }
        lines.add("  ↑↓ 选择，回车确认，Esc 取消")
        lines.toArray()
    }

    public func handleKey(ev: KeyEvent): WidgetAction {
        match (ev.code) {
            case KeyCode.Up => this.moveAndContinue(-1)
            case KeyCode.Down => this.moveAndContinue(1)
            case KeyCode.Enter => WidgetAction.Submit
            case KeyCode.Esc => WidgetAction.Cancel
            case KeyCode.Char(r) => this.charAction(r, ev.modifiers)
            case _ => WidgetAction.Continue
        }
    }

    func moveAndContinue(delta: Int64): WidgetAction {
        this.cursor = moveCursor(this.cursor, delta, this.items.size)
        WidgetAction.Continue
    }

    func charAction(r: Rune, mods: KeyModifiers): WidgetAction {
        if (isCtrlC(r, mods)) { return WidgetAction.Cancel }
        WidgetAction.Continue
    }
}

/** 多选列表（空格勾选）。 */
public class MultiSelect {
    let title: String
    let items: Array<SelectItem>
    let checked: ArrayList<Bool>
    var cursor: Int64 = 0

    public init(title: String, items: Array<SelectItem>, defaults: Array<String>) {
        this.title = title
        this.items = items
        this.checked = ArrayList<Bool>()
        for (it in items) {
            this.checked.add(defaults.contains(it.value))
        }
    }

    public func selectedValues(): ArrayList<String> {
        let out = ArrayList<String>()
        for (i in 0..this.items.size) {
            if (this.checked[i]) { out.add(this.items[i].value) }
        }
        out
    }

    public func render(): Array<String> {
        let lines = ArrayList<String>()
        lines.add("? ${this.title}（空格勾选，回车确认，Esc 取消）")
        for (i in 0..this.items.size) {
            let it = this.items[i]
            let mark = if (i == this.cursor) { ">" } else { " " }
            let box = if (this.checked[i]) { "[x]" } else { "[ ]" }
            var line = "  ${mark} ${box} ${it.label}"
            if (!it.description.isEmpty()) { line = line + "  ${it.description}" }
            lines.add(line)
        }
        lines.toArray()
    }

    public func handleKey(ev: KeyEvent): WidgetAction {
        match (ev.code) {
            case KeyCode.Up => this.moveAndContinue(-1)
            case KeyCode.Down => this.moveAndContinue(1)
            case KeyCode.Enter => WidgetAction.Submit
            case KeyCode.Esc => WidgetAction.Cancel
            case KeyCode.Char(r) => this.charAction(r, ev.modifiers)
            case _ => WidgetAction.Continue
        }
    }

    func moveAndContinue(delta: Int64): WidgetAction {
        this.cursor = moveCursor(this.cursor, delta, this.items.size)
        WidgetAction.Continue
    }

    func charAction(r: Rune, mods: KeyModifiers): WidgetAction {
        if (isCtrlC(r, mods)) { return WidgetAction.Cancel }
        if (r == r' ' && this.items.size > 0) {
            this.checked[this.cursor] = !this.checked[this.cursor]
        }
        WidgetAction.Continue
    }
}

/** 确认（y/n）。 */
public class Confirm {
    let title: String
    let summary: Array<String>

    public init(title: String, summary: Array<String>) {
        this.title = title
        this.summary = summary
    }

    public func render(): Array<String> {
        let lines = ArrayList<String>()
        lines.add("? ${this.title}")
        for (s in this.summary) {
            lines.add("  ${s}")
        }
        lines.add("  y 确认，n 取消")
        lines.toArray()
    }

    public func handleKey(ev: KeyEvent): WidgetAction {
        match (ev.code) {
            case KeyCode.Enter => WidgetAction.Submit
            case KeyCode.Esc => WidgetAction.Cancel
            case KeyCode.Char(r) => this.charAction(r)
            case _ => WidgetAction.Continue
        }
    }

    func charAction(r: Rune): WidgetAction {
        if (r == r'y' || r == r'Y') { return WidgetAction.Submit }
        if (r == r'n' || r == r'N') { return WidgetAction.Cancel }
        WidgetAction.Continue
    }
}
