package ystyle::create_cjxt_app

import ystyle::terminal.*
import std.unittest.*
import std.unittest.testmacro.*

func charKey(c: Rune): KeyEvent {
    KeyEvent(KeyCode.Char(c), KeyModifiers())
}

func codeKey(c: KeyCode): KeyEvent {
    KeyEvent(c, KeyModifiers())
}

func sameAction(a: WidgetAction, b: WidgetAction): Bool {
    match (a) {
        case WidgetAction.Continue =>
            match (b) {
                case WidgetAction.Continue => true
                case _ => false
            }
        case WidgetAction.Submit =>
            match (b) {
                case WidgetAction.Submit => true
                case _ => false
            }
        case WidgetAction.Cancel =>
            match (b) {
                case WidgetAction.Cancel => true
                case _ => false
            }
    }
}

@Test
class TextInputTest {
    @TestCase
    func typesAndBackspaces() {
        let input = TextInput("项目名称")
        @Expect(sameAction(input.handleKey(charKey(r'a')), WidgetAction.Continue), true)
        @Expect(sameAction(input.handleKey(charKey(r'b')), WidgetAction.Continue), true)
        @Expect(input.value(), "ab")
        @Expect(sameAction(input.handleKey(codeKey(KeyCode.Backspace)), WidgetAction.Continue), true)
        @Expect(input.value(), "a")
        @Expect(sameAction(input.handleKey(codeKey(KeyCode.Enter)), WidgetAction.Submit), true)
    }

    @TestCase
    func escapeAndCtrlCCancel() {
        let input = TextInput("项目名称")
        @Expect(sameAction(input.handleKey(codeKey(KeyCode.Esc)), WidgetAction.Cancel), true)
        @Expect(sameAction(input.handleKey(KeyEvent(KeyCode.Char(r'c'), KeyModifiers(KeyModifiers.CONTROL))), WidgetAction.Cancel), true)
    }

    @TestCase
    func backspaceOnEmptyIsSafe() {
        let input = TextInput("项目名称")
        @Expect(sameAction(input.handleKey(codeKey(KeyCode.Backspace)), WidgetAction.Continue), true)
        @Expect(input.value(), "")
    }

    @TestCase
    func rendersTitleBufferAndHint() {
        let input = TextInput("项目名称")
        input.prefill("demo")
        input.setHint("已存在")
        let lines = input.render()
        @Expect(lines.size, 2)
        @Expect(lines[0].contains("项目名称"), true)
        @Expect(lines[0].contains("demo"), true)
        @Expect(lines[1].contains("已存在"), true)
    }
}

@Test
class SelectTest {
    func items(): Array<SelectItem> {
        [SelectItem("minimal", "minimal", "最小"), SelectItem("web", "web", "多页")]
    }

    @TestCase
    func cursorMovesAndWraps() {
        let s = Select("选择模板", this.items(), initial: 0)
        @Expect(s.cursorIndex(), 0)
        @Expect(sameAction(s.handleKey(codeKey(KeyCode.Down)), WidgetAction.Continue), true)
        @Expect(s.cursorIndex(), 1)
        @Expect(sameAction(s.handleKey(codeKey(KeyCode.Down)), WidgetAction.Continue), true)
        @Expect(s.cursorIndex(), 0)
        @Expect(sameAction(s.handleKey(codeKey(KeyCode.Up)), WidgetAction.Continue), true)
        @Expect(s.cursorIndex(), 1)
    }

    @TestCase
    func enterSubmitsEscCancels() {
        let s = Select("选择模板", this.items(), initial: 1)
        @Expect(s.selectedValue(), "web")
        @Expect(sameAction(s.handleKey(codeKey(KeyCode.Enter)), WidgetAction.Submit), true)
        @Expect(sameAction(s.handleKey(codeKey(KeyCode.Esc)), WidgetAction.Cancel), true)
    }

    @TestCase
    func renderMarksCursor() {
        let s = Select("选择模板", this.items(), initial: 0)
        let lines = s.render()
        @Expect(lines[1].contains(">"), true)
        @Expect(lines[2].contains(">"), false)
    }
}

@Test
class MultiSelectTest {
    func items(): Array<SelectItem> {
        [
            SelectItem("components", "components", "组件库"),
            SelectItem("docker", "docker", "Docker"),
        ]
    }

    @TestCase
    func defaultsAndToggle() {
        let m = MultiSelect("选择特性", this.items(), ["components"])
        @Expect(m.selectedValues().size, 1)
        @Expect(m.selectedValues()[0], "components")
        // 空格取消当前项
        @Expect(sameAction(m.handleKey(charKey(r' ')), WidgetAction.Continue), true)
        @Expect(m.selectedValues().size, 0)
        // 下移一项再勾选
        @Expect(sameAction(m.handleKey(codeKey(KeyCode.Down)), WidgetAction.Continue), true)
        @Expect(sameAction(m.handleKey(charKey(r' ')), WidgetAction.Continue), true)
        @Expect(m.selectedValues().size, 1)
        @Expect(m.selectedValues()[0], "docker")
    }

    @TestCase
    func enterSubmitsEscCancels() {
        let m = MultiSelect("选择特性", this.items(), [])
        @Expect(sameAction(m.handleKey(codeKey(KeyCode.Enter)), WidgetAction.Submit), true)
        @Expect(sameAction(m.handleKey(codeKey(KeyCode.Esc)), WidgetAction.Cancel), true)
    }

    @TestCase
    func renderShowsCheckedBoxes() {
        let m = MultiSelect("选择特性", this.items(), ["docker"])
        let lines = m.render()
        @Expect(lines[1].contains("[ ]"), true)
        @Expect(lines[2].contains("[x]"), true)
    }
}

@Test
class ConfirmTest {
    @TestCase
    func yAndEnterConfirm() {
        let c = Confirm("确认生成？", ["项目名称: demo"])
        @Expect(sameAction(c.handleKey(charKey(r'y')), WidgetAction.Submit), true)
        @Expect(sameAction(c.handleKey(codeKey(KeyCode.Enter)), WidgetAction.Submit), true)
    }

    @TestCase
    func nAndEscCancel() {
        let c = Confirm("确认生成？", ["项目名称: demo"])
        @Expect(sameAction(c.handleKey(charKey(r'n')), WidgetAction.Cancel), true)
        @Expect(sameAction(c.handleKey(codeKey(KeyCode.Esc)), WidgetAction.Cancel), true)
        @Expect(sameAction(c.handleKey(charKey(r'x')), WidgetAction.Continue), true)
    }

    @TestCase
    func renderContainsSummary() {
        let c = Confirm("确认生成？", ["项目名称: demo"])
        let lines = c.render()
        @Expect(lines[0].contains("确认生成"), true)
        @Expect(lines[1].contains("demo"), true)
    }
}
