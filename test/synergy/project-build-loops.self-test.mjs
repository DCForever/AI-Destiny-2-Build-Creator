#!/usr/bin/env node
/**
 * Self-test for scripts/synergy/project-build-loops.mjs
 * (later file wins; status/kind/loop filters; sort; count).
 */
import { mkdtempSync, writeFileSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { dirname } from "node:path";

const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "../..");
const script = join(repoRoot, "scripts/synergy/project-build-loops.mjs");
const dir = mkdtempSync(join(tmpdir(), "project-build-loops-"));

function fail(msg) {
  console.error(`FAIL: ${msg}`);
  rmSync(dir, { recursive: true, force: true });
  process.exit(1);
}

try {
  const a = join(dir, "a.jsonl");
  const b = join(dir, "b.jsonl");
  const out = join(dir, "out.json");

  writeFileSync(
    a,
    [
      JSON.stringify({
        videoId: "ZZZZZZZZZZZ",
        status: "ok",
        loop: "first Z",
        kind: "inferred",
        flags: [],
      }),
      JSON.stringify({
        videoId: "AAAAAAAAAAA",
        status: "ok",
        loop: "keep A",
        kind: "quoted",
        flags: ["x"],
      }),
      JSON.stringify({
        videoId: "BBBBBBBBBBB",
        status: "error",
        loop: "bad status",
        kind: "quoted",
        flags: [],
      }),
      JSON.stringify({
        videoId: "CCCCCCCCCCC",
        status: "ok",
        loop: "none",
        kind: "quoted",
        flags: [],
      }),
      JSON.stringify({
        videoId: "DDDDDDDDDDD",
        status: "ok",
        loop: "kind none row",
        kind: "none",
        flags: [],
      }),
      "",
    ].join("\n"),
  );

  writeFileSync(
    b,
    [
      JSON.stringify({
        videoId: "ZZZZZZZZZZZ",
        status: "ok",
        loop: "later Z wins",
        kind: "quoted",
        flags: ["from-b"],
      }),
      "",
    ].join("\n"),
  );

  const run = spawnSync(
    process.execPath,
    [
      script,
      "--source",
      "self-test",
      "--out",
      out,
      a,
      b,
    ],
    { encoding: "utf8" },
  );
  if (run.status !== 0) {
    fail(`script exit ${run.status}: ${run.stderr || run.stdout}`);
  }

  const doc = JSON.parse(readFileSync(out, "utf8"));
  if (doc.source !== "self-test") fail("source mismatch");
  if (doc.count !== 2) fail(`expected count 2, got ${doc.count}`);
  if (doc.loops.length !== 2) fail("loops length mismatch");
  if (doc.loops[0].videoId !== "AAAAAAAAAAA") fail("sort failed");
  if (doc.loops[1].videoId !== "ZZZZZZZZZZZ") fail("missing later Z");
  if (doc.loops[1].loop !== "later Z wins") fail("later file did not win");
  if (doc.loops[1].kind !== "quoted") fail("kind not updated by later file");

  console.log("project-build-loops.self-test: ok");
} finally {
  rmSync(dir, { recursive: true, force: true });
}
