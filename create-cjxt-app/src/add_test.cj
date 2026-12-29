package ystyle::create_cjxt_app

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.*
import std.env.*
import std.io.*
import std.collection.{ArrayList, HashMap}

func writeTextFile(path: String, text: String): Unit {
    let f = File(path, OpenMode.Write)
    f.write(text.toArray())
    f.close()
}

func makeProjectDir(withMarkers: Bool, withCjxt: Bool): String {
    let base = Directory.createTemp(getTempDirectory().toString()).toString()
    Directory.create(Path(base).join("src").toString(), recursive: true)
    var depLine = "  other = \"1.0.0\"\n"
    if (withCjxt) { depLine = "  cjxt = \"1.7.0\"\n" }
    let toml = "[package]\n  name = \"demo_app\"\n  organization = \"acme\"\n  version = \"0.1.0\"\n\n[dependencies]\n" + depLine + "\n[target.x86_64-unknown-linux-gnu]\n  link-option = \"\"\n"
    writeTextFile(Path(base).join("cjpm.toml").toString(), toml)
    var mainText = "package acme::demo_app\n\nimport cjxt.*\n\nmain() {\n    App()\n"
    if (withMarkers) {
        mainText = mainText + "        // <cjxt:features>\n        // </cjxt:features>\n"
    }
    mainText = mainText + "        .serve()\n}\n"
    writeTextFile(Path(base).join("src/main.cj").toString(), mainText)
    base
}

func addSource(): MemorySource {
    let files = HashMap<String, String>()
    files.add("features/extra/feature.toml",
        "name = \"extra\"\nwiring = [\".extra()\"]\ndeps = [\"mcp = \\\"2.3.18\\\"\"]\n")
    files.add("features/extra/files/src/extra.cj", "package {{packageName}}\n")
    MemorySource(files)
}

@Test
class AddTest {
    @TestCase
    func detectsCjxtProject() {
        let base = makeProjectDir(true, true)
        try {
            let info = detectProject(base)
            @Expect(info.isSome(), true)
            let i = info.getOrThrow()
            @Expect(i.projectName, "demo_app")
            @Expect(i.packageName, "acme::demo_app")
            @Expect(i.cjxtVersion, "1.7.0")
            @Expect(i.hasMarkers, true)
        } finally {
            remove(base, recursive: true)
        }
    }

    @TestCase
    func rejectsNonCjxtProject() {
        let base = makeProjectDir(true, false)
        try {
            @Expect(detectProject(base).isNone(), true)
        } finally {
            remove(base, recursive: true)
        }
    }

    @TestCase
    func insertDependencyAppendsAndIsIdempotent() {
        let text = "[package]\n  name = \"x\"\n\n[dependencies]\n  cjxt = \"1.7.0\"\n\n[target.x86_64-unknown-linux-gnu]\n  link-option = \"\"\n"
        let out = insertDependency(text, "mcp", "mcp = \"2.3.18\"")
        @Expect(out.contains("mcp = \"2.3.18\""), true)
        // 插在 [dependencies] 段内、下一个段头之前
        let idxDeps = out.indexOf("[dependencies]")
        let idxMcp = out.indexOf("mcp = \"2.3.18\"")
        let idxTarget = out.indexOf("[target.x86_64-unknown-linux-gnu]")
        @Expect(idxDeps.getOrThrow() < idxMcp.getOrThrow(), true)
        @Expect(idxMcp.getOrThrow() < idxTarget.getOrThrow(), true)
        // 已有键不重复插入
        let again = insertDependency(out, "mcp", "mcp = \"2.3.18\"")
        @Expect(again, out)
    }

