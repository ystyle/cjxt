#!/bin/sh
set -eu
cd "$(dirname "$0")"
SDK="${CJCJ_SDK:-../../../.scratch/cjcj-0.0.8/cangjie}"
export PATH="$SDK/bin:$PATH"
# shellcheck disable=SC1091
. "$SDK/envsetup.sh"

STDX="$SDK/stdx/wasm32_js_cjnative/static/stdx"
SHARED="../../cjxt_shared/src"
mkdir -p build

echo "== cjxt_shared staticlib =="
cjc --target=wasm32-js --output-type=staticlib -O2 \
  --import-path "$STDX" -L "$STDX" \
  -l stdx.encoding.json.stream -l stdx.encoding.json -l stdx.serialization.serialization \
  "$SHARED/signal.cj" "$SHARED/dom.cj" "$SHARED/render_bridge.cj" "$SHARED/session_context.cj" \
  "$SHARED/vnode.cj" "$SHARED/action.cj" "$SHARED/component.cj" "$SHARED/host_bridge.cj" \
  -o build/libcjxt_shared.a

echo "== island wasm =="
cjc --target=wasm32-js --output-type=dylib -O2 \
  --import-path build --import-path "$STDX" \
  -L build -L "$STDX" \
  -l cjxt_shared -l stdx.encoding.json.stream -l stdx.encoding.json -l stdx.serialization.serialization \
  src/dom.cj src/island.cj -o build/poc.wasm

ls -lh build/poc.wasm build/poc.mjs
printf "wasm gzip: "; gzip -c build/poc.wasm | wc -c
