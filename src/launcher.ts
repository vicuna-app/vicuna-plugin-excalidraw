// Self-extracting launcher for mcp-excalidraw-server (MIT, github.com/yctimlin/mcp_excalidraw).
//
// The upstream server finds its web UI, fonts and renderer by file path and
// starts its canvas server by re-running process.execPath with server.js, so
// a plain `bun build --compile` can't hold it. Instead this binary embeds the
// npm package (plus this platform's production node_modules) as a tarball,
// unpacks it once into a cache folder keyed by its hash, and runs it with
// itself acting as bun (BUN_BE_BUN=1, inherited by the canvas child too).
import payload from "../build/payload.tar.gz" with { type: "file" };
import { spawn, spawnSync } from "node:child_process";
import { existsSync, mkdirSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { homedir } from "node:os";
import path from "node:path";

const bytes = new Uint8Array(await Bun.file(payload).arrayBuffer());
const hash = createHash("sha256").update(bytes).digest("hex").slice(0, 16);
const base =
  process.platform === "win32"
    ? process.env.LOCALAPPDATA || path.join(homedir(), "AppData", "Local")
    : process.env.XDG_CACHE_HOME || path.join(homedir(), ".cache");
const root = path.join(base, "vicuna-excalidraw", hash);

if (!existsSync(path.join(root, ".ok"))) {
  // unpack into a private staging folder, then rename into place, so two
  // first runs at once never see a half-written tree
  const stage = `${root}.tmp-${process.pid}`;
  rmSync(stage, { recursive: true, force: true });
  mkdirSync(stage, { recursive: true });
  const tgz = path.join(stage, "payload.tar.gz");
  writeFileSync(tgz, bytes);
  const r = spawnSync("tar", ["-xzf", tgz, "-C", stage], { stdio: ["ignore", "ignore", "inherit"] });
  if (r.status !== 0) {
    process.stderr.write(`vicuna-excalidraw: could not unpack into ${stage} (tar exit ${r.status ?? r.error})\n`);
    process.exit(1);
  }
  rmSync(tgz);
  writeFileSync(path.join(stage, ".ok"), "");
  try {
    renameSync(stage, root);
  } catch {
    rmSync(stage, { recursive: true, force: true }); // another run won the race
  }
}

const entry = process.argv[2] === "canvas" ? "dist/server.js" : "dist/index.js";
const child = spawn(process.execPath, [path.join(root, entry), ...process.argv.slice(3)], {
  stdio: "inherit",
  env: { ...process.env, BUN_BE_BUN: "1" },
});
for (const s of ["SIGINT", "SIGTERM"] as const) process.on(s, () => child.kill(s));
child.on("exit", (code, sig) => process.exit(code ?? (sig ? 1 : 0)));
