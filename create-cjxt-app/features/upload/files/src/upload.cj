package {{packageName}}

import std.fs.{Directory, Path, remove}
import std.time.*

/** 上传目录清理：每 5 分钟清空一次（公开上传端点别被当长期文件托管）。 */
public func startUploadCleanup(dir: String): Unit {
    spawn {
        while (true) {
            sleep(Duration.minute * 5)
            try {
                for (e in Directory.readFrom(Path(dir))) {
                    if (!e.isDirectory()) {
                        try {
                            remove(Path(dir + "/" + e.name))
                        } catch (_: Exception) {
                            ()
                        }
                    }
                }
            } catch (_: Exception) {
                // 目录不存在/被占用：下一轮再试
            }
        }
    }
}
