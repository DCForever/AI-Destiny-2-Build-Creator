#!/usr/bin/env node
/** Fail-closed fixtures for scripts/ci/check-monorepo-layout.mjs */
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  checkMonorepoLayout,
  findStrayPubspecs,
} from "../../scripts/ci/check-monorepo-layout.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

function makeValidTree(root) {
  mkdirSync(join(root, "flutter/packages"), { recursive: true });
  mkdirSync(join(root, "flutter/apps"), { recursive: true });
  writeFileSync(
    join(root, "package.json"),
    JSON.stringify({ name: "mono", private: true, type: "module" }),
  );
  writeFileSync(join(root, "flutter/pubspec.yaml"), "name: workspace\n");
}

ok("valid layout passes", () => {
  const root = mkdtempSync(join(tmpdir(), "mono-layout-ok-"));
  try {
    makeValidTree(root);
    const { ok: passed, findings } = checkMonorepoLayout(root);
    if (!passed) throw new Error(JSON.stringify(findings));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("root src/ fails", () => {
  const root = mkdtempSync(join(tmpdir(), "mono-layout-src-"));
  try {
    makeValidTree(root);
    mkdirSync(join(root, "src/app"), { recursive: true });
    const { ok: passed, findings } = checkMonorepoLayout(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("`src/`"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("root web/ fails", () => {
  const root = mkdtempSync(join(tmpdir(), "mono-layout-web-"));
  try {
    makeValidTree(root);
    mkdirSync(join(root, "web/NextJS"), { recursive: true });
    const { ok: passed, findings } = checkMonorepoLayout(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("`web/`"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("root next dependency fails", () => {
  const root = mkdtempSync(join(tmpdir(), "mono-layout-next-"));
  try {
    makeValidTree(root);
    writeFileSync(
      join(root, "package.json"),
      JSON.stringify({
        name: "mono",
        dependencies: { next: "15.0.0" },
      }),
    );
    const { ok: passed, findings } = checkMonorepoLayout(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("`next`"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("stray pubspec outside flutter fails", () => {
  const root = mkdtempSync(join(tmpdir(), "mono-layout-pub-"));
  try {
    makeValidTree(root);
    mkdirSync(join(root, "packages/domain"), { recursive: true });
    writeFileSync(join(root, "packages/domain/pubspec.yaml"), "name: leak\n");
    const stray = findStrayPubspecs(root);
    if (!stray.includes("packages/domain/pubspec.yaml")) {
      throw new Error(JSON.stringify(stray));
    }
    const { ok: passed, findings } = checkMonorepoLayout(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("outside flutter"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("missing flutter/pubspec fails", () => {
  const root = mkdtempSync(join(tmpdir(), "mono-layout-missing-"));
  try {
    writeFileSync(join(root, "package.json"), "{}");
    // flutter dirs missing entirely
    const { ok: passed, findings } = checkMonorepoLayout(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("flutter/pubspec.yaml"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

console.log("check-monorepo-layout.self-test: ok");
