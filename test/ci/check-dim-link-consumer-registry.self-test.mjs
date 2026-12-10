#!/usr/bin/env node
/** Fail-closed fixtures for scripts/ci/check-dim-link-consumer-registry.mjs */
import { mkdtempSync, mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  findApiCallSitesInText,
  parseRegistryJson,
  scanResolverCallSites,
  uncoveredCallSites,
} from "../../scripts/ci/check-dim-link-consumer-registry.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

const minimalRegistry = {
  publicApi: ["enrichMockBuildFromDimLoadout", "parseCachedDimLoadouts"],
  definingPaths: [
    "flutter/apps/windows_host/lib/fill_in/fill_in_build_mapper.dart",
  ],
  consumers: [
    {
      id: "storage-reader",
      paths: [
        "flutter/packages/storage/lib/src/dim_loadouts/dim_loadouts_reader.dart",
      ],
      apis: ["parseCachedDimLoadouts"],
      fixtureDriver: "parse",
    },
    {
      id: "builds-match",
      paths: [],
      apis: [],
      fixtureDriver: "match",
    },
    {
      id: "builds-enrichment",
      paths: [
        "flutter/apps/windows_host/lib/builds_mock/builds_mock_presentation.dart",
      ],
      apis: ["enrichMockBuildFromDimLoadout"],
      fixtureDriver: "detail-grid",
    },
    {
      id: "fill-in-dry-run",
      paths: [],
      apis: [],
      fixtureDriver: "fill-in-dry-run",
    },
    {
      id: "apply-dry-run",
      paths: [],
      apis: [],
      fixtureDriver: "apply-dry-run",
    },
    {
      id: "optimize",
      paths: [],
      apis: [],
      fixtureDriver: "optimize",
    },
    {
      id: "armor-pool-gap",
      paths: [],
      apis: [],
      fixtureDriver: "armor-pool-gap",
    },
    {
      id: "domain-resolve",
      paths: [],
      apis: [],
      fixtureDriver: "domain-resolve",
    },
  ],
};

ok("parseRegistryJson rejects empty consumers", () => {
  let threw = false;
  try {
    parseRegistryJson(JSON.stringify({ publicApi: ["a"], consumers: [] }));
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
  const { uncovered } = uncoveredCallSites(scan, minimalRegistry);
  if (!uncovered.length) throw new Error("expected uncovered");
});

ok("registered path stays quiet", () => {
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
  const { uncovered, missingDrivers } = uncoveredCallSites(
    scan,
    minimalRegistry,
  );
  if (uncovered.length) throw new Error(JSON.stringify(uncovered));
  if (missingDrivers.length) throw new Error(JSON.stringify(missingDrivers));
});

ok("temp tree with new consumer fails registry coverage", () => {
  const root = mkdtempSync(join(tmpdir(), "dim-reg-"));
  const lib = join(root, "flutter/apps/windows_host/lib/evil");
  mkdirSync(lib, { recursive: true });
  writeFileSync(
    join(lib, "new_consumer.dart"),
    "void f() { enrichMockBuildFromDimLoadout(b); }\n",
  );
  // Also plant a registered path so registry paths with apis are satisfied
  const stor = join(
    root,
    "flutter/packages/storage/lib/src/dim_loadouts",
  );
  mkdirSync(stor, { recursive: true });
  writeFileSync(
    join(stor, "dim_loadouts_reader.dart"),
    "void r() { parseCachedDimLoadouts(t); }\n",
  );
  const pres = join(
    root,
    "flutter/apps/windows_host/lib/builds_mock",
  );
  mkdirSync(pres, { recursive: true });
  writeFileSync(
    join(pres, "builds_mock_presentation.dart"),
    "void e() { enrichMockBuildFromDimLoadout(b); }\n",
  );
  const scan = scanResolverCallSites(root, minimalRegistry);
  const { uncovered } = uncoveredCallSites(scan, minimalRegistry);
  if (!uncovered.some((u) => u.path.includes("new_consumer.dart"))) {
    throw new Error(`expected new_consumer uncovered: ${JSON.stringify(uncovered)}`);
  }
});

console.log("check-dim-link-consumer-registry.self-test: ok");
