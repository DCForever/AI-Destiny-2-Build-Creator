#!/usr/bin/env node
/**
 * Derived DIM-link consumer registry gate.
 *
 * Finds every lib call site of the resolver public API and fails when a call
 * site is not covered by scripts/ci/dim-link-consumer-registry.json (the same
 * registry the shared fixture suite drives).
 *
 * Self-tests: test/ci/check-dim-link-consumer-registry.self-test.mjs
 */
import { readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";
import { stripDartComments, normalizePath } from "./check-dim-link-raw-keys.mjs";

export const REGISTRY_REL = "scripts/ci/dim-link-consumer-registry.json";

/**
 * @param {string} text
 * @returns {unknown}
 */
export function parseRegistryJson(text) {
  const raw = JSON.parse(text);
  if (!raw || typeof raw !== "object") {
    throw new Error("registry must be an object");
  }
  if (!Array.isArray(raw.publicApi) || !raw.publicApi.length) {
    throw new Error("registry.publicApi must be a non-empty array");
  }
  if (!Array.isArray(raw.definingPaths)) {
    throw new Error("registry.definingPaths must be an array");
  }
  if (!Array.isArray(raw.consumers) || !raw.consumers.length) {
    throw new Error("registry.consumers must be a non-empty array");
  }
  return raw;
}

export function loadRegistry(repoRoot) {
  return parseRegistryJson(
    readFileSync(join(repoRoot, REGISTRY_REL), "utf8"),
  );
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
      // Definition: return-type then api(… at statement start, not a call keyword.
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
 * @param {{ sites: ReturnType<typeof findApiCallSitesInText>, scanned: number }} scan
 * @param {ReturnType<typeof parseRegistryJson>} registry
 */
export function uncoveredCallSites(scan, registry) {
  const defining = new Set(
    (registry.definingPaths || []).map((p) => normalizePath(p)),
  );
  const coveredPaths = new Set();
  for (const c of registry.consumers) {
    for (const p of c.paths || []) coveredPaths.add(normalizePath(p));
  }
  const requiredDrivers = new Set([
    "parse",
    "match",
    "detail-grid",
    "fill-in-dry-run",
    "apply-dry-run",
    "optimize",
    "armor-pool-gap",
    "domain-resolve",
  ]);
  const drivers = new Set(
    registry.consumers.map((c) => c.fixtureDriver).filter(Boolean),
  );
  const missingDrivers = [...requiredDrivers].filter((d) => !drivers.has(d));

  const uncovered = [];
  for (const site of scan.sites) {
    if (site.isDefinition) continue;
    if (defining.has(site.path) && coveredPaths.has(site.path)) continue;
    if (defining.has(site.path)) {
      // Definition file may also call siblings; still require registry entry.
      if (!coveredPaths.has(site.path)) {
        uncovered.push({ ...site, reason: "defining path not in consumers" });
      }
      continue;
    }
    if (!coveredPaths.has(site.path)) {
      uncovered.push({ ...site, reason: "call site path not in registry" });
    }
  }

  // Every non-empty consumer path must exist in scan or be defining-only empty-api
  const missingPaths = [];
  for (const c of registry.consumers) {
    for (const p of c.paths || []) {
      const np = normalizePath(p);
      const hit = scan.sites.some((s) => s.path === np);
      if (!hit && (c.apis || []).length) {
        missingPaths.push({ id: c.id, path: np });
      }
    }
  }

  return { uncovered, missingDrivers, missingPaths };
}

const isMain =
  process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const registry = loadRegistry(repoRoot);
  const scan = scanResolverCallSites(repoRoot, registry);
  const { uncovered, missingDrivers, missingPaths } = uncoveredCallSites(
    scan,
    registry,
  );

  const text = [
    "## DIM-link consumer registry",
    "",
    `Scanned **${scan.scanned}** lib Dart files; **${scan.sites.length}** API hits.`,
    `Consumers registered: **${registry.consumers.length}**.`,
    "",
    uncovered.length
      ? [
          "Uncovered call sites:",
          ...uncovered.map(
            (s) =>
              `- \`${s.path}:${s.line}\` \`${s.api}\` — ${s.reason} — ${s.excerpt}`,
          ),
        ].join("\n")
      : "All resolver call sites are listed in the consumer registry.",
    "",
    missingDrivers.length
      ? `Missing fixture drivers: ${missingDrivers.join(", ")}`
      : "Required fixture drivers present.",
    missingPaths.length
      ? [
          "Registry paths with no API hits:",
          ...missingPaths.map((m) => `- ${m.id}: \`${m.path}\``),
        ].join("\n")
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
  if (uncovered.length || missingDrivers.length || missingPaths.length) {
    console.error("::error::DIM-link consumer registry failed");
    process.exit(1);
  }
  console.log("dim-link-consumer-registry: ok");
}
