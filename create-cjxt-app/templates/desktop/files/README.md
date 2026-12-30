# {{projectName}}

cjxt + [cj-tauri](https://atomgit.com/qq8864/cj-tauri) 桌面示例，由 [create-cjxt-app](https://atomgit.com/ystyle/cjxt) 的 `desktop` 模板生成。

## 依赖

- Cangjie SDK 1.2.1+ 与配套 stdx
- Linux：`gcc`、`pkg-config`、`libwebkit2gtk-4.1-dev`、`libgtk-3-dev`
- 已安装 `cjpm-task`（提供 `cjpm task` 子命令）

## 运行

```shell
eval "$(cjvs env bash)"
eval "$(cjvs stdx env bash)"
cjpm task vendor   # git clone cj-tauri 到 vendor/
cjpm task build    # 配置 dynamic stdx，构建 native 桥和应用
cjpm task run
```

`vendor/` 不入库；`cjpmtask.toml` 的 `build` 任务负责注入 `CANGJIE_STDX`。直接执行 `cjpm build` 前需要自行设置 `CANGJIE_STDX` 指向 dynamic stdx。
