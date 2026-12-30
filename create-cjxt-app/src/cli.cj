package ystyle::create_cjxt_app

import std.argopt.*
import std.collection.ArrayList
import std.fs.*
import std.sort.sort
import cjpminfo.*
import ystyle::terminal.*

/** create-cjxt-app 自身版本（编译期从本包 cjpm.toml 读，不手写）。 */
public let APP_VERSION: String = @ModuleVer("0.0.0-unknown")

/** 生成的模板默认依赖的 cjxt 版本；cjxt 发版后同步更新这里。 */
public let DEFAULT_CJXT_VERSION = "1.7.0"

public func usageText(): String {
    """
create-cjxt-app —— cjxt 应用脚手架

用法:
  create-cjxt-app <项目名> [选项]
  create-cjxt-app list-templates
  create-cjxt-app list-features

选项:
  -t, --template <name>      模板：minimal | web | showcase | mcp | charts | desktop
  -f, --features <a,b,c>     特性列表（逗号分隔；默认取模板的 default_features）
  -y, --yes                  使用默认值，不进入交互向导
      --cjxt-version <ver>   覆盖 cjxt 依赖版本（默认 ${DEFAULT_CJXT_VERSION}）
      --template-dir <dir>   从磁盘目录读取 templates/ 与 features/（开发用）
      --dry-run              只打印将生成的文件，不写盘
      --force                目标目录已有同名文件时允许覆盖
  -h, --help                 帮助
  -V, --version              版本
"""
}

func optValue(parsed: ParsedArguments, name: String): String {
    match (parsed.options.get(name)) {
        case Some(v) => v
        case None => ""
    }
}

// std.argopt 把短选项按字母存进同一张表（"h" 而不是 "help"），长选项按全名存。
// 两者都要查，否则 `-h` / `-V` / `-y` / `-t` 会静默失效。
func optionValue(parsed: ParsedArguments, longName: String, shortName: String): String {
    if (let Some(v) <- parsed.options.get(longName)) { return v }
    if (let Some(v) <- parsed.options.get(shortName)) { return v }
    ""
}

func flagPresent(parsed: ParsedArguments, longName: String, shortName: String): Bool {
    parsed.options.contains(longName) || parsed.options.contains(shortName)
}

func makeSource(templateDir: String): TemplateSource {
    if (templateDir.isEmpty()) {
        EmbeddedSource()
    } else {
        DiskSource(templateDir)
    }
}

func splitCsv(raw: String): ArrayList<String> {
    let out = ArrayList<String>()
    for (part in raw.split(",")) {
        let t = part.trimAscii()
        if (!t.isEmpty()) { out.add(t) }
    }
    out
}

/**
 * 从项目名/路径推导 Cangjie 包名。
 *
 * 取路径最后一段，大写转小写，非字母数字换成下划线；数字开头补 `app_` 前缀
 * （包名不能以数字开头）；空串回落 `app`。
 */
public func derivePackageName(projectName: String): String {
    var name = projectName
    for (p in projectName.replace("\\", "/").split("/")) {
        if (!p.isEmpty()) { name = p }
    }
    let sb = StringBuilder()
    for (b in name.toArray()) {
        let c = Int64(b)
        if (c >= 65 && c <= 90) {
            sb.append(String(Rune(c + 32)))
        } else if ((c >= 97 && c <= 122) || (c >= 48 && c <= 57)) {
            sb.append(String(Rune(c)))
        } else {
            sb.append("_")
        }
    }
    var out = sb.toString()
    if (out.isEmpty()) { out = "app" }
    let first = Int64(out.toArray()[0])
    if (first >= 48 && first <= 57) {
        out = "app_" + out
    }
    out
}

/** 校验项目路径；合法返回 None，非法返回错误说明。 */
public func validateProjectPath(projectName: String): ?String {
    if (projectName.isEmpty()) { return Some("项目名不能为空") }
    if (projectName.trimAscii().isEmpty()) { return Some("项目名不能为空白") }
    if (projectName.startsWith("/") || projectName.startsWith("\\")) {
        return Some("项目名不能是绝对路径")
    }
    let bytes = projectName.toArray()
    if (bytes.size >= 2 && bytes[1] == UInt8(0x3A)) {
        return Some("项目名不能是绝对路径")
    }
    for (seg in projectName.replace("\\", "/").split("/")) {
        if (seg == "..") { return Some("项目名不能包含 ..") }
    }
    None
}