    @TestCase
    func planAddInjectsWiringAndDeps() {
        let base = makeProjectDir(true, true)
        try {
            let info = detectProject(base).getOrThrow()
            let plan = planAdd(addSource(), info, "extra")
            @Expect(plan.ok, true)
            var hasExtraFile = false
            var hasMainChange = false
            var hasTomlChange = false
            for (f in plan.files) {
                if (f.path == "src/extra.cj") {
                    hasExtraFile = true
                    @Expect(f.content.contains("package acme::demo_app"), true)
                }
                if (f.path == "src/main.cj") {
                    hasMainChange = true
                    @Expect(f.content.contains(".extra()"), true)
                }
                if (f.path == "cjpm.toml") {
                    hasTomlChange = true
                    @Expect(f.content.contains("mcp = \"2.3.18\""), true)
                }
            }
            @Expect(hasExtraFile, true)
            @Expect(hasMainChange, true)
            @Expect(hasTomlChange, true)
            // 写盘
            applyAdd(info, plan)
            @Expect(exists(Path(base).join("src/extra.cj").toString()), true)
            // 再跑一次：全部幂等（没有新文件、没有 main/toml 修改）
            let info2 = detectProject(base).getOrThrow()
            let plan2 = planAdd(addSource(), info2, "extra")
            @Expect(plan2.ok, true)
            @Expect(plan2.files.size, 0)
            @Expect(plan2.skipped.size, 1)
        } finally {
            remove(base, recursive: true)
        }
    }

    @TestCase
    func planAddWithoutMarkersGivesManualSteps() {
        let base = makeProjectDir(false, true)
        try {
            let info = detectProject(base).getOrThrow()
            @Expect(info.hasMarkers, false)
            let plan = planAdd(addSource(), info, "extra")
            @Expect(plan.ok, true)
            var touchedMain = false
            for (f in plan.files) {
                if (f.path == "src/main.cj") { touchedMain = true }
            }
            @Expect(touchedMain, false)
            @Expect(plan.manual.size > 0, true)
            @Expect(plan.manual[0].contains(".extra()"), true)
        } finally {
            remove(base, recursive: true)
        }
    }

    @TestCase
    func twoAddsKeepBothWirings() {
        let base = makeProjectDir(true, true)
        try {
            let info = detectProject(base).getOrThrow()
            applyAdd(info, planAdd(addSource(), info, "extra"))
            let files = HashMap<String, String>()
            files.add("features/second/feature.toml", "name = \"second\"\nwiring = [\".second()\"]\n")
            let info2 = detectProject(base).getOrThrow()
            let plan2 = planAdd(MemorySource(files), info2, "second")
            @Expect(plan2.ok, true)
            applyAdd(info2, plan2)
            let mainText = readTextFile(Path(base).join("src/main.cj").toString())
            @Expect(mainText.contains(".extra()"), true)
            @Expect(mainText.contains(".second()"), true)
        } finally {
            remove(base, recursive: true)
        }
    }

    @TestCase
    func addMcpFeatureInsertsDepsAndFiles() {
        let base = makeProjectDir(true, true)
        try {
            let info = detectProject(base).getOrThrow()
            let plan = planAdd(EmbeddedSource(), info, "mcp")
            @Expect(plan.ok, true)
            var hasDistributor = false
            var tomlText = ""
            for (f in plan.files) {
                if (f.path == "src/mcp_distributor.cj") { hasDistributor = true }
                if (f.path == "cjpm.toml") { tomlText = f.content }
            }
            @Expect(hasDistributor, true)
            @Expect(tomlText.contains("mcp = \"2.4.0\""), true)
            @Expect(tomlText.contains("jsonvalue = \"1.1.1\""), true)
            @Expect(tomlText.contains("tang = \"1.0.6\""), true)
            // 接入需要改 serve() 装配，不能自动插 → 必须有手工步骤
            @Expect(plan.manual.size > 0, true)
        } finally {
            remove(base, recursive: true)
        }
    }

    @TestCase
    func planAddUnknownFeatureFails() {
        let base = makeProjectDir(true, true)
        try {
            let info = detectProject(base).getOrThrow()
            let plan = planAdd(addSource(), info, "nope")
            @Expect(plan.ok, false)
            @Expect(plan.error.contains("nope"), true)
        } finally {
            remove(base, recursive: true)
        }
    }
}
