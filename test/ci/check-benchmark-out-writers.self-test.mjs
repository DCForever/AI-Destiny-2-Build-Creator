#!/usr/bin/env node
/**
 * Regression fixtures for scripts/ci/check-benchmark-out-writers.mjs
 * and scripts/ci/benchmark-out-guard.mjs.
 */
import {
  mkdtempSync,
  mkdirSync,
  symlinkSync,
  rmSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  analyzeOutWriterSource,
  findUnguardedOutWriters,
} from "../../scripts/ci/check-benchmark-out-writers.mjs";
import {
  assertSafeOutPath,
  DEST_DRIVE_RE,
} from "../../scripts/ci/benchmark-out-guard.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

ok("unguarded OUT env + writeFile is flagged", () => {
  const src = `
const OUT_DIR = process.env.ENRICH_OUT || '/tmp/out';
await writeFile(OUT_DIR + '/x.json', '{}');
`;
  const hit = analyzeOutWriterSource(src, "scripts/benchmark/fake.mjs");
  if (!hit) throw new Error("expected unguarded finding");
});

ok("guarded assertSafeOutPath passes", () => {
  const src = `
import { assertSafeOutPath } from '../ci/benchmark-out-guard.mjs';
const OUT_DIR = assertSafeOutPath(process.env.ENRICH_OUT || '/tmp/out', { alwaysRefuseInRepo: true });
await writeFile(OUT_DIR + '/x.json', '{}');
`;
  const hit = analyzeOutWriterSource(src, "scripts/benchmark/fake.mjs");
  if (hit) throw new Error(`unexpected: ${JSON.stringify(hit)}`);
});

ok("assertSafeOutPath refuses dest drives", () => {
  for (const p of ["D:/Rips/out", "E:\\Rips", "Z:/Media/bench"]) {
    if (!DEST_DRIVE_RE.test(p)) throw new Error(`DEST_DRIVE_RE missed ${p}`);
    let threw = false;
    try {
      assertSafeOutPath(p, { envName: "ENRICH_OUT", alwaysRefuseInRepo: true });
    } catch (e) {
      threw = /dest drive/i.test(String(e));
    }
    if (!threw) throw new Error(`expected dest-drive refuse for ${p}`);
  }
});

ok("assertSafeOutPath refuses in-repo when alwaysRefuseInRepo", () => {
  const root = mkdtempSync(join(tmpdir(), "out-guard-repo-"));
  try {
    mkdirSync(join(root, "scripts"), { recursive: true });
    const leak = join(root, "build", "leak-out");
    let threw = false;
    try {
      assertSafeOutPath(leak, {
        envName: "ENRICH_OUT",
        alwaysRefuseInRepo: true,
        repoRoot: root,
      });
    } catch (e) {
      threw = /in-repo/i.test(String(e));
    }
    if (!threw) throw new Error("expected in-repo refuse");
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("assertSafeOutPath refuses dangling symlink out", () => {
  const root = mkdtempSync(join(tmpdir(), "out-guard-link-"));
  try {
    const missing = join(root, "missing-target");
    const link = join(root, "dangling-out");
    try {
      symlinkSync(missing, link);
    } catch {
      console.log("SKIP dangling-symlink (symlink unsupported)");
      return;
    }
    let threw = false;
    try {
      assertSafeOutPath(link, {
        envName: "ENRICH_OUT",
        alwaysRefuseInRepo: false,
        repoRoot: root,
      });
    } catch (e) {
      threw = /symlink/i.test(String(e));
    }
    if (!threw) throw new Error("expected dangling symlink refuse");
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("findUnguardedOutWriters with injected paths", () => {
  const files = {
    "scripts/benchmark/unguarded.mjs":
      "const ENRICH_OUT = process.env.ENRICH_OUT;\nwriteFileSync(ENRICH_OUT, 'x');\n",
    "scripts/benchmark/guarded.mjs":
      "import { assertSafeOutPath } from '../ci/benchmark-out-guard.mjs';\nconst ENRICH_OUT = assertSafeOutPath('/tmp/x');\nwriteFileSync(ENRICH_OUT, 'x');\n",
  };
  const findings = findUnguardedOutWriters({
    repoRoot: "/virtual",
    paths: Object.keys(files),
    readFile: (rel) => files[rel],
  });
  if (findings.length !== 1 || findings[0].path !== "scripts/benchmark/unguarded.mjs") {
    throw new Error(JSON.stringify(findings));
  }
});

console.log("check-benchmark-out-writers.self-test: ok");