func listTemplates(source: TemplateSource): Int64 {
    for (n in listTemplateNames(source)) {
        match (loadTemplateManifest(source, n)) {
            case Some(m) => println("${n}\t${m.title}\t${m.description}")
            case None => println(n)
        }
    }
    0
}

func listFeatures(source: TemplateSource): Int64 {
    for (n in listFeatureNames(source)) {
        match (loadFeatureManifest(source, n)) {
            case Some(m) => println("${n}\t${m.title}\t${m.description}")
            case None => println(n)
        }
    }
    0
}

func targetDirHasFiles(path: String): Bool {
    if (!exists(path)) { return false }
    try {
        return Directory.readFrom(Path(path)).size > 0
    } catch (e: Exception) {
        return true
    }
}

/** 按已确定的参数生成项目（写盘 / dry-run / 打印下一步）。 */
func runPlan(projectName: String, templateName: String, features: ArrayList<String>,
    cjxtVersion: String, source: TemplateSource, parsed: ParsedArguments): Int64 {
    let req = ScaffoldRequest()
    req.projectName = projectName
    req.packageName = derivePackageName(projectName)
    req.templateName = templateName
    req.features = features
    req.cjxtVersion = cjxtVersion

    let planRes = buildPlan(source, req)
    if (!planRes.ok) {
        println("错误：${planRes.error}")
        return 1
    }
    let plans = planRes.plans.toArray()
    let dryRun = parsed.options.contains("dry-run")
    let force = parsed.options.contains("force")
    let featureText = if (features.isEmpty()) { "（无）" } else { String.join(features.toArray(), delimiter: ", ") }

    if (dryRun) {
        println("将生成项目：${projectName}")
        println("模板：${templateName}    特性：${featureText}")
        for (p in plans) {
            println("  ${p.path}")
        }
        return 0
    }
    if (targetDirHasFiles(projectName) && !force) {
        println("错误：目录 ${projectName} 已存在且非空；使用 --force 允许覆盖，或换一个项目名")
        return 1
    }
    let result = writePlan(projectName, plans, force)
    println("已生成项目：${projectName}")
    println("模板：${templateName}    特性：${featureText}")
    for (p in result.created) {
        println("  + ${p}")
    }
    for (p in result.skipped) {
        println("  = ${p}（已存在，跳过）")
    }
    println("下一步：")
    println("  cd ${projectName}")
    println("  cjpm build")
    println("  ./target/release/bin/main   （或 cjpm run）")
    0
}

/** 交互向导：用终端 raw 模式跑 runWizard，拿到结果后走 runPlan。 */
func interactiveGenerate(prefilledName: String, parsed: ParsedArguments, source: TemplateSource): Int64 {
    let terminal = createTerminal()
    if (!terminal.enableRawMode()) {
        println("错误：无法进入终端 raw 模式，请改用 --template <name> --yes 非交互模式")
        return 1
    }
    let screen = Screen()
    var result: ?WizardResult = None
    try {
        screen.begin()
        let keys = TerminalKeySource(terminal)
        let draw: (Array<String>) -> Unit = { lines => screen.draw(lines) }
        result = runWizard(keys, draw, source, prefilledName, "minimal")
    } finally {
        screen.end()
        terminal.disableRawMode()
    }
    if (result.isNone()) {
        println("已取消")
        return 1
    }
    let r = result.getOrThrow()
    let ver = optValue(parsed, "cjxt-version")
    let cjxtVersion = if (ver.isEmpty()) { DEFAULT_CJXT_VERSION } else { ver }
    runPlan(r.projectName, r.templateName, r.features, cjxtVersion, source, parsed)
}

