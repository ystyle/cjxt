import std.process.*
import ystyle::shx.*

func ensureNative(): Int64 {
    let native = "vendor/cj-tauri/native"
    if (!exists(native)) {
        println("缺少 vendor/cj-tauri，请先执行 cjpm task vendor")
        return 1
    }
    match (getOS()) {
        case OSType.Windows =>
            if (!exists("vendor/cj-tauri/native/libcjtbridge.dll")) {
                sh("build_win.bat", dir: native)
            }
        case OSType.Linux =>
            if (!exists("vendor/cj-tauri/native/libcjtbridge.so")) {
                sh("bash ./build_linux.sh", dir: native)
            }
        case _ =>
            println("当前平台暂不支持自动构建 cj-tauri native 桥")
            return 1
    }
    0
}

main(): Int64 {
    match (Process.current.arguments[0]) {
        case "pre-build" => ensureNative()
        case _ => 0
    }
}
