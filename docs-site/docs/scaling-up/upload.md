# 文件上传：鉴权与清理

`App.serveUpload(prefix, dir, authorize: ...)` 注册上传端点。**`authorize` 默认拒绝**——框架不替应用判断"谁该传文件"，不传钩子时上传与预览/下载都返回 403。

```cangjie
App()
    // 例：只允许带登录凭据的请求（按你自己的鉴权方式取会话）
    .serveUpload("/uploads", "uploads", authorize: { ctx =>
        match (ctx.getHeader("Authorization")) {
            case Some(v) => !v.isEmpty()
            case None => false
        }
    })
    .serve()
```

## 呈现方式：源码预览 / 下载，绝不当页面渲染

上传目录**不会**按文件自带的 `Content-Type` 托管：

| 文件 | 响应 |
|---|---|
| 文本类（txt/md/json/log/csv、html/svg、源码…） | `text/plain; charset=utf-8` + `inline`（源码预览，HTML 只显示成字） |
| 其它 | `application/octet-stream` + `attachment`（下载） |
| 任意文件加 `?download=1` | 强制下载 |

两种响应都带 `X-Content-Type-Options: nosniff`，预览另加 `Content-Security-Policy: default-src 'none'; sandbox`。

> 这条是安全默认值：上传的内容不可信，若按 `text/html` 或 `image/svg+xml` 内联，任何能上传的人都能在应用源上执行脚本。

## 保留策略

框架不管清理，由应用决定周期。示例站每 5 分钟清空一次上传目录：

```cangjie
func startUploadCleanup(dir: String): Unit {
    spawn {
        while (true) {
            sleep(Duration.minute * 5)
            // 遍历 dir 删除文件；异常吞掉，下一轮再试
        }
    }
}
```

## 几条约定

- 鉴权同时作用于**上传**与**预览/下载**，不要只挡其中一侧；
- 不要把上传目录再用 `serveStatic` 同源暴露（那会绕开上面的呈现策略）；
- 生产环境建议再加单文件大小与总配额限制（框架的请求体上限只是兜底）。
