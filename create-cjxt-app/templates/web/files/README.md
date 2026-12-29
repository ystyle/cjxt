# {{projectName}}

用 [cjxt](https://atomgit.com/ystyle/cjxt) 创建的多页应用。

## 运行

```shell
cjpm build
./target/release/bin/main
```

浏览器打开 http://localhost:8080。

## 目录

- `src/main.cj`：App 装配、CSS 模块
- `src/pages.cj`：`@Page` 路由页面
- `src/style.css`：页面样式（`@importCSS` 生成 scoped 类名）
