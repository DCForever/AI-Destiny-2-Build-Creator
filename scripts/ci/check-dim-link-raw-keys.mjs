#!/usr/bin/env node
/**
 * Ban raw DIM loadout Map/JSON key reads outside the decode module.
 *
 * Keys: items, itemType, bucket, bucketHash, equipped, mods,
 * socketOverrides, subclass, parameters.
 *
 * Self-tests: test/ci/check-dim-link-raw-keys.self-test.mjs
 * Allowlist: scripts/ci/dim-link-raw-keys-allowlist.json (shrink-only vs BASE_REF)
 * Non-DIM sources: scripts/ci/dim-link-non-dim-raw-sources.json (shrink-only;
 *   must never reference CachedDimLoadout / dimLoadout)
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

export const ALLOWLIST_REL = "scripts/ci/dim-link-raw-keys-allowlist.json";
export const NON_DIM_REL = "scripts/ci/dim-link-non-dim-raw-sources.json";

const KEY_ALT = DIM_RAW_KEYS.map((k) =>
  k.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"),
).join("|");

/**
 * Bracket/index read of a banned key.
 * Negative lookahead rejects true assignment `] =` but keeps `]==` / `]!=`.
 */
export const RAW_KEY_SUBSCRIPT_RE = new RegExp(
  String.raw`\[\s*['"](?:${KEY_ALT})['"]\s*\](?!\s*=(?!=))`,
  "gs",
);

/** Map methods that also count as reading a banned key. */
export const RAW_KEY_METHOD_RE = new RegExp(
  String.raw`\.(?:remove|containsKey|putIfAbsent)\s*\(\s*['"](?:${KEY_ALT})['"]`,
  "g",
);

export const DIM_TYPE_REF_RE = /\bCachedDimLoadout\b|\bdimLoadout\b/;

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

function lineOfIndex(text, index) {
  let line = 1;
  for (let i = 0; i < index && i < text.length; i++) {
    if (text[i] === "\n") line += 1;
  }
  return line;
}

function excerptAt(text, index) {
  const start = text.lastIndexOf("\n", index - 1) + 1;
  let end = text.indexOf("\n", index);
  if (end < 0) end = text.length;
  return text.slice(start, end).trim().slice(0, 160);
}

/**
 * @param {string} text
 * @param {string} [filePath]
 * @returns {{ path: string, key: string, line: number, excerpt: string, kind: string }[]}
 */
