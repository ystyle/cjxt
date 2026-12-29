package ystyle::create_cjxt_app

import std.collection.ArrayList
import std.fs.*
import std.io.*
import tomlcj.*

/** 检测到的 cjxt 项目信息（`add` 用）。 */
public class ProjectInfo {
    public var root: String = ""
    public var projectName: String = ""
    /** 完整包名：organization 非空时是 `org::name`。 */
    public var packageName: String = ""
    public var cjxtVersion: String = ""
    public var tomlText: String = ""
    public var mainText: String = ""
    public var hasMarkers: Bool = false
    public init() {}
}

/** `add` 计划里的一条写操作。overwrite=true 表示对已有文件的受控修改（cjpm.toml / main.cj）。 */
public class AddFile {
    public let path: String
    public let content: String
    public let overwrite: Bool
    public init(path: String, content: String, overwrite: Bool) {
        this.path = path
        this.content = content
        this.overwrite = overwrite
    }
}

public class AddPlan {
    public let ok: Bool
    public let error: String
    public let files: ArrayList<AddFile>
    public let skipped: ArrayList<String>
    public let manual: ArrayList<String>
    init(ok: Bool, error: String, files: ArrayList<AddFile>, skipped: ArrayList<String>, manual: ArrayList<String>) {
        this.ok = ok
        this.error = error
        this.files = files
        this.skipped = skipped
        this.manual = manual
    }
    public static func failure(msg: String): AddPlan {
        AddPlan(false, msg, ArrayList<AddFile>(), ArrayList<String>(), ArrayList<String>())
    }
}

/** 从 startDir 向上找最近的 cjpm.toml 所在目录。 */
public func findProjectRoot(startDir: String): ?String {
    var cur = if (startDir.isEmpty()) { "." } else { startDir }
    var depth = 0
    while (depth < 16) {
        let cand = Path(cur).join("cjpm.toml").toString()
        if (exists(cand)) { return Some(cur) }
        let parent = Path(cur).parent.toString()
        if (parent.isEmpty() || parent == cur) { break }
        cur = parent
        depth = depth + 1
    }
    None
}

func readTextFile(path: String): String {
    let f = File(path, OpenMode.Read)
    let s = readString(f)
    f.close()
    s
}

func tomlSubObject(obj: TomlObject, key: String): ?TomlObject {
    match (obj.get(key)) {
        case Some(tv) =>
            try {
                Some(tv.asObject())
            } catch (e: Exception) {
                None
            }
        case None => None
    }
}

/**
 * 识别 cjxt 项目：有 cjpm.toml、能解析出包名、[dependencies] 里有 cjxt。
 * 不满足（不是 cjxt 项目）返回 None。
 */
public func detectProject(startDir: String): ?ProjectInfo {
    let rootOpt = findProjectRoot(startDir)
    if (rootOpt.isNone()) { return None }
    let root = rootOpt.getOrThrow()
    let tomlPath = Path(root).join("cjpm.toml").toString()
    if (!exists(tomlPath)) { return None }
    let text = readTextFile(tomlPath)
    let objOpt = parseTomlObject(text.toArray())
    if (objOpt.isNone()) { return None }
    let obj = objOpt.getOrThrow()
    let pkgOpt = tomlSubObject(obj, "package")
    if (pkgOpt.isNone()) { return None }
    let pkg = pkgOpt.getOrThrow()
    let name = readStr(pkg, "name")
    if (name.isEmpty()) { return None }
    let org = readStr(pkg, "organization")
    let depsOpt = tomlSubObject(obj, "dependencies")
    if (depsOpt.isNone()) { return None }
    let deps = depsOpt.getOrThrow()
    if (deps.get("cjxt").isNone()) { return None }

    let info = ProjectInfo()
    info.root = root
    info.tomlText = text
    info.projectName = name
    info.packageName = if (org.isEmpty()) { name } else { org + "::" + name }
    let ver = readStr(deps, "cjxt")
    info.cjxtVersion = if (ver.isEmpty()) { DEFAULT_CJXT_VERSION } else { ver }
    let mainPath = Path(root).join("src/main.cj").toString()
    if (exists(mainPath)) {
        info.mainText = readTextFile(mainPath)
        info.hasMarkers = info.mainText.contains("// <cjxt:features>")
    }
    Some(info)
}

func depKeyOf(line: String): String {
    let t = line.trimAscii()
    if (t.isEmpty() || t.startsWith("#")) { return "" }
    match (t.indexOf("=")) {
        case Some(idx) =>
            var k = t[0..idx].trimAscii()
            if (k.size >= 2 && k.startsWith("\"") && k.endsWith("\"")) {
                k = k[1..k.size - 1]
            }
            k
        case None => ""
    }
}

func depNameOf(depLine: String): String {
    match (depLine.indexOf("=")) {
        case Some(idx) => depLine[0..idx].trimAscii().replace("\"", "")
        case None => ""
    }
}

