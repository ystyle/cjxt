package ystyle::create_cjxt_app

import embed.*
import embed.macros.*
import std.collection.{ArrayList, HashMap}
import std.fs.*
import std.io.*
import std.sort.sort

/**
 * 模板数据来源。
 *
 * 发布形态用内嵌（@EmbedDir，随二进制分发，不依赖外部目录）；开发时用
 * `--template-dir` 指向磁盘上的模块目录，改模板无需重新编译。
 * 路径约定：`templates/<name>/files/...`、`features/<name>/feature.toml`。
 */
public interface TemplateSource {
    func listFiles(): Array<String>
    func readText(path: String): String
}

let EMBED_TEMPLATES: EmbedFS = @EmbedDir("templates")
let EMBED_FEATURES: EmbedFS = @EmbedDir("features")

public class EmbeddedSource <: TemplateSource {
    public init() {}
    public func listFiles(): Array<String> {
        let out = ArrayList<String>()
        for (f in EMBED_TEMPLATES.readDir(Path("templates"))) {
            out.add(f.stat().path)
        }
        for (f in EMBED_FEATURES.readDir(Path("features"))) {
            out.add(f.stat().path)
        }
        out.toArray()
    }
    public func readText(path: String): String {
        try {
            String.fromUtf8(EMBED_TEMPLATES.readFile(path))
        } catch (e: Exception) {
            try {
                String.fromUtf8(EMBED_FEATURES.readFile(path))
            } catch (e2: Exception) {
                ""
            }
        }
    }
}

func normalizeDir(p: String): String {
    var s = p
    while (s.size > 1 && (s.endsWith("/") || s.endsWith("\\"))) {
        s = s[0..s.size - 1]
    }
    s
}

// Directory.walk 只遍历一层（不递归），要自己往下走
func walkFiles(base: Path, relPrefix: String, out: ArrayList<String>): Unit {
    Directory.walk(base, { f =>
        let name = f.path.fileName
        let childRel = if (relPrefix.isEmpty()) { name } else { relPrefix + "/" + name }
        if (f.isDirectory()) {
            walkFiles(f.path, childRel, out)
        } else {
            out.add(childRel)
        }
        return true
    })
}

public class DiskSource <: TemplateSource {
    let root: String
    public init(root: String) { this.root = root }
    public func listFiles(): Array<String> {
        let out = ArrayList<String>()
        for (sub in ["templates", "features"]) {
            let base = Path(this.root).join(sub)
            if (!exists(base)) { continue }
            let rels = ArrayList<String>()
            walkFiles(base, "", rels)
            for (r in rels) {
                out.add(sub + "/" + r)
            }
        }
        out.toArray()
    }
    public func readText(path: String): String {
        let full = Path(this.root).join(path)
        if (!exists(full)) { return "" }
        let f = File(full, OpenMode.Read)
        let text = readString(f)
        f.close()
        text
    }
}

/** 生成一个项目所需的全部输入。 */
public class ScaffoldRequest {
    public var projectName: String = ""
    public var packageName: String = ""
    public var templateName: String = ""
    public var features: ArrayList<String> = ArrayList<String>()
    public var cjxtVersion: String = DEFAULT_CJXT_VERSION
    public init() {}
}

/** 一条待写入的文件（路径为相对项目根）。 */
public class FilePlan {
    public let path: String
    public let content: String
    public init(path: String, content: String) {
        this.path = path
        this.content = content
    }
}

/** 生成计划的成功/失败结果（失败带可读原因，不抛异常）。 */
public class PlanResult {
    public let ok: Bool
    public let error: String
    public let plans: ArrayList<FilePlan>
    init(ok: Bool, error: String, plans: ArrayList<FilePlan>) {
        this.ok = ok
        this.error = error
        this.plans = plans
    }
    public static func success(plans: ArrayList<FilePlan>): PlanResult {
        PlanResult(true, "", plans)
    }
    public static func failure(msg: String): PlanResult {
        PlanResult(false, msg, ArrayList<FilePlan>())
    }
}