func generate(projectName: String, parsed: ParsedArguments): Int64 {
    let invalid = validateProjectPath(projectName)
    if (invalid.isSome()) {
        println("错误：${invalid.getOrThrow()}")
        return 1
    }
    let source = makeSource(optValue(parsed, "template-dir"))
    let explicitTemplate = optionValue(parsed, "template", "t")
    let yes = flagPresent(parsed, "yes", "y")
    if (explicitTemplate.isEmpty() && !yes) {
        let terminal = createTerminal()
        if (terminal.isTTY()) {
            return interactiveGenerate(projectName, parsed, source)
        }
        println("错误：非交互模式需要指定 --template <name> 或 --yes")
        println("可用模板：")
        listTemplates(source)
        return 1
    }
    let templateName = if (explicitTemplate.isEmpty()) { "minimal" } else { explicitTemplate }
    let tmOpt = loadTemplateManifest(source, templateName)
    if (tmOpt.isNone()) {
        println("错误：模板不存在：${templateName}")
        return 1
    }
    let tm = tmOpt.getOrThrow()

    let features = ArrayList<String>()
    let featureArg = optionValue(parsed, "features", "f")
    if (featureArg.isEmpty()) {
        for (f in tm.defaultFeatures) { features.add(f) }
    } else {
        for (f in splitCsv(featureArg)) { features.add(f) }
    }
    for (f in features) {
        if (!tm.features.contains(f)) {
            println("错误：模板 ${templateName} 不支持特性：${f}")
            return 1
        }
        if (loadFeatureManifest(source, f).isNone()) {
            println("错误：特性不存在：${f}")
            return 1
        }
    }
    let ver = optValue(parsed, "cjxt-version")
    let cjxtVersion = if (ver.isEmpty()) { DEFAULT_CJXT_VERSION } else { ver }
    runPlan(projectName, templateName, features, cjxtVersion, source, parsed)
}

/** add：给已有 cjxt 项目加一个特性（文件 + 依赖 + 接入代码）。 */
func cmdAdd(featureName: String, dir: String, parsed: ParsedArguments): Int64 {
    if (featureName.isEmpty()) {
        println("用法：create-cjxt-app add <feature> [dir]")
        return 2
    }
    let start = if (dir.isEmpty()) { "." } else { dir }
    let infoOpt = detectProject(start)
    if (infoOpt.isNone()) {
        println("错误：在 ${start} 附近找不到 cjxt 项目（需要 cjpm.toml 且 [dependencies] 里有 cjxt）")
        return 1
    }
    let info = infoOpt.getOrThrow()
    let source = makeSource(optValue(parsed, "template-dir"))
    let plan = planAdd(source, info, featureName)
    if (!plan.ok) {
        println("错误：${plan.error}")
        return 1
    }
    let dryRun = parsed.options.contains("dry-run")
    println("项目：${info.projectName}（${info.root}）")
    println("特性：${featureName}")
    for (f in plan.files) {
        let mark = if (f.overwrite) { "~" } else { "+" }
        println("  ${mark} ${f.path}")
    }
    for (s in plan.skipped) {
        println("  = ${s}（已存在，跳过）")
    }
    for (m in plan.manual) {
        println("  手工：${m}")
    }
    if (dryRun) { return 0 }
    applyAdd(info, plan)
    println("已添加特性：${featureName}")
    0
}

public func runCli(args: Array<String>): Int64 {
    let specs: Array<ArgumentSpec> = [
        Full("template", r't', RequiredValue),
        Full("features", r'f', RequiredValue),
        Full("yes", r'y', NoValue),
        Long("cjxt-version", RequiredValue),
        Long("template-dir", RequiredValue),
        Long("dry-run", NoValue),
        Long("force", NoValue),
        Full("help", r'h', NoValue),
        Full("version", r'V', NoValue),
    ]
    var parsed: ParsedArguments
    try {
        parsed = parseArguments(args, specs)
    } catch (e: ArgumentParseException) {
        println("参数解析失败：${e.message}")
        println(usageText())
        return 2
    }
    if (flagPresent(parsed, "help", "h")) {
        println(usageText())
        return 0
    }
    if (flagPresent(parsed, "version", "V")) {
        println("create-cjxt-app ${APP_VERSION}")
        return 0
    }
    let first = if (parsed.nonOptions.size >= 1) { parsed.nonOptions[0] } else { "" }
    if (first == "list-templates") {
        return listTemplates(makeSource(optValue(parsed, "template-dir")))
    }
    if (first == "list-features") {
        return listFeatures(makeSource(optValue(parsed, "template-dir")))
    }
    if (first.isEmpty()) {
        let source = makeSource(optValue(parsed, "template-dir"))
        if (!flagPresent(parsed, "yes", "y")) {
            let terminal = createTerminal()
            if (terminal.isTTY()) {
                return interactiveGenerate("", parsed, source)
            }
        }
        println(usageText())
        return 2
    }
    if (first == "add") {
        let featureName = if (parsed.nonOptions.size >= 2) { parsed.nonOptions[1] } else { "" }
        let dir = if (parsed.nonOptions.size >= 3) { parsed.nonOptions[2] } else { "." }
        return cmdAdd(featureName, dir, parsed)
    }
    generate(first, parsed)
}
