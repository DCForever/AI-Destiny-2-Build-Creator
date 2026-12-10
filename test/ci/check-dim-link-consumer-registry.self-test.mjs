#!/usr/bin/env node
/** Fail-closed fixtures for scripts/ci/check-dim-link-consumer-registry.mjs */
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import {
  derivePublicApiFromDefiningPaths,
  findApiCallSitesInText,
  findTopLevelPublicFunctionNames,
  loadRegistry,
  parseRegistryJson,
  scanResolverCallSites,
  uncoveredCallSites,
} from "../../scripts/ci/check-dim-link-consumer-registry.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "../..");

ok("parseRegistryJson rejects empty consumers", () => {
  let threw = false;
  try {
    parseRegistryJson(JSON.stringify({ definingPaths: [], consumers: [] }));
  } catch {
    threw = true;
  }
  if (!threw) throw new Error("expected throw");
});

ok("findApiCallSitesInText finds calls and flags definitions", () => {
  const sites = findApiCallSitesInText(
    `
MockBuild enrichMockBuildFromDimLoadout(MockBuild b) {
  return enrichMockBuildFromDimLoadout(b);
}
`,
    ["enrichMockBuildFromDimLoadout"],
    "flutter/x.dart",
  );
  if (sites.length < 2) throw new Error(JSON.stringify(sites));
  if (!sites.some((s) => s.isDefinition)) {
    throw new Error(`expected definition: ${JSON.stringify(sites)}`);
  }
  if (!sites.some((s) => !s.isDefinition)) {
    throw new Error(`expected call: ${JSON.stringify(sites)}`);
  }
});

ok("uncovered call site fails when path missing from registry", () => {
  const registry = loadRegistry(repoRoot);
  const scan = {
    scanned: 1,
    sites: [
      {
        path: "flutter/apps/windows_host/lib/evil/new_consumer.dart",
        api: "enrichMockBuildFromDimLoadout",
        line: 3,
        excerpt: "enrichMockBuildFromDimLoadout(b)",
        isDefinition: false,
      },
    ],
  };
  const { uncovered } = uncoveredCallSites(scan, registry);
  if (!uncovered.length) throw new Error("expected uncovered");
});

ok("registered path stays quiet for listed APIs", () => {
  const registry = loadRegistry(repoRoot);
  const scan = {
    scanned: 1,
    sites: [
      {
        path: "flutter/apps/windows_host/lib/builds_mock/builds_mock_presentation.dart",
        api: "enrichMockBuildFromDimLoadout",
        line: 10,
        excerpt: "enrichMockBuildFromDimLoadout(",
        isDefinition: false,
      },
    ],
  };
  const { uncovered } = uncoveredCallSites(scan, registry);
  if (uncovered.length) throw new Error(JSON.stringify(uncovered));
});

ok("new resolver API on already-registered path fails", () => {
  const registry = loadRegistry(repoRoot);
  // fill_in_weapon_apply only lists enrichMockBuildFromDimLoadout
  const scan = {
    scanned: 1,
    sites: [
      {
        path: "flutter/apps/windows_host/lib/fill_in/fill_in_weapon_apply.dart",
        api: "extractFillInPiecesFromDimLoadout",
        line: 40,
        excerpt: "extractFillInPiecesFromDimLoadout(",
        isDefinition: false,
      },
    ],
  };
  const { uncovered } = uncoveredCallSites(scan, registry);
  if (
    !uncovered.some((u) =>
      String(u.reason).includes("not listed for registered path"),
    )
  ) {
    throw new Error(`expected per-path API fail: ${JSON.stringify(uncovered)}`);
  }
});

ok("real registry JSON: live scan has no missingDrivers/missingPaths/empty paths", () => {
  const registry = loadRegistry(repoRoot);
  const scan = scanResolverCallSites(repoRoot, registry);
  const {
    uncovered,
    missingDrivers,
    missingPaths,
    emptyPathDrivers,
  } = uncoveredCallSites(scan, registry);
  if (missingDrivers.length) {
    throw new Error(`missingDrivers: ${missingDrivers.join(",")}`);
  }
  if (missingPaths.length) {
    throw new Error(`missingPaths: ${JSON.stringify(missingPaths)}`);
  }
  if (emptyPathDrivers.length) {
    throw new Error(`emptyPathDrivers: ${emptyPathDrivers.join(",")}`);
  }
  if (uncovered.length) {
    throw new Error(`uncovered on real tree: ${JSON.stringify(uncovered)}`);
  }
  const opt = registry.consumers.find((c) => c.fixtureDriver === "optimize");
  const gap = registry.consumers.find(
    (c) => c.fixtureDriver === "armor-pool-gap",
  );
  if (!(opt?.paths || []).length) throw new Error("optimize needs paths");
  if (!(gap?.paths || []).length) throw new Error("armor-pool-gap needs paths");
});

ok("derivePublicApi picks top-level public functions (not hardcoded list)", () => {
  const names = findTopLevelPublicFunctionNames(`
class IgnoreMe {
  void hidden() {}
}
CachedDimLoadoutMatch matchCachedDimLoadout({required List loadouts}) {
  return matchCachedDimLoadout(loadouts: loadouts);
}
void resolveDimLoadoutGear() {}
void _privateHelper() {}
`);
  if (!names.includes("matchCachedDimLoadout")) {
    throw new Error(`missing match: ${names}`);
  }
  if (!names.includes("resolveDimLoadoutGear")) {
    throw new Error(`missing resolveDimLoadoutGear: ${names}`);
  }
  if (names.includes("_privateHelper") || names.includes("hidden")) {
    throw new Error(`leaked private/member: ${names}`);
  }
});