public class WriteResult {
    public let created: ArrayList<String> = ArrayList<String>()
    public let skipped: ArrayList<String> = ArrayList<String>()
    public init() {}
}

/** 全部模板名（排序后）。 */
public func listTemplateNames(source: TemplateSource): ArrayList<String> {
    let names = ArrayList<String>()
    let prefix = "templates/"
    let suffix = "/template.toml"
    for (p in source.listFiles()) {
        if (p.startsWith(prefix) && p.endsWith(suffix) && p.size > prefix.size + suffix.size) {
            names.add(p[prefix.size..p.size - suffix.size])
        }
    }
    sort<String>(names)
    names
}

/** 全部特性名（排序后）。 */
public func listFeatureNames(source: TemplateSource): ArrayList<String> {
    let names = ArrayList<String>()
    let prefix = "features/"
    let suffix = "/feature.toml"
    for (p in source.listFiles()) {
        if (p.startsWith(prefix) && p.endsWith(suffix) && p.size > prefix.size + suffix.size) {
            names.add(p[prefix.size..p.size - suffix.size])
        }
    }
    sort<String>(names)
    names
}

public func loadTemplateManifest(source: TemplateSource, name: String): ?TemplateManifest {
    let text = source.readText("templates/${name}/template.toml")
    if (text.isEmpty()) { return None }
    let m = parseTemplateManifest(text)
    if (m.name.isEmpty()) { m.name = name }
    Some(m)
}

public func loadFeatureManifest(source: TemplateSource, name: String): ?FeatureManifest {
    let text = source.readText("features/${name}/feature.toml")
    if (text.isEmpty()) { return None }
    let m = parseFeatureManifest(text)
    if (m.name.isEmpty()) { m.name = name }
    Some(m)
}

/** 把模板占位符替换成项目实际值。 */
public func renderTemplate(text: String, req: ScaffoldRequest): String {
    text.replace("{{projectName}}", req.projectName)
        .replace("{{packageName}}", req.packageName)
        .replace("{{cjxtVersion}}", req.cjxtVersion)
}

func leadingWhitespace(line: String): String {
    var i = 0
    while (i < line.size) {
        let c = line[i]
        if (c == UInt8(0x20) || c == UInt8(0x09)) { i = i + 1 } else { break }
    }
    line[0..i]
}

/**
 * 把特性接入代码追加到 `// <cjxt:features>` 与 `// </cjxt:features>` 之间。
 *
 * 标记之间已有的内容保留（add 多次时不能把之前加的特性覆盖掉），新行追加在其后；
 * 找不到标记返回 None——调用方据此报错，而不是悄悄生成一个没接上特性的项目。
 */
public func injectWiring(content: String, lines: ArrayList<String>): ?String {
    let beginMarker = "// <cjxt:features>"
    let endMarker = "// </cjxt:features>"
    let src = content.split("\n")
    let out = ArrayList<String>()
    var inserted = false
    var i = 0
    while (i < src.size) {
        let line = src[i]
        if (line.trimAscii() == beginMarker) {
            out.add(line)
            let indent = leadingWhitespace(line)
            i = i + 1
            // 保留标记之间已有的内容：add 多次时不能把之前加的特性覆盖掉
            while (i < src.size && src[i].trimAscii() != endMarker) {
                out.add(src[i])
                i = i + 1
            }
            for (w in lines) {
                out.add(indent + "    " + w)
            }
            if (i < src.size) {
                out.add(src[i])
                i = i + 1
            }
            inserted = true
            continue
        }
        out.add(line)
        i = i + 1
    }
    if (!inserted) { return None }
    Some(String.join(out.toArray(), delimiter: "\n"))
}

/** 路径必须落在项目根内：拒绝绝对路径、`.`/`..` 段与反斜杠。 */
public func isSafeRelativePath(path: String): Bool {
    if (path.isEmpty()) { return false }
    if (path.startsWith("/") || path.startsWith("\\")) { return false }
    for (seg in path.split("/")) {
        if (seg.isEmpty() || seg == "." || seg == "..") { return false }
        if (seg.contains("\\")) { return false }
    }
    true
}

