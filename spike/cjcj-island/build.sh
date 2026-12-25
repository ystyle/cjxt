#!/bin/sh
# 用 cjcj v0.0.7 的 wasm32-js SDK 编译 counter.cj。
# 用法：CJCJ_SDK=/path/to/cjcj-wasm/cangjie sh build.sh
set -eu
cd "$(dirname "$0")"
SDK="${CJCJ_SDK:?set CJCJ_SDK to the extracted cangjie/ directory of cjcj-0.0.7-linux-x64-wasm}"
export PATH="$SDK/bin:$PATH"
# shellcheck disable=SC1091
. "$SDK/envsetup.sh"
# 注意：-O2 在 cjcj v0.0.7 会剥离带 String 参数/返回的 @JSExport（issue #956；
# mount(String) 在 -O2 下没有 wasm export），这里退到 -O1。
cjc --target=wasm32-js --output-type=dylib -O1 counter.cj -o counter.wasm
ls -l counter.wasm counter.mjs counter.d.mts
