package ystyle::create_cjxt_app

import ystyle::terminal.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList

/** 脚本化按键源：按顺序吐出按键，用完返回 Esc（避免向导无限等待）。 */
class ScriptedKeys <: KeySource {
    let keys: ArrayList<KeyEvent>
    var idx: Int64 = 0

    init(keys: Array<KeyEvent>) {
        this.keys = ArrayList<KeyEvent>(keys)
    }

    public func nextKey(timeoutMs: Int64): ?KeyEvent {
        if (this.idx < this.keys.size) {
            let ev = this.keys[this.idx]
            this.idx = this.idx + 1
            return Some(ev)
        }
        Some(KeyEvent(KeyCode.Esc, KeyModifiers()))
    }
}

/** 把字符串变成按键序列（每个字符一个 Char 按键）。 */
func typedKeys(text: String): Array<KeyEvent> {
    let out = ArrayList<KeyEvent>()
    for (r in text.toRuneArray()) {
        out.add(KeyEvent(KeyCode.Char(r), KeyModifiers()))
    }
    out.toArray()
}

class DrawCapture {
    var frames: Int64 = 0
    var last: Array<String> = []

    func draw(lines: Array<String>): Unit {
        this.frames = this.frames + 1
        this.last = lines
    }
}

@Test
class WizardTest {
    @TestCase
    func completesFlow() {
        let src = EmbeddedSource()
        // 模板列表按名字排序；按实际顺序算从 minimal 到 web 要按几次 Down，
        // 避免新增模板后测试按键步数失效
        let names = listTemplateNames(src)
        var start = 0
        var target = 0
        for (i in 0..names.size) {
            if (names[i] == "minimal") { start = i }
            if (names[i] == "web") { target = i }
        }
        let steps = (target - start + names.size) % names.size

        let keys = ArrayList<KeyEvent>()
        for (k in typedKeys("demo-app")) { keys.add(k) }
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))          // 项目名确认
        var i = 0
        while (i < steps) {
            keys.add(KeyEvent(KeyCode.Down, KeyModifiers()))
            i = i + 1
        }
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))          // 模板确认
        keys.add(KeyEvent(KeyCode.Char(r' '), KeyModifiers()))     // 取消 components
        keys.add(KeyEvent(KeyCode.Down, KeyModifiers()))           // → auth
        keys.add(KeyEvent(KeyCode.Down, KeyModifiers()))           // → upload
        keys.add(KeyEvent(KeyCode.Down, KeyModifiers()))           // → docker
        keys.add(KeyEvent(KeyCode.Char(r' '), KeyModifiers()))     // 勾上 docker
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))          // 特性确认
        keys.add(KeyEvent(KeyCode.Char(r'y'), KeyModifiers()))     // 确认生成

        let cap = DrawCapture()
        let res = runWizard(ScriptedKeys(keys.toArray()), { lines => cap.draw(lines) }, src, "", "minimal")
        @Expect(res.isSome(), true)
        let r = res.getOrThrow()
        @Expect(r.projectName, "demo-app")
        @Expect(r.templateName, "web")
        @Expect(r.features.size, 1)
        @Expect(r.features[0], "docker")
        @Expect(cap.frames > 0, true)
    }

    @TestCase
    func escapeAtFirstPromptCancels() {
        let keys: Array<KeyEvent> = [KeyEvent(KeyCode.Esc, KeyModifiers())]
        let cap = DrawCapture()
        let res = runWizard(ScriptedKeys(keys), { lines => cap.draw(lines) }, EmbeddedSource(), "", "minimal")
        @Expect(res.isNone(), true)
    }

    @TestCase
    func prefilledNameIsUsed() {
        let keys = ArrayList<KeyEvent>()
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // 名字已预填，直接确认
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // minimal
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // 特性默认
        keys.add(KeyEvent(KeyCode.Char(r'y'), KeyModifiers()))
        let cap = DrawCapture()
        let res = runWizard(ScriptedKeys(keys.toArray()), { lines => cap.draw(lines) }, EmbeddedSource(), "prefilled", "minimal")
        @Expect(res.isSome(), true)
        @Expect(res.getOrThrow().projectName, "prefilled")
    }

    @TestCase
    func invalidNameShowsHintAndStays() {
        // 空名字直接回车 → 不通过；输入 "ok" 再回车才继续
        let keys = ArrayList<KeyEvent>()
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))
        for (k in typedKeys("ok")) { keys.add(k) }
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // 模板
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // 特性
        keys.add(KeyEvent(KeyCode.Char(r'y'), KeyModifiers()))
        let cap = DrawCapture()
        let res = runWizard(ScriptedKeys(keys.toArray()), { lines => cap.draw(lines) }, EmbeddedSource(), "", "minimal")
        @Expect(res.isSome(), true)
        @Expect(res.getOrThrow().projectName, "ok")
    }

    @TestCase
    func cancelAtConfirmReturnsNone() {
        let keys = ArrayList<KeyEvent>()
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // 名字
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // 模板
        keys.add(KeyEvent(KeyCode.Enter, KeyModifiers()))   // 特性
        keys.add(KeyEvent(KeyCode.Char(r'n'), KeyModifiers()))
        let cap = DrawCapture()
        let res = runWizard(ScriptedKeys(keys.toArray()), { lines => cap.draw(lines) }, EmbeddedSource(), "demo", "minimal")
        @Expect(res.isNone(), true)
    }
}
