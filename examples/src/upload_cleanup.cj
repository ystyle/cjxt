package examples

import std.fs.{Directory, Path, remove}
import std.time.*

/// 演示站的上传目录清理：每 5 分钟清空一次。
///
/// 为什么放在示例站而不是框架：保留策略是应用语义（周期、是否保留、按谁保留），
/// 框架只提供 authorize 钩子；演示站是公开的，别让它变成长期文件托管。
func startUploadCleanup(dir: String): Unit {
    spawn {
        while (true) {
            sleep(Duration.minute * 5)
            try {
                let d = Directory.readFrom(Path(dir))
                for (e in d) {
                    if (!e.isDirectory()) {
                        try {
                            remove(Path(dir + "/" + e.name))
                        } catch (_: Exception) {
                            ()
                        }
                    }
                }
            } catch (_: Exception) {
                // 目录不存在/被占用：下一轮再试，别让清理线程退出
            }
        }
    }
}
