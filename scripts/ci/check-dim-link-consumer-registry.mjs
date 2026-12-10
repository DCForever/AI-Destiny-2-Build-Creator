#!/usr/bin/env node
/**
 * Derived DIM-link consumer registry gate.
 *
 * Finds every lib call site of the resolver public API and fails when a call
 * site is not covered by scripts/ci/dim-link-consumer-registry.json (the same
 * registry the shared fixture suite drives).
 *
 * Per registered path: only the APIs listed for that consumer may be called.
 *
 * Self-tests: test/ci/check-dim-link-consumer-registry.self-test.mjs
 */
import { readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";
import { stripDartComments, normalizePath } from "./check-dim-link-raw-keys.mjs";

export const REGISTRY_REL = "scripts/ci/dim-link-consumer-registry.json";

export const REQUIRED_FIXTURE_DRIVERS = [
  "parse",
  "match",
  "detail-grid",
  "fill-in-dry-run",
  "apply-dry-run",
  "optimize",
  "armor-pool-gap",
  "domain-resolve",
];

const DART_DECL_KEYWORDS = new Set([
  "if",
  "for",
  "while",
  "switch",
  "catch",
  "return",
  "assert",
  "throw",
  "await",
  "yield",
  "new",
  "super",
  "this",
  "class",
  "enum",
  "mixin",
  "extension",
  "typedef",
  "import",
  "export",
  "part",
  "library",
  "get",
  "set",
  "factory",
  "operator",
]);

/**
 * Top-level public function names in a Dart lib file (brace-depth 0).
 * Requires a return-type token before the name; skips private `_name`,
 * class/enum/extension bodies, and control keywords.
 * @param {string} text
 * @returns {string[]}
 */
export function findTopLevelPublicFunctionNames(text) {
  const cleaned = stripDartComments(text || "");
  const names = new Set();
  let depth = 0;
  for (let i = 0; i < cleaned.length; i++) {
    const ch = cleaned[i];
    if (ch === '"' || ch === "'") {
      const quote = ch;
      i += 1;
      while (i < cleaned.length) {
        if (cleaned[i] === "\\") {
          i += 2;
          continue;
        }
        if (cleaned[i] === quote) break;
        i += 1;
      }
      continue;
    }
    if (ch === "{") {
      depth += 1;
      continue;
    }
    if (ch === "}") {
      depth = Math.max(0, depth - 1);
      continue;
    }
    if (depth !== 0 || ch !== "(") continue;

    let j = i - 1;
    while (j >= 0 && /\s/.test(cleaned[j])) j -= 1;
    const nameEnd = j + 1;
    while (j >= 0 && /[A-Za-z0-9_]/.test(cleaned[j])) j -= 1;
    const name = cleaned.slice(j + 1, nameEnd);
    if (!name || name.startsWith("_") || DART_DECL_KEYWORDS.has(name)) continue;
    if (j >= 0 && cleaned[j] === ".") continue; // method / cascade call

    let k = j;
    while (k >= 0 && /\s/.test(cleaned[k])) k -= 1;
    if (k < 0 || !/[\w>\]?]/.test(cleaned[k])) continue; // need return type (incl. T?)

    const before = cleaned.slice(Math.max(0, k - 48), k + 1);
    if (/\b(?:class|enum|mixin|extension|typedef)\s+[\w.]*$/.test(before)) {
      continue;
    }
    names.add(name);
  }
  return [...names].sort();
}

/**
 * Derive publicApi from top-level public functions in definingPaths.
 * Falls back to registry.publicApi only when derivation finds nothing.
 * @param {string} repoRoot
 * @param {string[]} definingPaths
 * @param {string[]} fallback
 */