/**
 * cjpm bundle 会过滤点文件/点目录；模板里用 `__dot__` 前缀存放（如
 * `__dot__gitignore`、`__dot__github`），生成时还原为 `.gitignore`、`.github`。
 * 磁盘模板里若直接写真实点文件也原样保留。
 */
public func materializeTemplatePath(path: String): String {
    let out = ArrayList<String>()
    for (seg in path.split("/")) {
        if (seg.startsWith("__dot__")) {
            out.add("." + seg[7..seg.size])
        } else {
            out.add(seg)
        }
    }
    String.join(out.toArray(), delimiter: "/")
}

/**
 * 计算要生成的文件：模板 files/ + 各特性 files/ 叠加，替换占位符，注入特性接入代码。
 * 不写盘、不改动文件系统，结果可被 dry-run 与测试直接断言。
 */
public func buildPlan(source: TemplateSource, req: ScaffoldRequest): PlanResult {
    let files = HashMap<String, String>()
    let order = ArrayList<String>()
    let all = source.listFiles()

    let prefix = "templates/${req.templateName}/files/"
    for (p in all) {
        if (p.startsWith(prefix)) {
            let rel = materializeTemplatePath(p[prefix.size..p.size])
            if (rel.isEmpty()) { continue }
            if (!isSafeRelativePath(rel)) { return PlanResult.failure("非法模板文件路径：${rel}") }
            files.add(rel, source.readText(p))
            order.add(rel)
        }
    }
    if (order.isEmpty()) {
        return PlanResult.failure("模板不存在或没有文件：${req.templateName}")
    }

    let wiring = ArrayList<String>()
    for (f in req.features) {
        let fmOpt = loadFeatureManifest(source, f)
        if (fmOpt.isNone()) {
            return PlanResult.failure("特性不存在：${f}")
        }
        let fm = fmOpt.getOrThrow()
        for (w in fm.wiring) { wiring.add(w) }
        let fprefix = "features/${f}/files/"
        for (p in all) {
            if (p.startsWith(fprefix)) {
                let rel = materializeTemplatePath(p[fprefix.size..p.size])
                if (rel.isEmpty()) { continue }
                if (!isSafeRelativePath(rel)) { return PlanResult.failure("非法特性文件路径：${rel}") }
                if (files.contains(rel)) {
                    return PlanResult.failure("特性 ${f} 的文件与已有文件冲突：${rel}")
                }
                files.add(rel, source.readText(p))
                order.add(rel)
            }
        }
    }

    let plans = ArrayList<FilePlan>()
    for (rel in order) {
        var content = renderTemplate(files[rel], req)
        if (rel == "src/main.cj" && wiring.size > 0) {
            let injected = injectWiring(content, wiring)
            if (injected.isNone()) {
                return PlanResult.failure("模板的 src/main.cj 缺少 // <cjxt:features> 标记，无法注入特性代码")
            }
            content = injected.getOrThrow()
        }
        plans.add(FilePlan(rel, content))
    }
    PlanResult.success(plans)
}

/** 按计划写盘；已存在且未 force 的文件跳过（不覆盖用户内容）。 */
public func writePlan(root: String, plans: Array<FilePlan>, force: Bool): WriteResult {
    let res = WriteResult()
    for (p in plans) {
        if (!isSafeRelativePath(p.path)) { continue }
        let target = Path(root).join(p.path).toString()
        if (exists(target) && !force) {
            res.skipped.add(p.path)
            continue
        }
        let parent = Path(target).parent.toString()
        if (!parent.isEmpty() && !exists(parent)) {
            Directory.create(parent, recursive: true)
        }
        let f = File(target, OpenMode.Write)
        f.write(p.content.toArray())
        f.close()
        res.created.add(p.path)
    }
    res
}
