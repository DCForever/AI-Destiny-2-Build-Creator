#!/usr/bin/env node
/**
 * Deterministic projection: local loop JSONL → docs/synergy/build-loops.json
 *
 * Sources live outside the repo (overnight local-model job). Later files win
 * per videoId. Keep only rows with:
 *   - status == 'ok'
 *   - loop not empty and not 'none' (case-insensitive)
 *   - kind in {quoted, inferred}
 *
 * Output row shape: { videoId, loop (trimmed), kind, flags }
 * Sorted by videoId. Header: { source, count, loops }.
 *
 * Exact command used for the committed asset (count 911 — 912 videos had a
 * loop but one had kind 'none'):
 *
 *   node scripts/synergy/project-build-loops.mjs \
 *     --source "loopjob v2.3 + recovered (local gemma-4-12b-qat), generated 2026-11-14..18" \
 *     --out docs/synergy/build-loops.json \
 *     /path/to/loops-v2.3.jsonl \
 *     /path/to/loops-recovered.jsonl
 *
 * Then copy into the Flutter bundle (must stay byte-identical):
 *
 *   cp docs/synergy/build-loops.json \
 *     flutter/apps/windows_host/assets/synergy/build-loops.json
 */
import { createHash } from "node:crypto";
import {
  existsSync,
  lstatSync,
  readFileSync,
  realpathSync,
  writeFileSync,
} from "node:fs";
import { dirname, isAbsolute, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ALLOWED_KINDS = new Set(["quoted", "inferred"]);
const REPO_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const ALLOWED_OUT_DIR = resolve(REPO_ROOT, "docs", "synergy");

function isPathInsideDir(parentDir, targetPath) {
  const rel = relative(parentDir, targetPath);
  return Boolean(rel) && rel !== "." && !rel.startsWith("..") && !isAbsolute(rel);
}

function assertAllowedOutPath(outPath) {
  const resolvedOut = resolve(outPath);
  if (!isPathInsideDir(ALLOWED_OUT_DIR, resolvedOut)) {
    console.error(
      `Refusing to write --out outside docs/synergy/: ${outPath}`,
    );
    process.exit(1);
  }
  const realAllowedDir = realpathSync(ALLOWED_OUT_DIR);
  // Use lstat so a dangling symlink still trips the guard (existsSync is false
  // for dangling links and would otherwise skip the check).
  let outStat = null;
  try {
    outStat = lstatSync(resolvedOut);
  } catch {
    outStat = null;
  }
  if (outStat?.isSymbolicLink()) {
    let realOut;
    try {
      realOut = realpathSync(resolvedOut);
    } catch {
      console.error(
        `Refusing to write --out via dangling symlink: ${outPath}`,
      );
      process.exit(1);
    }
    if (
      realOut !== realAllowedDir &&
      !isPathInsideDir(realAllowedDir, realOut)
    ) {
      console.error(
        `Refusing to write --out via symlink outside docs/synergy/: ${outPath}`,
      );
      process.exit(1);
    }
  } else if (outStat) {
    const realOut = realpathSync(resolvedOut);
    if (
      realOut !== realAllowedDir &&
      !isPathInsideDir(realAllowedDir, realOut)
    ) {
      console.error(
        `Refusing to write --out via symlink outside docs/synergy/: ${outPath}`,
      );
      process.exit(1);
    }
  }
  const parent = dirname(resolvedOut);
  if (existsSync(parent)) {
    const realParent = realpathSync(parent);
    if (
      realParent !== realAllowedDir &&
      !isPathInsideDir(realAllowedDir, realParent)
    ) {
      console.error(
        `Refusing to write --out via symlink outside docs/synergy/: ${outPath}`,
      );
      process.exit(1);
    }
  }
  return resolvedOut;
}

function usage(exitCode = 1) {
  console.error(`Usage:
  node scripts/synergy/project-build-loops.mjs \\
    --source "<provenance string>" \\
    --out docs/synergy/build-loops.json \\
    <loops-v2.3.jsonl> <loops-recovered.jsonl> [...more.jsonl]

Rules: status==ok; loop not empty/none; kind in {quoted,inferred};
later file wins per videoId; sort by videoId.`);
  process.exit(exitCode);
}

function parseArgs(argv) {
  let source = null;
  let out = null;
  const inputs = [];
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--help" || a === "-h") usage(0);
    if (a === "--source") {
      source = argv[++i];
      continue;
    }
    if (a === "--out") {
      out = argv[++i];
      continue;
    }
    if (a.startsWith("-")) {
      console.error(`Unknown flag: ${a}`);
      usage(1);
    }
    inputs.push(a);
  }
  if (!source || !out || inputs.length < 1) usage(1);
  return {
    source,
    out: assertAllowedOutPath(out),
    inputs: inputs.map((p) => resolve(p)),
  };
}

function isUsableLoop(loop) {
  if (typeof loop !== "string") return false;
  const trimmed = loop.trim();
  if (!trimmed) return false;
  if (trimmed.toLowerCase() === "none") return false;
  return true;
}

function projectRow(raw) {
  if (!raw || typeof raw !== "object") return null;
  if (raw.status !== "ok") return null;
  if (!isUsableLoop(raw.loop)) return null;
  const kind = typeof raw.kind === "string" ? raw.kind.trim() : "";
  if (!ALLOWED_KINDS.has(kind)) return null;
  const videoId = typeof raw.videoId === "string" ? raw.videoId.trim() : "";
  if (!videoId) return null;
  const flags = Array.isArray(raw.flags)
    ? raw.flags.filter((f) => typeof f === "string")
    : [];
  return {
    videoId,
    loop: raw.loop.trim(),
    kind,
    flags,
  };
}

function readJsonl(path) {
  const text = readFileSync(path, "utf8");
  const rows = [];
  const lines = text.split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i].trim();
    if (!line) continue;
    let obj;
    try {
      obj = JSON.parse(line);
    } catch (err) {
      throw new Error(`${path}:${i + 1}: invalid JSON (${err.message})`);
    }
    rows.push(obj);
  }
  return rows;
}

function main() {
  const { source, out, inputs } = parseArgs(process.argv.slice(2));
  const byId = new Map();
  for (const path of inputs) {
    const rows = readJsonl(path);
    for (const raw of rows) {
      const projected = projectRow(raw);
      if (!projected) continue;
      byId.set(projected.videoId, projected);
    }
  }
  const loops = [...byId.values()].sort((a, b) =>
    a.videoId < b.videoId ? -1 : a.videoId > b.videoId ? 1 : 0,
  );
  const doc = { source, count: loops.length, loops };
  const body = `${JSON.stringify(doc, null, 2)}\n`;
  writeFileSync(out, body, "utf8");
  const sha = createHash("sha256").update(body).digest("hex");
  console.log(`wrote ${out}`);
  console.log(`count ${loops.length}`);
  console.log(`sha256 ${sha}`);
}

main();
