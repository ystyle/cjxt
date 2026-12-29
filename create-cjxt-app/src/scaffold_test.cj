package ystyle::create_cjxt_app

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.*
import std.env.*
import std.collection.{ArrayList, HashMap}

/** 内存里的模板源，测试用（不碰文件系统）。 */
class MemorySource <: TemplateSource {
    let files: HashMap<String, String>
    init(files: HashMap<String, String>) { this.files = files }
    public func listFiles(): Array<String> {
        let out = ArrayList<String>()
        for ((k, v) in this.files) { out.add(k) }
        out.toArray()
    }
    public func readText(path: String): String {
        match (this.files.get(path)) {
            case Some(v) => v
            case None => ""
        }
    }
}

func baseSource(): MemorySource {
    let files = HashMap<String, String>()
    files.add("templates/demo/template.toml",
        "name = \"demo\"\ntitle = \"Demo\"\nfeatures = [\"components\"]\ndefault_features = [\"components\"]\n")
    files.add("templates/demo/files/cjpm.toml",
        "name = \"{{packageName}}\"\nversion = \"{{cjxtVersion}}\"\n")
    files.add("templates/demo/files/src/main.cj",
        "package {{packageName}}\nApp()\n    // <cjxt:features>\n    // </cjxt:features>\n    .serve()\n")
    files.add("features/components/feature.toml",
        "name = \"components\"\nwiring = [\".UseComponent()\"]\n")
    files.add("features/components/files/src/extra.cj",
        "package {{packageName}}\n")
    MemorySource(files)
}

func demoRequest(): ScaffoldRequest {
    let req = ScaffoldRequest()
    req.projectName = "my-app"
    req.packageName = "my_app"
    req.templateName = "demo"
    req.features = ArrayList<String>(["components"])
    req.cjxtVersion = "1.2.3"
    req
}

@Test
class ScaffoldTest {
    @TestCase
    func replacesPlaceholdersAndInjectsWiring() {
        let res = buildPlan(baseSource(), demoRequest())
        @Expect(res.ok, true)
        var mainText = ""
        var tomlText = ""
        for (p in res.plans) {
            if (p.path == "src/main.cj") { mainText = p.content }
            if (p.path == "cjpm.toml") { tomlText = p.content }
        }
        @Expect(mainText.contains("package my_app"), true)
        @Expect(mainText.contains(".UseComponent()"), true)
        @Expect(tomlText.contains("name = \"my_app\""), true)
        @Expect(tomlText.contains("version = \"1.2.3\""), true)
        // 特性文件被叠加进来
        var hasExtra = false
        for (p in res.plans) {
            if (p.path == "src/extra.cj") { hasExtra = true }
        }
        @Expect(hasExtra, true)
    }

    @TestCase
    func missingTemplateFails() {
        let req = demoRequest()
        req.templateName = "nope"
        let res = buildPlan(baseSource(), req)
        @Expect(res.ok, false)
        @Expect(res.error.contains("nope"), true)
    }

    @TestCase
    func missingFeatureFails() {
        let req = demoRequest()
        req.features = ArrayList<String>(["nope"])
        let res = buildPlan(baseSource(), req)
        @Expect(res.ok, false)
        @Expect(res.error.contains("nope"), true)
    }

    @TestCase
    func featureFileConflictFails() {
        let files = HashMap<String, String>()
        files.add("templates/demo/files/src/extra.cj", "template version\n")
        files.add("features/components/feature.toml", "name = \"components\"\n")
        files.add("features/components/files/src/extra.cj", "feature version\n")
        let src = MemorySource(files)
        let req = demoRequest()
        let res = buildPlan(src, req)
        @Expect(res.ok, false)
        @Expect(res.error.contains("冲突"), true)
    }

    @TestCase
    func wiringWithoutMarkerFails() {
        let files = HashMap<String, String>()
        files.add("templates/demo/files/src/main.cj", "package x\n")
        files.add("features/components/feature.toml", "name = \"components\"\nwiring = [\".UseComponent()\"]\n")
        let src = MemorySource(files)
        let res = buildPlan(src, demoRequest())
        @Expect(res.ok, false)
        @Expect(res.error.contains("标记"), true)
    }

    @TestCase
    func safePathRules() {
        @Expect(isSafeRelativePath("src/main.cj"), true)
        @Expect(isSafeRelativePath("../evil.cj"), false)
        @Expect(isSafeRelativePath("/etc/passwd"), false)
        @Expect(isSafeRelativePath("a/../b"), false)
        @Expect(isSafeRelativePath(""), false)
        @Expect(isSafeRelativePath("a\\b"), false)
    }

