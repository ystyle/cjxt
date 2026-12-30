# create-cjxt-app

[cjxt](https://atomgit.com/ystyle/cjxt) 应用脚手架：模板 + 特性组合，对标 create-vue / create-vite。

> 当前阶段：**M3**（M0 模板引擎 + M1 交互向导 TUI + M2 `add` 命令 + M3 showcase/mcp 模板）。

## 安装

```shell
cjpm install ystyle::create_cjxt_app-0.1.2 --name create-cjxt-app
# 或从源码安装
cjpm install --path <本仓>/create-cjxt-app --root ~/.cjpm --name create-cjxt-app
```

> 版本号写具体版本（当前为 `0.1.2`），不要省略。模块名必须是合法标识符（只能叫 `create_cjxt_app`），不能含连字符；`build.cj` 的
> `post-build` 钩子会额外产出 `create-cjxt-app` 别名产物，安装时用 `--name create-cjxt-app`
> 选取它（与 `cjpm-ws` 同一套做法）。

## 用法

```shell
# 交互向导（终端里直接跑，↑↓ 选择 / 空格勾选 / 回车确认 / Esc 取消）
create-cjxt-app
create-cjxt-app my-app

# 生成项目（非交互）
create-cjxt-app my-app --template minimal --yes
create-cjxt-app my-app --template web --features components,docker,ci,test --yes

# 只看将生成的文件
create-cjxt-app my-app --template web --yes --dry-run

# 查看可用模板 / 特性
create-cjxt-app list-templates
create-cjxt-app list-features

# 给已有 cjxt 项目加特性（文件 + 依赖 + 接入代码；先 --dry-run 看计划）
create-cjxt-app add auth
create-cjxt-app add docker ./my-app --dry-run
```

选项：

| 选项 | 说明 |
|---|---|
| `-t, --template <name>` | 模板：`minimal` / `web` / `showcase` / `mcp` / `charts` / `desktop` |
| `-f, --features <a,b,c>` | 特性列表（逗号分隔；默认取模板的 `default_features`） |
| `-y, --yes` | 使用默认值（不指定 `--template` 时用 `minimal`） |
| `--cjxt-version <ver>` | 覆盖 `cjxt` 依赖版本（默认内置 `DEFAULT_CJXT_VERSION`） |
| `--template-dir <dir>` | 从磁盘目录读取 `templates/` 与 `features/`（开发用） |
| `--dry-run` | 只打印将生成的文件 |
| `--force` | 目标目录已有同名文件时允许覆盖 |
| `-h, --help` / `-V, --version` | 帮助 / 版本 |

## 模板与特性

- 模板：`minimal`（单页 Counter）、`web`（多页路由 + CSS 模块 + 组件库）、
  `showcase`（组件演示页）、`mcp`（MCP 端点 + cjxt 控制台同端口）、
  `charts`（cjxt-charts 图表示例）、`desktop`（cj-tauri 桌面应用，cjpm-task 拉取 vendor）
- 特性：`components`（`UseComponent()`）、`auth`、`upload`、`mcp`（add 用）、`docker`、`ci`、`test`

> 规划中：`wasm`（wasm island，等 cjcj 工具链产品化）标 preview，暂未提供。
>
> `desktop` 模板使用 `cjpm-task` 的 `vendor` 任务拉取 cj-tauri 到 `vendor/`，并用 `shx` 在 `pre-build` 里构建 native 桥；不会把 cj-tauri 作为 git 依赖直接写进 `cjpm.toml`。

模板文件用占位符 `{{projectName}}` / `{{packageName}}` / `{{cjxtVersion}}`；
特性接入代码追加到 `src/main.cj` 的 `// <cjxt:features>` 标记之间（已有内容保留）。

`add` 对已有项目：特性文件（已存在跳过）、`cjpm.toml` 依赖（行级插入、保留注释）、
`src/main.cj` 标记处接入代码；项目没有标记时只给手工步骤，不改用户源码。

模板用 `@EmbedDir` 在编译期内嵌进二进制（发布后不依赖外部目录）。

## 开发

```shell
eval "$(cjvs env bash)" && eval "$(cjvs stdx env bash)"
cjpm build -m create-cjxt-app   # 在 cjxt workspace 根执行
cjpm test  -m create-cjxt-app
```
