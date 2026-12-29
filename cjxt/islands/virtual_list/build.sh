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
rm -f "$OUT/virtual-list.d.mts" "$OUT/virtual-list.wasm.wasm-js-exports" "$OUT/virtual_list.cjo" "$OUT/virtlist.cjo"
ls -lh "$OUT/virtual-list.wasm" "$OUT/virtual-list.mjs"
printf "wasm gzip: "; gzip -c "$OUT/virtual-list.wasm" | wc -c
