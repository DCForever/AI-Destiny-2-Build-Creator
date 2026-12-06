#!/usr/bin/env node
/**
 * Self-test for scripts/synergy/project-build-loops.mjs
 * (later file wins; status/kind/loop filters; sort; count).
 */
import {
  existsSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  symlinkSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "../..");
const script = join(repoRoot, "scripts/synergy/project-build-loops.mjs");
const dir = mkdtempSync(join(tmpdir(), "project-build-loops-"));
const out = join(
  repoRoot,
  "docs",
  "synergy",
  `.self-test-build-loops-${process.pid}-${Date.now()}.json`,
);

function fail(msg) {
  console.error(`FAIL: ${msg}`);
  rmSync(out, { force: true });
  rmSync(dir, { recursive: true, force: true });
  process.exit(1);
}

try {
  const a = join(dir, "a.jsonl");
  const b = join(dir, "b.jsonl");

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

  // Negative: --out /tmp/x.json must exit non-zero and write nothing.
  const outsideTmp = "/tmp/x.json";
  const outsideRun = spawnSync(
    process.execPath,
    [script, "--source", "self-test", "--out", outsideTmp, a],
    { encoding: "utf8" },
  );
  if (outsideRun.status === 0) {
    fail("expected non-zero exit for --out /tmp/x.json");
  }
  if (existsSync(outsideTmp) || existsSync(resolve(outsideTmp))) {
    fail("--out /tmp/x.json must not write any file");
  }

  // Negative: --out into temp dir outside docs/synergy/ must exit non-zero.
  const tempOut = join(dir, "outside.json");
  const tempRun = spawnSync(
    process.execPath,
    [script, "--source", "self-test", "--out", tempOut, a],
    { encoding: "utf8" },
  );
  if (tempRun.status === 0) {
    fail("expected non-zero exit for --out in os tmpdir");
  }
  if (existsSync(tempOut)) {
    fail("--out in os tmpdir must not write any file");
  }

  // Negative: parent traversal escaping docs/synergy/ must exit non-zero.
  const escapeOut = join(repoRoot, "docs", "synergy", "..", "escape.json");
  const escapeRun = spawnSync(
    process.execPath,
    [script, "--source", "self-test", "--out", escapeOut, a],
    { encoding: "utf8" },
  );
  if (escapeRun.status === 0) {
    fail("expected non-zero exit for docs/synergy/../escape.json");
  }
  if (existsSync(resolve(escapeOut))) {
    fail("traversal --out must not write any file");
  }

  // Negative: existing --out FILE that is a symlink outside docs/synergy/.
  const outsideTarget = join(dir, "outside-target.json");
  writeFileSync(outsideTarget, '{"keep":true}\n', "utf8");
  const linkOut = join(repoRoot, "docs", "synergy", "link.json");
  rmSync(linkOut, { force: true });
  symlinkSync(outsideTarget, linkOut);
  const beforeLink = readFileSync(outsideTarget, "utf8");
  const linkRun = spawnSync(
    process.execPath,
    [script, "--source", "self-test", "--out", linkOut, a],
    { encoding: "utf8" },
  );
  const afterLink = readFileSync(outsideTarget, "utf8");
  rmSync(linkOut, { force: true });
  if (linkRun.status === 0) {
    fail("expected non-zero exit for docs/synergy/link.json symlink --out");
  }
  if (afterLink !== beforeLink) {
    fail("symlink --out target file must remain unchanged");
  }

  // Negative: dangling symlink at --out must not skip the check (lstat).
  const danglingOut = join(repoRoot, "docs", "synergy", "dangling-out.json");
  rmSync(danglingOut, { force: true });
  symlinkSync(join(dir, "missing-target.json"), danglingOut);
  const danglingRun = spawnSync(
    process.execPath,
    [script, "--source", "self-test", "--out", danglingOut, a],
    { encoding: "utf8" },
  );
  rmSync(danglingOut, { force: true });
  if (danglingRun.status === 0) {
    fail("expected non-zero exit for dangling symlink --out");
  }
  if (/dangling symlink/i.test(danglingRun.stderr || "") === false) {
    fail(`expected dangling symlink stderr, got: ${danglingRun.stderr}`);
  }

  console.log("project-build-loops.self-test: ok");
} finally {
  rmSync(out, { force: true });
  rmSync(join(repoRoot, "docs", "synergy", "link.json"), { force: true });
  rmSync(join(repoRoot, "docs", "synergy", "dangling-out.json"), {
    force: true,
  });
  rmSync(dir, { recursive: true, force: true });
}
