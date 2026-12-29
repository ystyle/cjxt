package ystyle::create_cjxt_app

import ystyle::terminal.*
import std.collection.ArrayList

/** 向导收集到的生成参数。 */
public class WizardResult {
    public let projectName: String
    public let templateName: String
    public let features: ArrayList<String>
    public init(projectName: String, templateName: String, features: ArrayList<String>) {
        this.projectName = projectName
        this.templateName = templateName
        this.features = features
    }
}

/**
 * 阻塞等一个按键：每 200ms 探一次（给后续动画/尺寸轮询留口子）。
 * 终端上会一直等到有键；测试脚本用完了要自己返回 Esc（否则这里会一直转）。
 */
func waitKey(keys: KeySource): KeyEvent {
    while (true) {
        match (keys.nextKey(200)) {
            case Some(ev) => return ev
            case None => ()
        }
    }
    // while(true) 不会落到这里；补一个类型占位
    KeyEvent(KeyCode.Esc, KeyModifiers())
}

func isValidName(input: TextInput): Bool {
    let invalid = validateProjectPath(input.value())
    if (invalid.isSome()) {
        input.setHint(invalid.getOrThrow())
        return false
    }
    true
}

func promptText(keys: KeySource, draw: (Array<String>) -> Unit, input: TextInput): ?String {
    while (true) {
        draw(input.render())
        let ev = waitKey(keys)
        match (input.handleKey(ev)) {
            case WidgetAction.Submit =>
                if (isValidName(input)) { return Some(input.value()) } else { () }
            case WidgetAction.Cancel => return None
            case WidgetAction.Continue => ()
        }
    }
    None
}

func promptSelect(keys: KeySource, draw: (Array<String>) -> Unit, select: Select): ?String {
    while (true) {
        draw(select.render())
        let ev = waitKey(keys)
        match (select.handleKey(ev)) {
            case WidgetAction.Submit => return Some(select.selectedValue())
            case WidgetAction.Cancel => return None
            case WidgetAction.Continue => ()
        }
    }
    None
}

func promptMultiSelect(keys: KeySource, draw: (Array<String>) -> Unit, multi: MultiSelect): ?ArrayList<String> {
    while (true) {
        draw(multi.render())
        let ev = waitKey(keys)
        match (multi.handleKey(ev)) {
            case WidgetAction.Submit => return Some(multi.selectedValues())
            case WidgetAction.Cancel => return None
            case WidgetAction.Continue => ()
        }
    }
    None
}

func promptConfirm(keys: KeySource, draw: (Array<String>) -> Unit, confirm: Confirm): Bool {
    while (true) {
        draw(confirm.render())
        let ev = waitKey(keys)
        match (confirm.handleKey(ev)) {
            case WidgetAction.Submit => return true
            case WidgetAction.Cancel => return false
            case WidgetAction.Continue => ()
        }
    }
    false
}

func featureSummary(features: ArrayList<String>): String {
    if (features.isEmpty()) { return "（无）" }
    String.join(features.toArray(), delimiter: ", ")
}

/**
 * 交互式向导：项目名 → 模板 → 特性 → 确认。
 *
 * 返回 None 表示用户取消（Esc / Ctrl+C / 选 n）。draw 由调用方提供（终端整屏重绘
 * 或测试里的行捕获）；source 决定模板/特性清单来自内嵌还是磁盘。
 */
public func runWizard(keys: KeySource, draw: (Array<String>) -> Unit, source: TemplateSource,
    prefilledName: String, defaultTemplate: String): ?WizardResult {
    // 1. 项目名
    let nameInput = TextInput("项目名称")
    if (!prefilledName.isEmpty()) { nameInput.prefill(prefilledName) }
    let nameOpt = promptText(keys, draw, nameInput)
    if (nameOpt.isNone()) { return None }
    let projectName = nameOpt.getOrThrow()

    // 2. 模板
    let names = listTemplateNames(source)
    if (names.size == 0) { return None }
    let templateItems = ArrayList<SelectItem>()
    var initial = 0
    for (i in 0..names.size) {
        let n = names[i]
        var title = ""
        var desc = ""
        match (loadTemplateManifest(source, n)) {
            case Some(m) =>
                title = m.title
                desc = m.description
            case None => ()
        }
        let shown = if (title.isEmpty()) { desc } else { title }
        templateItems.add(SelectItem(n, n, shown))
        if (n == defaultTemplate) { initial = i }
    }
    let select = Select("选择模板", templateItems.toArray(), initial: initial)
    let templateOpt = promptSelect(keys, draw, select)
    if (templateOpt.isNone()) { return None }
    let templateName = templateOpt.getOrThrow()

    // 3. 特性（按模板 manifest 的 features 过滤）
    let tmOpt = loadTemplateManifest(source, templateName)
    if (tmOpt.isNone()) { return None }
    let tm = tmOpt.getOrThrow()
    let featureItems = ArrayList<SelectItem>()
    for (f in tm.features) {
        var title = ""
        var desc = ""
        match (loadFeatureManifest(source, f)) {
            case Some(m) =>
                title = m.title
                desc = m.description
            case None => ()
        }
        let shown = if (title.isEmpty()) { desc } else if (desc.isEmpty()) { title } else { "${title} — ${desc}" }
        featureItems.add(SelectItem(f, f, shown))
    }
    let multi = MultiSelect("选择特性", featureItems.toArray(), tm.defaultFeatures.toArray())
    let featuresOpt = promptMultiSelect(keys, draw, multi)
    if (featuresOpt.isNone()) { return None }
    let features = featuresOpt.getOrThrow()

    // 4. 确认
    let summary = ArrayList<String>()
    summary.add("项目名称: ${projectName}")
    summary.add("模板: ${templateName}")
    summary.add("特性: ${featureSummary(features)}")
    let confirm = Confirm("确认生成？", summary.toArray())
    if (!promptConfirm(keys, draw, confirm)) { return None }

    Some(WizardResult(projectName, templateName, features))
}
