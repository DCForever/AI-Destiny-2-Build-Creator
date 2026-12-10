#!/usr/bin/env node
/** Fail-closed fixtures for scripts/ci/check-dim-link-consumer-registry.mjs */
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import {
  findApiCallSitesInText,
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
