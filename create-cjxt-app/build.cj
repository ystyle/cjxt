// cjpm 构建脚本。
//
// 存在的唯一理由：cjpm 的产物名来自**模块名**，而模块名必须是合法标识符（不含连字符），
// 所以 `cjpm install` 只能装出 `create_cjxt_app`。而脚手架的命令名是 `create-cjxt-app`。
//
// 于是 post-build 里额外造一份 `create-cjxt-app` 产物，之后：
//   cjpm install <模块>-<版本> --name create-cjxt-app    → 装出 create-cjxt-app
// 直接用 `--name create-cjxt-app` 而不先造产物会报 "failed to copy binary"。
import std.fs.*
import std.env.*

// 造别名产物：复制而非改名，保留原产物以便 `cjpm run` 仍能按名字找到入口
func productPath(binDir: String): String {
    // 不同 cjpm 版本/工作区形态下产物名可能是 main、包名或 组织::包名
    let candidates = ["main", "create_cjxt_app", "ystyle::create_cjxt_app"]
    for (name in candidates) {
        let p = Path(binDir).join(name).toString()
        if (exists(Path(p))) { return p }
    }
    ""
}

func makeAlias(binDir: String): Unit {
    let product = productPath(binDir)
    let alias = Path(binDir).join("create-cjxt-app").toString()
    if (product == "") {
        return
    }
    // File.create 对已存在的文件会抛异常，重建时必须先删掉旧别名
    removeIfExists(alias)
    let f = File.create(alias)
    f.write(File.readFrom(product))
    f.close()
    // 关键：File.create 默认 0644，不带可执行位会被 install 原样拷走 → 装出来 Permission denied
    FileInfo(alias).setExecutable(true)
}

func stagePostBuild(): Int64 {
    let root = getWorkingDirectory().toString()
    makeAlias(Path(root).join("target/release/bin").toString())
    makeAlias(Path(root).join("target/debug/bin").toString())
    // 在 workspace 根用 `cjpm build -m create-cjxt-app` 构建时，构建脚本 cwd 仍是
    // 成员目录，但产物落在 workspace 根 target/ 下；两边都尝试。
    makeAlias(Path(root).join("../target/release/bin").toString())
    makeAlias(Path(root).join("../target/debug/bin").toString())
    0
}

main(): Int64 {
    // 取命令行**最后**一段作为阶段名：不依赖"是否包含程序名"这一平台差异
    let line = getCommandLine()
    let stage = if (line.size > 0) { line[line.size - 1] } else { "" }
    match (stage) {
        case "post-build" => stagePostBuild()
        case _ => 0
    }
}