export function derivePublicApiFromDefiningPaths(
  repoRoot,
  definingPaths,
  fallback = [],
) {
  const found = new Set();
  for (const rel of definingPaths || []) {
    const abs = join(repoRoot, rel);
    let text;
    try {
      text = readFileSync(abs, "utf8");
    } catch {
      continue;
    }
    for (const name of findTopLevelPublicFunctionNames(text)) {
      found.add(name);
    }
  }
  if (found.size) return [...found].sort();
  return [...fallback].map(String).sort();
}

/**
 * @param {string} text
 * @returns {object}
 */
export function parseRegistryJson(text) {
  const raw = JSON.parse(text);
  if (!raw || typeof raw !== "object") {
    throw new Error("registry must be an object");
  }
  if (!Array.isArray(raw.definingPaths)) {
    throw new Error("registry.definingPaths must be an array");
  }
  if (!Array.isArray(raw.consumers) || !raw.consumers.length) {
    throw new Error("registry.consumers must be a non-empty array");
  }
  if (raw.publicApi != null && !Array.isArray(raw.publicApi)) {
    throw new Error("registry.publicApi must be an array when present");
  }
  return raw;
}

export function loadRegistry(repoRoot) {
  const raw = parseRegistryJson(
    readFileSync(join(repoRoot, REGISTRY_REL), "utf8"),
  );
  const publicApi = derivePublicApiFromDefiningPaths(
    repoRoot,
    raw.definingPaths,
    raw.publicApi || [],
  );
  if (!publicApi.length) {
    throw new Error("could not derive or load publicApi");
  }
  return { ...raw, publicApi };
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
 * Call sites: `apiName(` after comment strip (definitions also match).
 * @param {string} text
 * @param {string[]} apis
 * @param {string} filePath
 */
export function findApiCallSitesInText(text, apis, filePath = "") {
  const cleaned = stripDartComments(text);
  const out = [];
  const lines = cleaned.split("\n");
  for (const api of apis) {
    const re = new RegExp(String.raw`\b${api}\s*\(`, "g");
    for (let li = 0; li < lines.length; li++) {
      const line = lines[li];
      re.lastIndex = 0;
      if (!re.test(line)) continue;
      const trimmed = line.trim();
      const looksLikeDefinition =
        /^(?:return|final|var|const|await|if|while|for|throw|yield)\b/.test(
          trimmed,
        ) === false &&
        new RegExp(
          String.raw`^(?:[\w.?<>\[\],\s]+?\s)+${api}\s*\(`,
        ).test(trimmed) &&
        !trimmed.includes(`= ${api}`) &&
        !new RegExp(String.raw`\.\s*${api}\s*\(`).test(trimmed);
      out.push({
        path: normalizePath(filePath),
        api,
        line: li + 1,
        excerpt: trimmed.slice(0, 160),
        isDefinition: looksLikeDefinition,
      });
    }
  }
  return out;
}

/**
 * @param {string} repoRoot
 * @param {{ publicApi: string[] }} registry
 */
export function scanResolverCallSites(repoRoot, registry) {
  const apis = registry.publicApi;
  const root = join(repoRoot, "flutter");
  const sites = [];
  let scanned = 0;
  for (const abs of walkLibDart(root)) {
    const rel = normalizePath(relative(repoRoot, abs));
    if (!rel.includes("/lib/") || rel.includes("/test/")) continue;
    scanned += 1;
    sites.push(
      ...findApiCallSitesInText(readFileSync(abs, "utf8"), apis, rel),
    );
  }
  return { sites, scanned };
}

/**
 * Map path → union of allowed APIs from all consumers listing that path.
 * @param {object} registry
 */
export function allowedApisByPath(registry) {
  const map = new Map();
  for (const c of registry.consumers) {
    for (const p of c.paths || []) {
      const np = normalizePath(p);
      if (!map.has(np)) map.set(np, new Set());
      for (const api of c.apis || []) map.get(np).add(api);
    }
  }
  return map;
}

/**
 * @param {{ sites: ReturnType<typeof findApiCallSitesInText>, scanned: number }} scan
 * @param {ReturnType<typeof parseRegistryJson> & { publicApi: string[] }} registry
 */
export function uncoveredCallSites(scan, registry) {
  const allowed = allowedApisByPath(registry);
  const coveredPaths = new Set(allowed.keys());
  const drivers = new Set(
    registry.consumers.map((c) => c.fixtureDriver).filter(Boolean),
  );
  const missingDrivers = REQUIRED_FIXTURE_DRIVERS.filter(
    (d) => !drivers.has(d),
  );

  const uncovered = [];
  for (const site of scan.sites) {
    if (site.isDefinition) continue;
    if (!coveredPaths.has(site.path)) {
      uncovered.push({ ...site, reason: "call site path not in registry" });
      continue;
    }
    const apis = allowed.get(site.path);
    if (!apis.has(site.api)) {
      uncovered.push({
        ...site,
        reason: `api '${site.api}' not listed for registered path`,
      });
    }
  }

  // Every consumer path with apis must have at least one definition or call hit
  // for those APIs (defining files only have definitions).
  const missingPaths = [];
  for (const c of registry.consumers) {
    for (const p of c.paths || []) {
      const np = normalizePath(p);
      if (!(c.apis || []).length) {
        // Real path required even with empty apis — just verify file is listed.
        continue;
      }
      const hit = scan.sites.some(
        (s) => s.path === np && (c.apis || []).includes(s.api),
      );
      if (!hit) missingPaths.push({ id: c.id, path: np });
    }
  }

  // Consumers that claim fixture drivers for optimize/armor-pool-gap must have paths.
  const emptyPathDrivers = [];
  for (const c of registry.consumers) {
    if (
      (c.fixtureDriver === "optimize" ||
        c.fixtureDriver === "armor-pool-gap") &&
      !(c.paths || []).length
    ) {
      emptyPathDrivers.push(c.id);
    }
  }

  return { uncovered, missingDrivers, missingPaths, emptyPathDrivers };
}

const isMain =
  process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const registry = loadRegistry(repoRoot);
  const scan = scanResolverCallSites(repoRoot, registry);
  const { uncovered, missingDrivers, missingPaths, emptyPathDrivers } =
    uncoveredCallSites(scan, registry);

  const text = [
    "## DIM-link consumer registry",
    "",
    `Scanned **${scan.scanned}** lib Dart files; **${scan.sites.length}** API hits.`,
    `publicApi (${registry.publicApi.length}): ${registry.publicApi.join(", ")}`,
    `Consumers registered: **${registry.consumers.length}**.`,
    "",
    uncovered.length
      ? [
          "Uncovered / disallowed call sites:",
          ...uncovered.map(
            (s) =>
              `- \`${s.path}:${s.line}\` \`${s.api}\` — ${s.reason} — ${s.excerpt}`,
          ),
        ].join("\n")
      : "All resolver call sites are listed with matching per-path APIs.",
    "",
    missingDrivers.length
      ? `Missing fixture drivers: ${missingDrivers.join(", ")}`
      : "Required fixture drivers present.",
    missingPaths.length
      ? [
          "Registry paths with no matching API hits:",
          ...missingPaths.map((m) => `- ${m.id}: \`${m.path}\``),
        ].join("\n")
      : "",
    emptyPathDrivers.length
      ? `optimize/armor-pool-gap consumers missing paths: ${emptyPathDrivers.join(", ")}`
      : "",
    "",
  ]
    .filter(Boolean)
    .join("\n");

  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, text, { flag: "a" });
  }
  console.log(text);

  if (scan.scanned === 0) {
    console.error("::error::DIM-link consumer registry scan found 0 files");
    process.exit(1);
  }
  if (
    uncovered.length ||
    missingDrivers.length ||
    missingPaths.length ||
    emptyPathDrivers.length
  ) {
    console.error("::error::DIM-link consumer registry failed");
    process.exit(1);
  }
  console.log("dim-link-consumer-registry: ok");
}