func hasDependency(tomlText: String, depName: String): Bool {
    var inDeps = false
    for (line in tomlText.split("\n")) {
        let t = line.trimAscii()
        if (t.startsWith("[") && t.endsWith("]")) {
            inDeps = t == "[dependencies]"
            continue
        }
        if (inDeps && depKeyOf(line) == depName) { return true }
    }
    false
}

/**
 * 在 [dependencies] 段内追加一行依赖，保留原文件注释与排版；已有该键则原样返回。
 * 没有 [dependencies] 段时在末尾新建。
 */
public func insertDependency(tomlText: String, depName: String, depLine: String): String {
    if (hasDependency(tomlText, depName)) { return tomlText }
    let lines = tomlText.split("\n")
    let out = ArrayList<String>()
    var inserted = false
    var i = 0
    while (i < lines.size) {
        let line = lines[i]
        if (line.trimAscii() == "[dependencies]") {
            out.add(line)
            i = i + 1
            while (i < lines.size) {
                let lt = lines[i].trimAscii()
                if (lt.startsWith("[") && lt.endsWith("]")) { break }
                out.add(lines[i])
                i = i + 1
            }
            out.add(depLine)
            inserted = true
            continue
        }
        out.add(line)
        i = i + 1
    }
    if (!inserted) {
        if (out.size > 0 && !out[out.size - 1].trimAscii().isEmpty()) { out.add("") }
        out.add("[dependencies]")
        out.add(depLine)
    }
    String.join(out.toArray(), delimiter: "\n")
}

/**
 * 给已有项目加一个特性：特性文件 + cjpm.toml 依赖 + main.cj 接入代码。
 *
 * - 已存在的文件跳过（不覆盖用户内容）；cjpm.toml / main.cj 的修改走 overwrite 的受控写入
 * - 接入代码优先插到 `// <cjxt:features>` 标记处；没有标记只给手工步骤，不改用户源码
 * - 已在 main.cj 里的 wiring 行不重复插入（幂等）
 */
public func planAdd(source: TemplateSource, info: ProjectInfo, featureName: String): AddPlan {
    let fmOpt = loadFeatureManifest(source, featureName)
    if (fmOpt.isNone()) {
        return AddPlan.failure("特性不存在：${featureName}")
    }
    let fm = fmOpt.getOrThrow()
    let files = ArrayList<AddFile>()
    let skipped = ArrayList<String>()
    let manual = ArrayList<String>()

    let req = ScaffoldRequest()
    req.projectName = info.projectName
    req.packageName = info.packageName
    req.cjxtVersion = info.cjxtVersion

    let prefix = "features/${featureName}/files/"
    for (p in source.listFiles()) {
        if (p.startsWith(prefix)) {
            let rel = p[prefix.size..p.size]
            if (rel.isEmpty()) { continue }
            if (!isSafeRelativePath(rel)) { return AddPlan.failure("非法特性文件路径：${rel}") }
            let target = Path(info.root).join(rel).toString()
            if (exists(target)) {
                skipped.add(rel)
                continue
            }
            files.add(AddFile(rel, renderTemplate(source.readText(p), req), false))
        }
    }

    if (fm.wiring.size > 0) {
        let toAdd = ArrayList<String>()
        for (w in fm.wiring) {
            if (!info.mainText.contains(w)) { toAdd.add(w) }
        }
        if (toAdd.size > 0) {
            if (info.hasMarkers) {
                let injected = injectWiring(info.mainText, toAdd)
                if (injected.isSome()) {
                    files.add(AddFile("src/main.cj", injected.getOrThrow(), true))
                } else {
                    manual.add("在 src/main.cj 的 App() 链上加入：${String.join(toAdd.toArray(), delimiter: " ")}")
                }
            } else {
                manual.add("在 src/main.cj 的 App() 链上加入：${String.join(toAdd.toArray(), delimiter: " ")}")
            }
        }
    }

    var tomlText = info.tomlText
    for (dep in fm.deps) {
        let depName = depNameOf(dep)
        if (depName.isEmpty()) { continue }
        tomlText = insertDependency(tomlText, depName, dep.trimAscii())
    }
    if (tomlText != info.tomlText) {
        files.add(AddFile("cjpm.toml", tomlText, true))
    }

    for (m in fm.manual) { manual.add(m) }
    AddPlan(true, "", files, skipped, manual)
}

/** 执行 add 计划（写盘）。 */
public func applyAdd(info: ProjectInfo, plan: AddPlan): Unit {
    for (f in plan.files) {
        let target = Path(info.root).join(f.path).toString()
        if (exists(target) && !f.overwrite) { continue }
        let parent = Path(target).parent.toString()
        if (!parent.isEmpty() && !exists(parent)) {
            Directory.create(parent, recursive: true)
        }
        let fh = File(target, OpenMode.Write)
        fh.write(f.content.toArray())
        fh.close()
    }
}
