package ystyle::create_cjxt_app

// 入口只做转发：参数解析与命令分派放在 runCli，便于单测覆盖返回码语义。
main(args: Array<String>): Int64 {
    runCli(args)
}
