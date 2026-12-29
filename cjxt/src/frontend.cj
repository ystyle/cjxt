package cjxt

import embed.macros.*
import stdx.encoding.base64.fromBase64String

let _componentCSS = @EmbedString("public/css/element-plus.css")
let _frontendJS = @EmbedString("public/js/cangjie-ui.js")
let _floatingUIJS = @EmbedString("public/js/lib/floating-ui.js")
let _tooltipJS = @EmbedString("public/js/components/tooltip.js")
let _popoverJS = @EmbedString("public/js/components/popover.js")
let _popconfirmJS = @EmbedString("public/js/components/popconfirm.js")
let _islandCSS = @EmbedString("public/css/cjxt-island.css")
let _vlistIslandJS = @EmbedString("public/islands/virtual-list.js")
let _vlistIslandMjs = @EmbedString("public/islands/virtual-list.mjs")
// cjpm bundle 会过滤二进制文件（含 NUL 的 .wasm 不会进制品），仓库内用 base64 文本存放；
// 运行时解码为字节，对外路由仍是 .wasm
let _vlistIslandWasmB64 = @EmbedString("public/islands/virtual-list.wasm.b64")
let _vlistIslandWasm = match (fromBase64String(_vlistIslandWasmB64)) {
    case Some(bytes) => bytes
    case None => Array<UInt8>()
}
