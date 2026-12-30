#!/bin/sh
# 输出 cj-tauri 需要的 dynamic stdx 路径。
set -eu

if [ -n "${CANGJIE_STDX:-}" ] && [ -d "${CANGJIE_STDX}" ]; then
  if [ -f "${CANGJIE_STDX}/libstdx.net.http.so" ] || [ -f "${CANGJIE_STDX}/libstdx.net.http.dylib" ] || [ -f "${CANGJIE_STDX}/libstdx.net.http.dll" ]; then
    printf '%s\n' "${CANGJIE_STDX}"
    exit 0
  fi
fi

for base in "${CANGJIE_STDX_PATH_DYNAMIC:-}" "${CANGJIE_STDX_PATH:-}"; do
  if [ -z "$base" ]; then continue; fi
  for c in "${base}/stdx" "${base}"; do
    if [ -f "${c}/libstdx.net.http.so" ] || [ -f "${c}/libstdx.net.http.dylib" ] || [ -f "${c}/libstdx.net.http.dll" ]; then
      printf '%s\n' "$c"
      exit 0
    fi
  done
  parent="$(cd "${base}/../.." 2>/dev/null && pwd || true)"
  if [ -n "$parent" ]; then
    for c in "${parent}/dynamic/stdx" "${parent}/dynamic"; do
      if [ -f "${c}/libstdx.net.http.so" ] || [ -f "${c}/libstdx.net.http.dylib" ] || [ -f "${c}/libstdx.net.http.dll" ]; then
        printf '%s\n' "$c"
        exit 0
      fi
    done
  fi
done

echo "未找到 dynamic stdx（cj-tauri 需要 dynamic stdx；请先 eval \"$(cjvs env bash)\" 或设置 CANGJIE_STDX）" >&2
exit 1
