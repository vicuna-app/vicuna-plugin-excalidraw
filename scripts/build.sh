#!/usr/bin/env bash
# Build the five platform binaries + their .gz release assets into dist/.
# Needs: node/npm, bun (or BUN=/path/to/bun), tar, gzip.
set -euo pipefail
UPSTREAM_VERSION="${UPSTREAM_VERSION:-2.2.0}"
BUN="${BUN:-bun}"
cd "$(dirname "$0")/.."
ROOT=$PWD
rm -rf build dist && mkdir -p build dist

npm pack "mcp-excalidraw-server@${UPSTREAM_VERSION}" --silent --pack-destination build >/dev/null
tar -xzf build/mcp-excalidraw-server-*.tgz -C build

# vicuna platform key | bun target | npm os | npm cpu | libc | output name
targets=(
  "linux-x86_64|bun-linux-x64|linux|x64|glibc|excalidraw-mcp-linux-x86_64"
  "linux-aarch64|bun-linux-arm64|linux|arm64|glibc|excalidraw-mcp-linux-aarch64"
  "macos-aarch64|bun-darwin-arm64|darwin|arm64||excalidraw-mcp-macos-aarch64"
  "macos-x86_64|bun-darwin-x64|darwin|x64||excalidraw-mcp-macos-x86_64"
  "windows-x86_64|bun-windows-x64|win32|x64||excalidraw-mcp-windows-x86_64.exe"
)
for t in "${targets[@]}"; do
  IFS='|' read -r plat bunt os cpu libc out <<<"$t"
  echo "== $plat"
  pkg="build/pkg-$plat"
  rm -rf "$pkg" && cp -r build/package "$pkg"
  libc_flag=(); [ -n "$libc" ] && libc_flag=(--libc="$libc")
  (cd "$pkg" && npm install --omit=dev --ignore-scripts --no-audit --no-fund --silent --os="$os" --cpu="$cpu" "${libc_flag[@]}")
  # resvg ships its native renderer as a per-platform optional package: make
  # sure exactly this platform's one landed
  ls "$pkg/node_modules/@resvg/" | grep -q "resvg-js-$os" || { echo "missing resvg native module for $plat" >&2; exit 1; }
  # nothing at runtime reads source maps, type declarations or docs; dropping
  # them keeps every .gz asset under Vicuna's 64 MiB download cap
  find "$pkg" -type f \( -name '*.map' -o -name '*.d.ts' -o -name '*.d.mts' -o -name '*.d.cts' \
    -o -iname 'README.md' -o -iname 'CHANGELOG.md' -o -iname 'HISTORY.md' \) -delete
  # (only .md docs: jsdom ships real code named generated/History.js)
  # the server is ESM-only ("type": "module"), so the MCP SDK's CommonJS
  # build is dead weight (nothing require()s it)
  find "$pkg/node_modules/@modelcontextprotocol" -type f -name '*.cjs' -delete
  tar -cf - -C "$pkg" package.json dist assets node_modules | gzip -9 > build/payload.tar.gz
  "$BUN" build --compile --target="$bunt" src/launcher.ts --outfile "dist/$out" >/dev/null
  gzip -9 -c "dist/$out" > "dist/$out.gz"
  rm "dist/$out"
done
(cd dist && sha256sum *.gz > SHA256SUMS)
# Vicuna refuses binary assets over 64 MiB (download) / 256 MiB (unpacked)
for f in dist/*.gz; do
  n=$(stat -c%s "$f" 2>/dev/null || stat -f%z "$f")
  [ "$n" -le $((64 * 1024 * 1024)) ] || { echo "$f is $n bytes, over the 64 MiB cap" >&2; exit 1; }
done
ls -la dist
