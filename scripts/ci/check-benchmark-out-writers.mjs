#!/usr/bin/env node
/**
 * Fail if any flutter/.../bin/*.dart or scripts/.../*.(mjs|js) writer takes an
 * out path / out env var without calling the shared out-path guard.
 *
 * Shared guards:
 *   - Dart: assertSafeBenchmarkOutPath (bin/benchmark_out_guard.dart)
 *   - JS:   assertSafeOutPath (scripts/ci/benchmark-out-guard.mjs)
 *   - JS:   assertAllowedOutPath (scripts/synergy/project-build-loops.mjs)
 *
 * Self-tests: test/ci/check-benchmark-out-writers.self-test.mjs
 * Invoked from measure-size-risk.mjs (no .github edit).
 */
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const REPO_ROOT = join(dirnameCompat(fileURLToPath(import.meta.url)), "../..");

function dirnameCompat(p) {
  return p.replace(/[/\\][^/\\]+$/, "") || ".";
}

const OUT_ENV_RE =
  /\b(?:CREATOR_BENCHMARK_OUT|WEAPON_BENCHMARK_OUT|PLUG_BENCHMARK_OUT|ENRICH_OUT|BENCHMARK_OUT)\b/;
const OUT_FLAG_RE = /--out\b|\bOUT_DIR\b|\boutEnv\b|\boutPath\b/;
const WRITE_RE =
  /\b(?:writeFileSync|writeFile|writeAsStringSync|createSync)\s*\(|\bmkdir\s*\(/;
const GUARD_RE =
  /\b(?:assertSafeBenchmarkOutPath|assertSafeOutPath|assertAllowedOutPath)\b/;

const SKIP_PATH_RE =
  /(^|\/)(test|tests|__tests__|node_modules|\.git)(\/|$)|self-test\.mjs$|benchmark-out-guard\.mjs$|check-benchmark-out-writers/;

/**
 * @param {string} root
 * @param {(rel: string) => boolean} match
 * @returns {string[]}
 */
export function listFiles(root, match) {
  const out = [];
  function walk(dir) {
    let entries;
    try {
      entries = readdirSync(dir);
    } catch {
      return;
    }
    for (const name of entries) {
      const abs = join(dir, name);
      let st;
      try {
        st = statSync(abs);
      } catch {
        continue;
      }
      if (st.isDirectory()) {
        if (name === "node_modules" || name === ".git") continue;
        walk(abs);
        continue;
      }
      const rel = relative(root, abs).replace(/\\/g, "/");
      if (match(rel)) out.push(rel);
    }
  }
  walk(root);
  return out;
}

/**
 * @param {string} src
 * @param {string} path
 * @returns {{ path: string, detail: string } | null}
 */
export function analyzeOutWriterSource(src, path) {
  if (SKIP_PATH_RE.test(path)) return null;
  if (!OUT_ENV_RE.test(src) && !OUT_FLAG_RE.test(src)) return null;
  if (!WRITE_RE.test(src)) return null;
  if (GUARD_RE.test(src)) return null;
  return {
    path,
    detail:
      "writes out path/env without assertSafeBenchmarkOutPath / assertSafeOutPath / assertAllowedOutPath",
  };
}

/**
 * @param {{
 *   repoRoot?: string,
 *   readFile?: (rel: string) => string,
 *   paths?: string[],
 * }} [opts]
 * @returns {{ path: string, detail: string }[]}
 */
export function findUnguardedOutWriters(opts = {}) {
  const root = opts.repoRoot || REPO_ROOT;
  const read =
    opts.readFile ||
    ((rel) => readFileSync(join(root, rel), "utf8"));
  const paths =
    opts.paths ||
    listFiles(root, (rel) => {
      if (SKIP_PATH_RE.test(rel)) return false;
      if (/^flutter\/.*\/bin\/.*\.dart$/.test(rel)) return true;
      if (/^scripts\/.*\.(mjs|js)$/.test(rel)) return true;
      return false;
    });
  const findings = [];
  for (const rel of paths) {
    let src;
    try {
      src = read(rel);
    } catch {
      continue;
    }
    const hit = analyzeOutWriterSource(src, rel);
    if (hit) findings.push(hit);
  }
  return findings;
}

export function main() {
  const findings = findUnguardedOutWriters();
  if (findings.length) {
    console.error("## Unguarded benchmark/out writers\n");
    for (const f of findings) {
      console.error(`- \`${f.path}\`: ${f.detail}`);
    }
    console.error(
      "\nFix: call assertSafeBenchmarkOutPath (Dart) or assertSafeOutPath (JS) before writing.",
    );
    process.exit(1);
  }
  console.log("benchmark-out-writers: ok");
}

const isDirect =
  process.argv[1] &&
  resolveCompat(process.argv[1]) === resolveCompat(fileURLToPath(import.meta.url));

function resolveCompat(p) {
  return p.replace(/\\/g, "/");
}

if (isDirect) main();
