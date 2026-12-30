# 快速开始

本指南带你用 `create-cjxt-app` 脚手架创建一个 cjxt 项目并运行起来。

## 前提

安装仓颉：从 [https://cangjie-lang.cn/download](https://cangjie-lang.cn/download) 下载安装。

安装 stdx：从 [https://atomgit.com/cangjie/cangjie_stdx](https://atomgit.com/cangjie/cangjie_stdx) 下载并配置环境变量：

```bash
export CANGJIE_STDX_PATH="/path/to/stdx/版本号/平台/static/stdx"
# 例如：
# export CANGJIE_STDX_PATH="/home/user/.config/cjvs/stdx/1.1.0/linux_x86_64_cjnative/static/stdx"
```

学习仓颉：参考 [https://cangjie-lang.cn/docs](https://cangjie-lang.cn/docs)。

## 安装脚手架

```bash
cjpm install ystyle::create_cjxt_app-0.1.2 --name create-cjxt-app
```

> 仓颉包名不能包含连字符，源码包名是 `ystyle::create_cjxt_app`；`--name create-cjxt-app` 指定安装后的命令名。版本号写具体版本（当前为 `0.1.2`），不要省略。

## 创建项目

```bash
create-cjxt-app my-app
```

不带参数会进入交互向导（↑↓ 选择 / 空格勾选 / 回车确认 / Esc 取消）。也可以直接指定参数：

```bash
# 最小项目
create-cjxt-app my-app --template minimal --yes

# 多页应用 + 组件库 + 常用特性
create-cjxt-app my-app --template web --features components,docker,ci,test --yes

# 只查看将生成的文件
create-cjxt-app my-app --template web --yes --dry-run
```

可用模板：

| 模板 | 说明 |
|---|---|
| `minimal` | 单页 Counter，核心 DSL，最少依赖 |
| `web` | 多页路由 + CSS 模块 + 组件库 |
| `showcase` | 组件演示页 |
| `mcp` | MCP 端点 `/mcp` + cjxt 控制台同端口 |
| `charts` | cjxt-charts 图表示例（折线/柱状/饼图/散点） |
| `desktop` | cj-tauri 桌面应用（cjpm-task 拉取 vendor） |

可用特性：

| 特性 | 说明 |
|---|---|
| `components` | 引入组件库样式（`UseComponent()`） |
| `auth` | 登录鉴权接入示例 |
| `upload` | 文件上传接入示例 |
| `mcp` | 给已有项目添加 MCP 端点（`add` 用） |
| `docker` | Dockerfile 与 `.dockerignore` |
| `ci` | GitHub Actions CI |
| `test` | 测试示例 |

查看可用项：

```bash
create-cjxt-app list-templates
create-cjxt-app list-features
```

> 生成项目默认依赖当前 cjxt 版本（1.7.0）；可用 `--cjxt-version <ver>` 覆盖。完整选项见 [create-cjxt-app README](https://atomgit.com/ystyle/cjxt/tree/master/create-cjxt-app)。

## 运行项目

```bash
cd my-app
cjpm build
./target/release/bin/main
```

浏览器打开 `http://localhost:8080`。

## 给已有项目添加特性

在已有 cjxt 项目目录内运行：

```bash
# 添加 auth 特性（文件 + 依赖 + 接入代码）
create-cjxt-app add auth

# 指定项目目录，并先 dry-run 查看计划
create-cjxt-app add docker ./my-app --dry-run
```

## 手动创建（不使用脚手架）

如果希望手动控制项目结构：

```bash
mkdir cjxt-demo
cd cjxt-demo
cjpm init
```

编辑 `cjpm.toml`，添加依赖：

```toml
[dependencies]
cjxt = "1.7.0"
```

`src/main.cj`：

```cangjie
package demo

import cjxt.*
import cjxt.macros.*

@Page["/"]
class Counter <: Component {
    var count = Signal<Int64>(0)

    public func render(): IComponent {
        div([
            h1([text("cjxt Demo")]),
            p([text("计数: ${this.count.get()}")]),
            button(text("+1")).onClick({ ctx =>
                this.count.update({ v => v + 1 })
                PatchResult.ReRender
            }),
            button(text("-1")).onClick({ ctx =>
                this.count.update({ v => v - 1 })
                PatchResult.ReRender
            }),
        ])
    }
}

main() {
    App()
        .configure(AppConfig(title: "cjxt Demo"))
        .serve()
}
```

编译运行：

```bash
cjpm build
./target/release/bin/main
```

## 完整示例

组件库 Showcase 和更多用法参考 [examples 目录](https://atomgit.com/ystyle/cjxt/tree/master/examples)。