ok("planted public resolver API is derived and catches unregistered calls", () => {
  const root = mkdtempSync(join(tmpdir(), "dim-reg-api-"));
  const defDir = join(
    root,
    "flutter/packages/domain/lib/src/dim_loadouts",
  );
  mkdirSync(defDir, { recursive: true });
  writeFileSync(
    join(defDir, "parse_cached_dim_loadouts.dart"),
    `
CachedDimLoadoutsParseResult parseCachedDimLoadouts(String raw) {
  return CachedDimLoadoutsParseResult();
}
List resolveDimLoadoutGear(CachedDimLoadout loadout) {
  return const [];
}
`,
  );
  const evil = join(root, "flutter/apps/windows_host/lib/evil");
  mkdirSync(evil, { recursive: true });
  writeFileSync(
    join(evil, "caller.dart"),
    "void f(CachedDimLoadout l) { resolveDimLoadoutGear(l); }\n",
  );
  mkdirSync(join(root, "scripts/ci"), { recursive: true });
  const registryJson = {
    definingPaths: [
      "flutter/packages/domain/lib/src/dim_loadouts/parse_cached_dim_loadouts.dart",
    ],
    publicApi: [],
    consumers: [
      {
        id: "domain-parse",
        paths: [
          "flutter/packages/domain/lib/src/dim_loadouts/parse_cached_dim_loadouts.dart",
        ],
        apis: ["parseCachedDimLoadouts"],
        fixtureDriver: "parse",
        isDefining: true,
      },
      ...[
        "match",
        "detail-grid",
        "fill-in-dry-run",
        "apply-dry-run",
        "optimize",
        "armor-pool-gap",
        "domain-resolve",
      ].map((fixtureDriver) => ({
        id: fixtureDriver,
        paths:
          fixtureDriver === "optimize" || fixtureDriver === "armor-pool-gap"
            ? [
                "flutter/apps/windows_host/lib/optimize/builds_optimize_controller.dart",
              ]
            : [],
        apis: [],
        fixtureDriver,
      })),
    ],
  };
  writeFileSync(
    join(root, "scripts/ci/dim-link-consumer-registry.json"),
    JSON.stringify(registryJson),
  );
  mkdirSync(join(root, "flutter/apps/windows_host/lib/optimize"), {
    recursive: true,
  });
  writeFileSync(
    join(
      root,
      "flutter/apps/windows_host/lib/optimize/builds_optimize_controller.dart",
    ),
    "// no calls\n",
  );

  const derived = derivePublicApiFromDefiningPaths(
    root,
    registryJson.definingPaths,
    [],
  );
  if (!derived.includes("resolveDimLoadoutGear")) {
    throw new Error(`derived missed planted API: ${derived}`);
  }
  if (!derived.includes("parseCachedDimLoadouts")) {
    throw new Error(`derived missed parse: ${derived}`);
  }

  const registry = { ...registryJson, publicApi: derived };
  const scan = scanResolverCallSites(root, registry);
  const { uncovered } = uncoveredCallSites(scan, registry);
  if (
    !uncovered.some(
      (u) =>
        u.api === "resolveDimLoadoutGear" && u.path.includes("caller.dart"),
    )
  ) {
    throw new Error(
      `expected unregistered resolveDimLoadoutGear call: ${JSON.stringify(uncovered)}`,
    );
  }
});

ok("temp tree with new consumer fails registry coverage", () => {
  const root = mkdtempSync(join(tmpdir(), "dim-reg-"));
  const lib = join(root, "flutter/apps/windows_host/lib/evil");
  mkdirSync(lib, { recursive: true });
  writeFileSync(
    join(lib, "new_consumer.dart"),
    "void f() { enrichMockBuildFromDimLoadout(b); }\n",
  );
  // Minimal defining stubs so derivePublicApi works when loading... we pass
  // a hand registry here instead.
  const registry = {
    publicApi: ["enrichMockBuildFromDimLoadout", "parseCachedDimLoadouts"],
    definingPaths: [],
    consumers: [
      {
        id: "builds-enrichment",
        paths: [
          "flutter/apps/windows_host/lib/builds_mock/builds_mock_presentation.dart",
        ],
        apis: ["enrichMockBuildFromDimLoadout"],
        fixtureDriver: "detail-grid",
      },
      ...[
        "parse",
        "match",
        "fill-in-dry-run",
        "apply-dry-run",
        "optimize",
        "armor-pool-gap",
        "domain-resolve",
      ].map((fixtureDriver) => ({
        id: fixtureDriver,
        paths:
          fixtureDriver === "optimize" || fixtureDriver === "armor-pool-gap"
            ? ["flutter/apps/windows_host/lib/optimize/builds_optimize_controller.dart"]
            : [],
        apis: [],
        fixtureDriver,
      })),
    ],
  };
  mkdirSync(
    join(root, "flutter/apps/windows_host/lib/builds_mock"),
    { recursive: true },
  );
  writeFileSync(
    join(
      root,
      "flutter/apps/windows_host/lib/builds_mock/builds_mock_presentation.dart",
    ),
    "void e() { enrichMockBuildFromDimLoadout(b); }\n",
  );
  mkdirSync(join(root, "flutter/apps/windows_host/lib/optimize"), {
    recursive: true,
  });
  writeFileSync(
    join(
      root,
      "flutter/apps/windows_host/lib/optimize/builds_optimize_controller.dart",
    ),
    "// no resolver calls\n",
  );
  const scan = scanResolverCallSites(root, registry);
  const { uncovered } = uncoveredCallSites(scan, registry);
  if (!uncovered.some((u) => u.path.includes("new_consumer.dart"))) {
    throw new Error(
      `expected new_consumer uncovered: ${JSON.stringify(uncovered)}`,
    );
  }
});

console.log("check-dim-link-consumer-registry.self-test: ok");
