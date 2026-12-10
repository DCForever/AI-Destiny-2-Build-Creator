#!/usr/bin/env node
/** Fail-closed fixtures for scripts/ci/check-dim-link-raw-keys.mjs */
import { mkdtempSync, mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  checkAllowlistOnlyShrinks,
  findingsOutsideAllowlist,
  findRawKeyReadsInText,
  isAllowedDecoderPath,
  isScannedDartPath,
  parseAllowlist,
  scanDimLinkRawKeys,
} from "../../scripts/ci/check-dim-link-raw-keys.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

ok("fires on planted raw items key read", () => {
  const f = findRawKeyReadsInText("final items = map['items'];", "x.dart");
  if (!f.some((x) => x.key === "items")) throw new Error(JSON.stringify(f));
});

ok("fires on itemType / bucketHash / socketOverrides / parameters", () => {
  const src = `
    final t = row["itemType"];
    final b = row['bucketHash'];
    final s = row['socketOverrides'];
    final p = row['parameters'];
    final e = row['equipped'];
  `;
  const f = findRawKeyReadsInText(src);
  const keys = new Set(f.map((x) => x.key));
  for (const k of [
    "itemType",
    "bucketHash",
    "socketOverrides",
    "parameters",
    "equipped",
  ]) {
    if (!keys.has(k)) throw new Error(`missing ${k}: ${JSON.stringify(f)}`);
  }
});

ok("assignments are not reads", () => {
  const f = findRawKeyReadsInText("map['items'] = []; map['mods'] = mods;");
  if (f.length) throw new Error(`assignment flagged: ${JSON.stringify(f)}`);
});

ok("comments do not trip the scan", () => {
  const f = findRawKeyReadsInText(
    "// map['items'] is parsed in the decoder\n/* row['subclass'] */\n",
  );
  if (f.length) throw new Error(JSON.stringify(f));
});

ok("decoder path is allowed; random lib path is scanned", () => {
  if (
    !isAllowedDecoderPath(
      "flutter/packages/domain/lib/src/dim_loadouts/parse_cached_dim_loadouts.dart",
    )
  ) {
    throw new Error("decoder must be allowed");
  }
  if (
    !isScannedDartPath(
      "flutter/apps/windows_host/lib/fill_in/fill_in_dialog.dart",
    )
  ) {
    throw new Error("host lib must be scanned");
  }
  if (isScannedDartPath("flutter/packages/domain/test/foo_test.dart")) {
    throw new Error("tests skipped");
  }
});

ok("planted violation in temp tree fails outside allowlist", () => {
  const root = mkdtempSync(join(tmpdir(), "dim-raw-"));
  const lib = join(
    root,
    "flutter/apps/windows_host/lib/evil",
  );
  mkdirSync(lib, { recursive: true });
  writeFileSync(
    join(lib, "evil_dim.dart"),
    "dynamic read(Map m) => m['items'];\n",
  );
  // Need a decoder file so scanned > 0 paths that are allowed exist optionally
  const dec = join(
    root,
    "flutter/packages/domain/lib/src/dim_loadouts",
  );
  mkdirSync(dec, { recursive: true });
  writeFileSync(
    join(dec, "parse_cached_dim_loadouts.dart"),
    "final x = map['items'];\n",
  );
  const { findings, scanned } = scanDimLinkRawKeys(root);
  if (scanned < 2) throw new Error(`expected ≥2 scanned, got ${scanned}`);
  const unexpected = findingsOutsideAllowlist(findings, []);
  if (!unexpected.some((f) => f.path.includes("evil_dim.dart"))) {
    throw new Error(`planted miss: ${JSON.stringify(findings)}`);
  }
  // Decoder path findings are skipped inside scanDimLinkRawKeys
  if (findings.some((f) => f.path.includes("parse_cached_dim_loadouts"))) {
    throw new Error("decoder module must stay quiet");
  }
});

ok("allowlist covers planted path", () => {
  const findings = [
    {
      path: "flutter/apps/windows_host/lib/evil/evil_dim.dart",
      key: "items",
      line: 1,
      excerpt: "m['items']",
    },
  ];
  const allow = parseAllowlist([
    {
      consumer: "evil planted",
      path: "flutter/apps/windows_host/lib/evil/evil_dim.dart",
      keys: ["items"],
      fixPr: "TBD",
    },
  ]);
  if (findingsOutsideAllowlist(findings, allow).length) {
    throw new Error("allowlist should cover");
  }
});

ok("allowlist shrink: added entry fails", () => {
  const root = mkdtempSync(join(tmpdir(), "dim-allow-"));
  mkdirSync(join(root, "scripts/ci"), { recursive: true });
  const rel = "scripts/ci/dim-link-raw-keys-allowlist.json";
  writeFileSync(
    join(root, rel),
    JSON.stringify([
      {
        consumer: "a",
        path: "flutter/a.dart",
        keys: ["items"],
        fixPr: "TBD",
      },
      {
        consumer: "b",
        path: "flutter/b.dart",
        keys: ["mods"],
        fixPr: "TBD",
      },
    ]),
  );
  const r = checkAllowlistOnlyShrinks({
    repoRoot: root,
    preferredBase: "origin/main",
    sh: (cmd) => {
      if (String(cmd).includes("git show")) {
        return JSON.stringify([
          {
            consumer: "a",
            path: "flutter/a.dart",
            keys: ["items"],
            fixPr: "TBD",
          },
        ]);
      }
      throw new Error(`unexpected sh: ${cmd}`);
    },
  });
  if (r.ok) throw new Error("expected fail on allowlist growth");
});

ok("allowlist shrink: removal ok", () => {
  const root = mkdtempSync(join(tmpdir(), "dim-allow2-"));
  mkdirSync(join(root, "scripts/ci"), { recursive: true });
  writeFileSync(
    join(root, "scripts/ci/dim-link-raw-keys-allowlist.json"),
    JSON.stringify([
      {
        consumer: "a",
        path: "flutter/a.dart",
        keys: ["items"],
        fixPr: "TBD",
      },
    ]),
  );
  const r = checkAllowlistOnlyShrinks({
    repoRoot: root,
    preferredBase: "origin/main",
    sh: () =>
      JSON.stringify([
        {
          consumer: "a",
          path: "flutter/a.dart",
          keys: ["items"],
          fixPr: "TBD",
        },
        {
          consumer: "b",
          path: "flutter/b.dart",
          keys: ["mods"],
          fixPr: "TBD",
        },
      ]),
  });
  if (!r.ok) throw new Error(r.reason);
});

console.log("check-dim-link-raw-keys.self-test: ok");
