# Excalidraw Canvas for Vicuna

A [Vicuna](https://github.com/vicuna-app/vicuna) plugin that gives Work agents a live
[Excalidraw](https://excalidraw.com)-style canvas through
[mcp-excalidraw-server](https://github.com/yctimlin/mcp_excalidraw) (MIT, by yctimlin):
27 MCP tools to create, edit, group, align and describe elements, convert Mermaid,
export PNG/SVG and take screenshots.

**No Node.js needed.** Each platform gets a single self-contained binary (bun runtime +
the npm package), shipped gzipped as a release asset. The launcher uses the system `tar`
to unpack its cache on first run.

## Install

1. Vicuna **0.1.3-dev.20261129005836** or newer (gzipped plugin binaries).
2. Settings → Plugins → paste `vicuna-app/vicuna-plugin-excalidraw` → Install.
3. Approve the MCP server, then turn on **Excalidraw Canvas** in the composer's MCP menu.
4. Optional: open `http://127.0.0.1:3917` in Vicuna's Browser tab to watch the canvas live.

## How it works

The upstream server reads its web UI, fonts and renderer by file path and starts its canvas
server by re-running its own executable, so a plain `bun build --compile` can't hold it. The
binary embeds the package as a tarball, unpacks it once into a cache folder
(`~/.cache/vicuna-excalidraw/<hash>`, `%LOCALAPPDATA%\vicuna-excalidraw\<hash>` on Windows)
and runs it with itself acting as bun. First start therefore takes a few seconds longer.

## Notes

- **The canvas is unauthenticated and loopback-only** (`127.0.0.1:3917`). Any local process can
  drive it, the same as upstream. Don't expose that port.
- The canvas server keeps running after the MCP server stops, and the next start reuses it.
  Export scenes you want to keep across canvas server restarts.
- `share` / `export_to_excalidraw_url` uploads an encrypted scene to excalidraw.com. Every
  other tool stays on your machine.
- `create_from_mermaid` needs the canvas open in a browser tab.
- File tools read and write under the working directory unless `EXCALIDRAW_EXPORT_DIR` is set.

## Build

```sh
BUN=/path/to/bun ./scripts/build.sh     # writes dist/*.gz for all five platforms
```

The release binaries were built with Bun 1.4.5. The script pins the upstream version (`UPSTREAM_VERSION`, default 2.2.0), installs each
platform's production dependencies (incl. its resvg native module), prunes source maps, type
declarations and `.md` docs, compiles with bun, gzips, and fails if any asset is over
Vicuna's 64 MiB download cap.

## License

MIT (this wrapper). mcp-excalidraw-server is MIT © yctimlin. Excalidraw is MIT © Excalidraw.
This plugin is not affiliated with Excalidraw.