export function findRawKeyReadsInText(text, filePath = "") {
  const cleaned = stripDartComments(text);
  const out = [];
  const path = normalizePath(filePath);

  RAW_KEY_SUBSCRIPT_RE.lastIndex = 0;
  let m;
  while ((m = RAW_KEY_SUBSCRIPT_RE.exec(cleaned)) !== null) {
    const keyMatch = m[0].match(/['"]([^'"]+)['"]/);
    out.push({
      path,
      key: keyMatch ? keyMatch[1] : "?",
      line: lineOfIndex(cleaned, m.index),
      excerpt: excerptAt(cleaned, m.index),
      kind: "subscript",
    });
  }

  RAW_KEY_METHOD_RE.lastIndex = 0;
  while ((m = RAW_KEY_METHOD_RE.exec(cleaned)) !== null) {
    const keyMatch = m[0].match(/['"]([^'"]+)['"]/);
    out.push({
      path,
      key: keyMatch ? keyMatch[1] : "?",
      line: lineOfIndex(cleaned, m.index),
      excerpt: excerptAt(cleaned, m.index),
      kind: "method",
    });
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
 * @returns {{ findings: ReturnType<typeof findRawKeyReadsInText>, scanned: number, fileTexts: Map<string, string> }}
 */
export function scanDimLinkRawKeys(repoRoot) {
  const root = join(repoRoot, "flutter");
  const findings = [];
  const fileTexts = new Map();
  let scanned = 0;
  if (!existsSync(root)) return { findings, scanned, fileTexts };
  for (const abs of walkLibDart(root)) {
    const rel = normalizePath(relative(repoRoot, abs));
    if (!isScannedDartPath(rel)) continue;
    scanned += 1;
    const text = readFileSync(abs, "utf8");
    fileTexts.set(rel, text);
    if (isAllowedDecoderPath(rel)) continue;
    findings.push(...findRawKeyReadsInText(text, rel));
  }
  return { findings, scanned, fileTexts };
}

/**
 * @param {unknown} raw
 * @returns {{ consumer: string, path: string, keys: string[], symbol: string, fixPr: string }[]}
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
    const symbol = String(row.symbol || "").trim();
    const keys = Array.isArray(row.keys)
      ? [...row.keys.map((k) => String(k))].sort()
      : [];
    if (!consumer || !path || !fixPr || !symbol || !keys.length) {
      throw new Error(
        `allowlist[${i}] needs consumer, path, keys, symbol, fixPr (got ${JSON.stringify(row)})`,
      );
    }
    return { consumer, path, keys, symbol, fixPr };
  });
}

/**
 * @param {unknown} raw
 * @returns {{ path: string, reason: string }[]}
 */
export function parseNonDimSources(raw) {
  if (!Array.isArray(raw)) {
    throw new Error("nonDimRawSources must be a JSON array");
  }
  return raw.map((row, i) => {
    if (!row || typeof row !== "object") {
      throw new Error(`nonDimRawSources[${i}] must be an object`);
    }
    const path = normalizePath(String(row.path || "").trim());
    const reason = String(row.reason || "").trim();
    if (!path || !reason) {
      throw new Error(
        `nonDimRawSources[${i}] needs path + reason (got ${JSON.stringify(row)})`,
      );
    }
    return { path, reason };
  });
}

export function loadAllowlistFile(absPath) {
  if (!existsSync(absPath)) return [];
  return parseAllowlist(JSON.parse(readFileSync(absPath, "utf8")));
}

export function loadNonDimSourcesFile(absPath) {
  if (!existsSync(absPath)) return [];
  return parseNonDimSources(JSON.parse(readFileSync(absPath, "utf8")));
}

/**
 * @param {ReturnType<typeof findRawKeyReadsInText>} findings
 * @param {ReturnType<typeof parseAllowlist>} allowlist
 * @param {ReturnType<typeof parseNonDimSources>} nonDim
 */
export function findingsOutsideAllowlist(findings, allowlist, nonDim = []) {
  const nonDimPaths = new Set(nonDim.map((n) => n.path));
  return findings.filter((f) => {
    if (nonDimPaths.has(f.path)) return false;
    return !allowlist.some((a) => {
      if (a.path !== f.path) return false;
      return a.keys.includes(f.key);
    });
  });
}

/**
 * Non-DIM sources must never reference CachedDimLoadout / dimLoadout.
 * @returns {{ path: string, excerpt: string }[]}
 */
export function nonDimDimTypeViolations(nonDim, fileTexts) {
  const out = [];
  for (const n of nonDim) {
    const text = fileTexts.get(n.path);
    if (text == null) {
      out.push({
        path: n.path,
        excerpt: "file missing from scan tree",
      });
      continue;
    }
    const cleaned = stripDartComments(text);
    if (DIM_TYPE_REF_RE.test(cleaned)) {
      out.push({
        path: n.path,
        excerpt: excerptAt(cleaned, cleaned.search(DIM_TYPE_REF_RE)),
      });
    }
  }
  return out;
}

function entryIdentity(e) {
  return `${e.path}::${e.consumer}`;
}

function keysIdentity(keys) {
  return [...keys].sort().join(",");
}

/**
 * Allowlist may only shrink vs BASE_REF — entries and per-entry keys.
 * Fail closed when preferredBase does not resolve.
 * "No allowlist at base" only when the ref exists.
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

  try {
    sh(`git rev-parse --verify ${preferredBase}`);
  } catch {
    return {
      ok: false,
      baseCount: 0,
      headCount: head.length,
      reason: `BASE_REF does not resolve: ${preferredBase}`,
    };
  }

  let baseText = "";
  try {
    baseText = sh(`git show ${preferredBase}:${ALLOWLIST_REL} 2>/dev/null`);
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
  const baseById = new Map(base.map((e) => [entryIdentity(e), e]));
  const headById = new Map(head.map((e) => [entryIdentity(e), e]));

  const added = [...headById.keys()].filter((k) => !baseById.has(k));
  if (added.length) {
    return {
      ok: false,
      baseCount: base.length,
      headCount: head.length,
      reason: `allowlist grew vs ${preferredBase}: ${added.join(", ")}`,
    };
  }

  const widened = [];
  for (const [id, headEntry] of headById) {
    const baseEntry = baseById.get(id);
    if (!baseEntry) continue;
    const baseKeys = new Set(baseEntry.keys);
    const newKeys = headEntry.keys.filter((k) => !baseKeys.has(k));
    if (newKeys.length) {
      widened.push(`${id} +[${newKeys.join(",")}]`);
    }
  }
  if (widened.length) {
    return {
      ok: false,
      baseCount: base.length,
      headCount: head.length,
      reason: `allowlist keys widened vs ${preferredBase}: ${widened.join("; ")}`,
    };
  }

  return {
    ok: true,
    baseCount: base.length,
    headCount: head.length,
    reason: `subset of base (keys checked; ${keysIdentity(head.flatMap((e) => e.keys))})`,
  };
}

/** Non-DIM list may only shrink vs BASE_REF (by path). */
export function checkNonDimOnlyShrinks(opts = {}) {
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
  const head = loadNonDimSourcesFile(join(repoRoot, NON_DIM_REL));

  try {
    sh(`git rev-parse --verify ${preferredBase}`);
  } catch {
    return {
      ok: false,
      baseCount: 0,
      headCount: head.length,
      reason: `BASE_REF does not resolve: ${preferredBase}`,
    };
  }

  let baseText = "";
  try {
    baseText = sh(`git show ${preferredBase}:${NON_DIM_REL} 2>/dev/null`);
  } catch {
    return {
      ok: true,
      baseCount: 0,
      headCount: head.length,
      reason: "base has no nonDimRawSources yet (baseline introduction)",
    };
  }
  const base = parseNonDimSources(JSON.parse(baseText));
  const basePaths = new Set(base.map((e) => e.path));
  const added = head.map((e) => e.path).filter((p) => !basePaths.has(p));
  if (added.length) {
    return {
      ok: false,
      baseCount: base.length,
      headCount: head.length,
      reason: `nonDimRawSources grew vs ${preferredBase}: ${added.join(", ")}`,
    };
  }
  return { ok: true, baseCount: base.length, headCount: head.length };
}

const isMain =
  process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const { findings, scanned, fileTexts } = scanDimLinkRawKeys(repoRoot);
  const allowlist = loadAllowlistFile(join(repoRoot, ALLOWLIST_REL));
  const nonDim = loadNonDimSourcesFile(join(repoRoot, NON_DIM_REL));
  const unexpected = findingsOutsideAllowlist(findings, allowlist, nonDim);
  const dimTypeHits = nonDimDimTypeViolations(nonDim, fileTexts);
  const shrink = checkAllowlistOnlyShrinks({ repoRoot });
  const nonDimShrink = checkNonDimOnlyShrinks({ repoRoot });

  const text = [
    "## DIM-link raw key boundary",
    "",
    `Scanned **${scanned}** lib Dart files under \`flutter/\`.`,
    `Allowlist entries: **${allowlist.length}** (base ${shrink.baseCount} → head ${shrink.headCount}).`,
    `nonDimRawSources: **${nonDim.length}** (base ${nonDimShrink.baseCount} → head ${nonDimShrink.headCount}).`,
    "",
    unexpected.length
      ? [
          "Unexpected raw key reads (not allowlisted / non-DIM):",
          ...unexpected.map(
            (f) =>
              `- \`${f.path}:${f.line}\` key=\`${f.key}\` (${f.kind}) — ${f.excerpt}`,
          ),
        ].join("\n")
      : "No unexpected raw DIM loadout key reads outside the decoder.",
    "",
    dimTypeHits.length
      ? [
          "nonDimRawSources reference CachedDimLoadout/dimLoadout:",
          ...dimTypeHits.map((f) => `- \`${f.path}\` — ${f.excerpt}`),
        ].join("\n")
      : "nonDimRawSources have no CachedDimLoadout/dimLoadout refs.",
    "",
    shrink.ok
      ? `Allowlist shrink check: ok (${shrink.reason || "subset of base"})`
      : `Allowlist shrink check: FAIL — ${shrink.reason}`,
    nonDimShrink.ok
      ? `nonDim shrink check: ok (${nonDimShrink.reason || "subset of base"})`
      : `nonDim shrink check: FAIL — ${nonDimShrink.reason}`,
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
  if (!nonDimShrink.ok) {
    console.error("::error::DIM-link nonDimRawSources must only shrink");
    process.exit(1);
  }
  if (dimTypeHits.length) {
    console.error("::error::nonDimRawSources must not reference DIM types");
    process.exit(1);
  }
  if (unexpected.length) {
    console.error("::error::DIM-link raw key boundary failed");
    process.exit(1);
  }
  console.log("dim-link-raw-keys: ok");
}
