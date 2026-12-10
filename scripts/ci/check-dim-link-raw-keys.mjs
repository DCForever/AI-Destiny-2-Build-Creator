#!/usr/bin/env node
/**
 * Ban raw DIM loadout Map/JSON key reads outside the decode module.
 *
 * Keys: items, itemType, bucket, bucketHash, equipped, mods,
 * socketOverrides, subclass, parameters.
 *
 * Self-tests: test/ci/check-dim-link-raw-keys.self-test.mjs
 * Allowlist: scripts/ci/dim-link-raw-keys-allowlist.json (shrink-only vs BASE_REF)
 */
import { execSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

export const DIM_RAW_KEYS = [
  "items",
  "itemType",
  "bucket",
  "bucketHash",
  "equipped",
  "mods",
  "socketOverrides",
  "subclass",
  "parameters",
];

/** Official DIM-link decode/resolve modules may read raw keys. */
export const DIM_RAW_KEY_ALLOWED_PATHS = [
  "flutter/packages/domain/lib/src/dim_loadouts/parse_cached_dim_loadouts.dart",
];

export const ALLOWLIST_REL =
  "scripts/ci/dim-link-raw-keys-allowlist.json";

const KEY_ALT = DIM_RAW_KEYS.map((k) => k.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join(
  "|",
);

/** Bracket/index read of a banned key (not assignment). */
export const RAW_KEY_READ_RE = new RegExp(
  String.raw`\[\s*['"](?:${KEY_ALT})['"]\s*\](?!\s*=)`,
  "g",
);

export function normalizePath(p) {
  return (p || "").replace(/\\/g, "/");
}

export function isScannedDartPath(path) {
  const n = normalizePath(path);
  if (!n.endsWith(".dart") || !n.startsWith("flutter/")) return false;
  if (!n.includes("/lib/")) return false;
  if (n.includes("/test/") || n.endsWith("_test.dart")) return false;
  if (n.endsWith(".g.dart")) return false;
  return true;
}

export function isAllowedDecoderPath(path) {
  return DIM_RAW_KEY_ALLOWED_PATHS.includes(normalizePath(path));
}

/**
 * Strip line + block comments so prose / dartdoc do not trip the scan.
 * @param {string} text
 */
export function stripDartComments(text) {
  let out = "";
  let i = 0;
  const s = text || "";
  while (i < s.length) {
    if (s[i] === "/" && s[i + 1] === "/") {
      i += 2;
      while (i < s.length && s[i] !== "\n") i += 1;
      continue;
    }
    if (s[i] === "/" && s[i + 1] === "*") {
      i += 2;
      while (i + 1 < s.length && !(s[i] === "*" && s[i + 1] === "/")) i += 1;
      i = Math.min(i + 2, s.length);
      continue;
    }
    out += s[i];
    i += 1;
  }
  return out;
}

/**
 * @param {string} text
 * @param {string} [filePath]
 * @returns {{ path: string, key: string, line: number, excerpt: string }[]}
 */
export function findRawKeyReadsInText(text, filePath = "") {
  const cleaned = stripDartComments(text);
  const out = [];
  const lines = cleaned.split("\n");
  for (let li = 0; li < lines.length; li++) {
    const line = lines[li];
    RAW_KEY_READ_RE.lastIndex = 0;
    let m;
    while ((m = RAW_KEY_READ_RE.exec(line)) !== null) {
      const keyMatch = m[0].match(/['"]([^'"]+)['"]/);
      const key = keyMatch ? keyMatch[1] : "?";
      out.push({
        path: normalizePath(filePath),
        key,
        line: li + 1,
        excerpt: line.trim().slice(0, 160),
      });
    }
  }
  return out;
}

function walkLibDart(dir, out = []) {
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    const st = statSync(full);
    if (st.isDirectory()) {
      if (name === "test" || name === ".dart_tool") continue;
      walkLibDart(full, out);
    } else if (name.endsWith(".dart") && !name.endsWith(".g.dart")) {
      out.push(full);
    }
  }
  return out;
}

/**
 * @param {string} repoRoot
 * @returns {{ findings: ReturnType<typeof findRawKeyReadsInText>, scanned: number }}
 */
export function scanDimLinkRawKeys(repoRoot) {
  const root = join(repoRoot, "flutter");
  const findings = [];
  let scanned = 0;
  if (!existsSync(root)) return { findings, scanned };
  for (const abs of walkLibDart(root)) {
    const rel = normalizePath(relative(repoRoot, abs));
    if (!isScannedDartPath(rel)) continue;
    scanned += 1;
    if (isAllowedDecoderPath(rel)) continue;
    findings.push(
      ...findRawKeyReadsInText(readFileSync(abs, "utf8"), rel),
    );
  }
  return { findings, scanned };
}

/**
 * @param {unknown} raw
 * @returns {{ consumer: string, path: string, keys: string[], fixPr: string }[]}
 */
export function parseAllowlist(raw) {
  if (!Array.isArray(raw)) {
    throw new Error("dim-link raw-keys allowlist must be a JSON array");
  }
  return raw.map((row, i) => {
    if (!row || typeof row !== "object") {
      throw new Error(`allowlist[${i}] must be an object`);
    }
    const consumer = String(row.consumer || "").trim();
    const path = normalizePath(String(row.path || "").trim());
    const fixPr = String(row.fixPr || row.fix_pr || "").trim();
    const keys = Array.isArray(row.keys)
      ? row.keys.map((k) => String(k))
      : [];
    if (!consumer || !path || !fixPr) {
      throw new Error(
        `allowlist[${i}] needs consumer, path, fixPr (got ${JSON.stringify(row)})`,
      );
    }
    return { consumer, path, keys, fixPr };
  });
}

export function loadAllowlistFile(absPath) {
  if (!existsSync(absPath)) return [];
  return parseAllowlist(JSON.parse(readFileSync(absPath, "utf8")));
}

/**
 * Findings not covered by allowlist path (+ optional key filter).
 * @param {ReturnType<typeof findRawKeyReadsInText>} findings
 * @param {ReturnType<typeof parseAllowlist>} allowlist
 */
export function findingsOutsideAllowlist(findings, allowlist) {
  return findings.filter((f) => {
    return !allowlist.some((a) => {
      if (a.path !== f.path) return false;
      if (!a.keys.length) return true;
      return a.keys.includes(f.key);
    });
  });
}

/**
 * Allowlist may only shrink vs BASE_REF (set equality or subset).
 * New file on HEAD while missing on base is OK (establishes baseline).
 * @returns {{ ok: boolean, reason?: string, baseCount: number, headCount: number }}
 */
export function checkAllowlistOnlyShrinks(opts = {}) {
  const repoRoot = opts.repoRoot;
  const preferredBase =
    opts.preferredBase || process.env.BASE_REF || "origin/main";
  const sh =
    opts.sh ||
    ((c) =>
      execSync(c, {
        cwd: repoRoot,
        encoding: "utf8",
        maxBuffer: 64 * 1024 * 1024,
      }).trim());
  const headPath = join(repoRoot, ALLOWLIST_REL);
  const head = loadAllowlistFile(headPath);
  const headKeys = new Set(head.map((e) => `${e.path}::${e.consumer}`));

  let baseText = "";
  try {
    baseText = sh(
      `git show ${preferredBase}:${ALLOWLIST_REL} 2>/dev/null`,
    );
  } catch {
    return {
      ok: true,
      baseCount: 0,
      headCount: head.length,
      reason: "base has no allowlist yet (baseline introduction)",
    };
  }
  if (!baseText.trim()) {
    return { ok: true, baseCount: 0, headCount: head.length };
  }
  const base = parseAllowlist(JSON.parse(baseText));
  const baseKeys = new Set(base.map((e) => `${e.path}::${e.consumer}`));
  const added = [...headKeys].filter((k) => !baseKeys.has(k));
  if (added.length) {
    return {
      ok: false,
      baseCount: base.length,
      headCount: head.length,
      reason: `allowlist grew vs ${preferredBase}: ${added.join(", ")}`,
    };
  }
  return { ok: true, baseCount: base.length, headCount: head.length };
}

const isMain =
  process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const { findings, scanned } = scanDimLinkRawKeys(repoRoot);
  const allowlist = loadAllowlistFile(join(repoRoot, ALLOWLIST_REL));
  const unexpected = findingsOutsideAllowlist(findings, allowlist);
  const shrink = checkAllowlistOnlyShrinks({ repoRoot });

  const text = [
    "## DIM-link raw key boundary",
    "",
    `Scanned **${scanned}** lib Dart files under \`flutter/\`.`,
    `Allowlist entries: **${allowlist.length}** (base ${shrink.baseCount} → head ${shrink.headCount}).`,
    "",
    unexpected.length
      ? [
          "Unexpected raw key reads (not allowlisted):",
          ...unexpected.map(
            (f) => `- \`${f.path}:${f.line}\` key=\`${f.key}\` — ${f.excerpt}`,
          ),
        ].join("\n")
      : "No unexpected raw DIM loadout key reads outside the decoder.",
    "",
    shrink.ok
      ? `Allowlist shrink check: ok (${shrink.reason || "subset of base"})`
      : `Allowlist shrink check: FAIL — ${shrink.reason}`,
    "",
  ].join("\n");

  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, text, { flag: "a" });
  }
  console.log(text);

  if (scanned === 0) {
    console.error("::error::DIM-link raw key scan found 0 files");
    process.exit(1);
  }
  if (!shrink.ok) {
    console.error("::error::DIM-link raw-keys allowlist must only shrink");
    process.exit(1);
  }
  if (unexpected.length) {
    console.error("::error::DIM-link raw key boundary failed");
    process.exit(1);
  }
  console.log("dim-link-raw-keys: ok");
}
