#!/bin/sh
set -eu
cd "$(dirname "$0")"
SDK="${CJCJ_SDK:-../../../../.scratch/cjcj-0.0.8/cangjie}"
export PATH="$SDK/bin:$PATH"
. "$SDK/envsetup.sh"
STDX="$SDK/stdx/wasm32_js_cjnative/static/stdx"
OUT="../../public/islands"
mkdir -p "$OUT"
echo "== virtual_list wasm =="
cjc --target=wasm32-js --output-type=dylib -O2 \
  --import-path "$STDX" -L "$STDX" \
  -l stdx.encoding.json.stream -l stdx.encoding.json -l stdx.serialization.serialization \
  src/dom.cj src/virtual_list.cj -o "$OUT/virtual-list.wasm"
# cjpm bundle 会过滤二进制文件，仓库内以 base64 文本随制品分发；运行时解码回字节
base64 -w0 "$OUT/virtual-list.wasm" > "$OUT/virtual-list.wasm.b64"
rm -f "$OUT/virtual-list.wasm" "$OUT/virtual-list.d.mts" "$OUT/virtual-list.wasm.wasm-js-exports" "$OUT/virtual_list.cjo" "$OUT/virtlist.cjo"
ls -lh "$OUT/virtual-list.wasm.b64" "$OUT/virtual-list.mjs"
printf "wasm gzip: "; gzip -c "$OUT/virtual-list.wasm.b64" | wc -c