    @TestCase
    func writePlanCreatesDirsAndSkipsExisting() {
        let base = Directory.createTemp(getTempDirectory().toString()).toString()
        try {
            let plans: Array<FilePlan> = [
                FilePlan("src/main.cj", "hello\n"),
                FilePlan("a/b/c.txt", "deep\n"),
            ]
            let first = writePlan(base, plans, false)
            @Expect(first.created.size, 2)
            @Expect(first.skipped.size, 0)
            @Expect(exists(Path(base).join("src/main.cj").toString()), true)
            @Expect(exists(Path(base).join("a/b/c.txt").toString()), true)
            // 再写一次：已存在的跳过（不覆盖用户内容）
            let second = writePlan(base, plans, false)
            @Expect(second.created.size, 0)
            @Expect(second.skipped.size, 2)
            // force 才覆盖
            let third = writePlan(base, plans, true)
            @Expect(third.created.size, 2)
            @Expect(third.skipped.size, 0)
        } finally {
            remove(base, recursive: true)
        }
    }

    @TestCase
    func injectWiringKeepsMarkerBodyAndAppends() {
        let content = "App()\n    // <cjxt:features>\n    // old()\n    // </cjxt:features>\n    .serve()\n"
        let lines = ArrayList<String>([".UseComponent()"])
        match (injectWiring(content, lines)) {
            case Some(out) =>
                @Expect(out.contains(".UseComponent()"), true)
                // 已有内容必须保留（多次 add 不能互相覆盖）
                @Expect(out.contains("old()"), true)
                @Expect(out.contains("// <cjxt:features>"), true)
                @Expect(out.contains("// </cjxt:features>"), true)
            case None => @Fail("expected injected content")
        }
    }

    @TestCase
    func embeddedSourceHasTemplatesAndFeatures() {
        let src = EmbeddedSource()
        let all = src.listFiles()
        var hasMinimal = false
        var hasWeb = false
        var hasComponents = false
        for (p in all) {
            if (p.startsWith("templates/minimal/files/")) { hasMinimal = true }
            if (p.startsWith("templates/web/files/")) { hasWeb = true }
            if (p == "features/components/feature.toml") { hasComponents = true }
        }
        @Expect(hasMinimal, true)
        @Expect(hasWeb, true)
        @Expect(hasComponents, true)
        // 内嵌模板能正常解析
        let tm = loadTemplateManifest(src, "minimal")
        @Expect(tm.isSome(), true)
    }

    @TestCase
    func dotFilesAreMaterialized() {
        let files = HashMap<String, String>()
        files.add("templates/demo/files/__dot__gitignore", "target\n")
        files.add("templates/demo/files/src/main.cj", "package x\n")
        files.add("features/ci/feature.toml", "name = \"ci\"\n")
        files.add("features/ci/files/__dot__github/workflows/ci.yml", "name: ci\n")
        let req = demoRequest()
        req.features = ArrayList<String>(["ci"])
        let res = buildPlan(MemorySource(files), req)
        @Expect(res.ok, true)
        var hasGitignore = false
        var hasWorkflow = false
        for (p in res.plans) {
            if (p.path == ".gitignore") { hasGitignore = true }
            if (p.path == ".github/workflows/ci.yml") { hasWorkflow = true }
        }
        @Expect(hasGitignore, true)
        @Expect(hasWorkflow, true)
    }
}

@Test
class DiskSourceTest {
    @TestCase
    func listsAndReadsFromDisk() {
        let base = Directory.createTemp(getTempDirectory().toString()).toString()
        try {
            Directory.create(Path(base).join("templates/demo/files/src").toString(), recursive: true)
            let f1 = File(Path(base).join("templates/demo/files/src/main.cj").toString(), OpenMode.Write)
            f1.write("x".toArray())
            f1.close()
            let f2 = File(Path(base).join("templates/demo/template.toml").toString(), OpenMode.Write)
            f2.write("name = \"demo\"\n".toArray())
            f2.close()
            let src = DiskSource(base)
            let files = src.listFiles()
            @Expect(files.size, 2)
            @Expect(src.readText("templates/demo/template.toml").contains("demo"), true)
        } finally {
            remove(base, recursive: true)
        }
    }
}
