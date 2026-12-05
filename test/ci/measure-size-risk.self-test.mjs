#!/usr/bin/env node
/**
 * Regression fixtures for scripts/ci/measure-size-risk-lib.mjs.
 * Under top-level test/ci/ (gate path → ci-runner; excluded from production size).
 */
import {
  DEST_DRIVE_RE,
  DELETE_API_RE,
  addedOrRemovedBodies,
  isCiGatePath,
  isExcludedFromProduction,
  isSkillOrMarkdownProsePath,
  measureSizeRisk,
  resolveBase,
  stripCiGateHunks,
  stripSkillOrMarkdownHunks,
} from "../../scripts/ci/measure-size-risk-lib.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

ok("ci-runner on .github without runs-on", () => {
  const r = measureSizeRisk({
    numstat: "1\t0\t.github/workflows/ci.yml",
    nameStatus: "M\t.github/workflows/ci.yml",
    prodPatch: "name: CI\n",
    testPatch: "",
    allPaths: [".github/workflows/ci.yml"],
  });
  if (!r.flags.includes("ci-runner")) throw new Error(JSON.stringify(r));
  if (!r.reviewRequired) throw new Error("expected REVIEW_REQUIRED");
});

ok("ci-runner on scripts/ci libs", () => {
  const r = measureSizeRisk({
    numstat: "10\t0\tscripts/ci/check-weakened-tests-lib.mjs",
    nameStatus: "A\tscripts/ci/check-weakened-tests-lib.mjs",
    prodPatch: "const SKIP = /skip: true/;\n",
    testPatch: "",
    allPaths: ["scripts/ci/check-weakened-tests-lib.mjs"],
  });
  if (!r.flags.includes("ci-runner")) throw new Error(JSON.stringify(r));
});

ok("ci-runner on test/ci self-tests (gate path)", () => {
  if (!isCiGatePath("test/ci/measure-size-risk.self-test.mjs")) {
    throw new Error("test/ci must be a ci gate path");
  }
  const r = measureSizeRisk({
    numstat: "1\t0\tlib/x.dart",
    nameStatus: "M\tlib/x.dart\nM\ttest/ci/measure-size-risk.self-test.mjs",
    prodPatch: "void f() {}",
    testPatch: "",
    allPaths: ["lib/x.dart", "test/ci/measure-size-risk.self-test.mjs"],
  });
  if (!r.flags.includes("ci-runner")) throw new Error(JSON.stringify(r));
});

ok("auth-secrets patterns", () => {
  const r = measureSizeRisk({
    numstat: "1\t0\tsrc/auth.ts",
    nameStatus: "M\tsrc/auth.ts",
    prodPatch: "const h = 'Bearer FAKE';\nrefresh_token storage\n",
    testPatch: "",
    allPaths: ["src/auth.ts"],
  });
  if (!r.flags.includes("auth-secrets")) throw new Error(JSON.stringify(r));
});

ok("network-bind includes HttpServer.bind", () => {
  const r = measureSizeRisk({
    numstat: "1\t0\tsrc/server.dart",
    nameStatus: "M\tsrc/server.dart",
    prodPatch: "await HttpServer.bind('127.0.0.1', 0);\n",
    testPatch: "",
    allPaths: ["src/server.dart"],
  });
  if (!r.flags.includes("network-bind")) throw new Error(JSON.stringify(r));
});

ok("dest-write covers Bungie write APIs", () => {
  const r = measureSizeRisk({
    numstat: "1\t0\tsrc/apply.dart",
    nameStatus: "M\tsrc/apply.dart",
    prodPatch: "client.equipItems(...); TransferItem; InsertSocketPlugFree\n",
    testPatch: "",
    allPaths: ["src/apply.dart"],
  });
  if (!r.flags.includes("dest-write")) throw new Error(JSON.stringify(r));
});

ok("dest-write matches quoted/raw/forward-slash D E Z drives", () => {
  const samples = [
    '"D:\\\\Rips"',
    '"E:\\\\Rips"',
    '"Z:\\\\Media"',
    'r"E:\\Rips"',
    '"E:/Rips"',
    'Directory("D:/RippedDiscs")',
    "'Z:/Media'",
  ];
  for (const s of samples) {
    if (!DEST_DRIVE_RE.test(s)) throw new Error(`DEST_DRIVE_RE missed: ${s}`);
    const r = measureSizeRisk({
      numstat: "1\t0\tsrc/path.dart",
      nameStatus: "M\tsrc/path.dart",
      prodPatch: `final p = ${s};\n`,
      testPatch: "",
      allPaths: ["src/path.dart"],
    });
    if (!r.flags.includes("dest-write")) {
      throw new Error(`dest-write missed for ${s}: ${JSON.stringify(r)}`);
    }
  }
});

ok("deletes flag matches .delete / .deleteSync / .rename / .renameSync", () => {
  const samples = [
    "await file.delete();",
    "file.deleteSync();",
    "await file.rename(other);",
    "file.renameSync(other);",
  ];
  for (const s of samples) {
    if (!DELETE_API_RE.test(s)) throw new Error(`DELETE_API_RE missed: ${s}`);
    const r = measureSizeRisk({
      numstat: "1\t0\tsrc/io.dart",
      nameStatus: "M\tsrc/io.dart",
      prodPatch: `${s}\n`,
      testPatch: "",
      allPaths: ["src/io.dart"],
    });
    if (!r.flags.includes("deletes")) {
      throw new Error(`deletes missed for ${s}: ${JSON.stringify(r)}`);
    }
  }
});

ok("Large or any flag sets reviewRequired", () => {
  const large = measureSizeRisk({
    numstat: "400\t0\tlib/big.dart",
    nameStatus: "A\tlib/big.dart",
    prodPatch: "x\n",
    testPatch: "",
    allPaths: ["lib/big.dart"],
  });
  if (large.size !== "Large" || !large.reviewRequired) {
    throw new Error(JSON.stringify(large));
  }
});

ok("test-weakening scans +/- lines only (not context)", () => {
  const r = measureSizeRisk({
    numstat: "1\t0\tlib/x.dart",
    nameStatus: "M\tlib/x.dart\nM\ttest/a_test.dart",
    prodPatch: "void f() {}",
    testPatch: [
      "diff --git a/test/a_test.dart b/test/a_test.dart",
      "--- a/test/a_test.dart",
      "+++ b/test/a_test.dart",
      "@@ -1,3 +1,3 @@",
      " expect(find.byType(X), findsOneWidget);",
      "-const a = 1;",
      "+const a = 2;",
      " // context still has findsWidgets nearby in real files sometimes",
    ].join("\n"),
    allPaths: ["lib/x.dart", "test/a_test.dart"],
  });
  if (r.flags.includes("test-weakening")) {
    throw new Error(`context-only must not flag: ${JSON.stringify(r)}`);
  }
});

ok("test-weakening detects findsOneWidget→findsWidgets on +/- lines", () => {
  const r = measureSizeRisk({
    numstat: "1\t0\tlib/x.dart",
    nameStatus: "M\tlib/x.dart\nM\ttest/a_test.dart",
    prodPatch: "void f() {}",
    testPatch:
      "-expect(find.byType(X), findsOneWidget);\n+expect(find.byType(X), findsWidgets);\n",
    allPaths: ["lib/x.dart", "test/a_test.dart"],
  });
  if (!r.flags.includes("test-weakening")) throw new Error(JSON.stringify(r));
});

ok("test-weakening flags deleted test files", () => {
  const r = measureSizeRisk({
    numstat: "0\t10\tlib/x.dart\n0\t20\ttest/old_test.dart",
    nameStatus: "M\tlib/x.dart\nD\ttest/old_test.dart",
    prodPatch: "void f() {}",
    testPatch: "",
    allPaths: ["lib/x.dart", "test/old_test.dart"],
  });
  if (!r.flags.includes("test-weakening")) throw new Error(JSON.stringify(r));
});

ok("migrations scans added and removed lines in non-test prod patch", () => {
  const removedOnly = measureSizeRisk({
    numstat: "0\t1\tlib/store.dart",
    nameStatus: "M\tlib/store.dart",
    prodPatch: [
      "diff --git a/lib/store.dart b/lib/store.dart",
      "--- a/lib/store.dart",
      "+++ b/lib/store.dart",
      "@@ -1 +1 @@",
      '-const schemaVersion = 1;',
      "+const unrelated = 1;",
    ].join("\n"),
    testPatch: "",
    allPaths: ["lib/store.dart"],
  });
  if (!removedOnly.flags.includes("migrations")) {
    throw new Error(`removed schemaVersion must flag: ${JSON.stringify(removedOnly)}`);
  }

  const addedHit = measureSizeRisk({
    numstat: "1\t0\tlib/store.dart",
    nameStatus: "M\tlib/store.dart",
    prodPatch: [
      "diff --git a/lib/store.dart b/lib/store.dart",
      "--- a/lib/store.dart",
      "+++ b/lib/store.dart",
      "@@ -1 +1 @@",
      "-const unrelated = 1;",
      "+const schemaVersion = 2;",
    ].join("\n"),
    testPatch: "",
    allPaths: ["lib/store.dart"],
  });
  if (!addedHit.flags.includes("migrations")) {
    throw new Error(`added schemaVersion must flag: ${JSON.stringify(addedHit)}`);
  }

  const contextOnly = measureSizeRisk({
    numstat: "1\t0\tlib/store.dart",
    nameStatus: "M\tlib/store.dart",
    prodPatch: [
      "diff --git a/lib/store.dart b/lib/store.dart",
      "--- a/lib/store.dart",
      "+++ b/lib/store.dart",
      "@@ -1,3 +1,3 @@",
      " const schemaVersion = 1;",
      "-const a = 1;",
      "+const a = 2;",
    ].join("\n"),
    testPatch: "",
    allPaths: ["lib/store.dart"],
  });
  if (contextOnly.flags.includes("migrations")) {
    throw new Error(`context-only schemaVersion must not flag: ${JSON.stringify(contextOnly)}`);
  }

  const testOnly = measureSizeRisk({
    numstat: "1\t0\tlib/x.dart\n2\t0\ttest/store_test.dart",
    nameStatus: "M\tlib/x.dart\nM\ttest/store_test.dart",
    prodPatch: "void f() { const ok = 1; }\n",
    testPatch: "+expect(schemaVersion, 2);\n+ALTER TABLE foo;\n",
    allPaths: ["lib/x.dart", "test/store_test.dart"],
  });
  if (testOnly.flags.includes("migrations")) {
    throw new Error(`test-only schemaVersion must not flag: ${JSON.stringify(testOnly)}`);
  }

  const bodies = addedOrRemovedBodies(
    "+schemaVersion = 1;\n-migration gone;\n context schemaVersion\n",
  );
  if (!bodies.includes("schemaVersion = 1;")) {
    throw new Error("addedOrRemovedBodies missed + line");
  }
  if (!bodies.includes("migration gone")) {
    throw new Error("addedOrRemovedBodies missed removed line");
  }
  if (bodies.includes("context schemaVersion")) {
    throw new Error("addedOrRemovedBodies kept context line");
  }
});

ok("ci-gate hunks stripped from weakening scan", () => {
  const patch = [
    "diff --git a/scripts/ci/measure-size-risk-lib.mjs b/scripts/ci/measure-size-risk-lib.mjs",
    "--- a/scripts/ci/measure-size-risk-lib.mjs",
    "+++ b/scripts/ci/measure-size-risk-lib.mjs",
    "@@ -1 +1 @@",
    "-old",
    "+skip: true findsOneWidget findsWidgets == >=",
  ].join("\n");
  const stripped = stripCiGateHunks(patch);
  if (stripped.includes("skip: true")) throw new Error("gate hunk not stripped");
  const bodies = addedOrRemovedBodies(stripped);
  if (bodies.includes("skip: true")) throw new Error("bodies still have skip");
});

ok("nested paths must not hide production", () => {
  // Markdown prose is excluded (skill/docs prose is not production code).
  if (!isExcludedFromProduction("flutter/packages/app/README.md")) {
    throw new Error("nested README.md should be excluded as markdown prose");
  }
  if (!isExcludedFromProduction("docs/README.md")) {
    throw new Error("docs/README.md should be excluded");
  }
  if (isExcludedFromProduction("packages/foo/fixtures/loader.dart")) {
    throw new Error("nested fixtures must not hide production");
  }
  // Nested docs/ directories must not hide non-markdown production sources.
  if (isExcludedFromProduction("flutter/packages/app/docs/loader.dart")) {
    throw new Error("nested docs/*.dart must not hide production");
  }
  if (!isExcludedFromProduction("flutter/packages/app/docs/note.md")) {
    throw new Error("nested docs/*.md should be excluded as markdown prose");
  }
  if (isExcludedFromProduction("flutter/packages/app/test/helpers/util.dart")) {
    throw new Error("nested test/ helper without _test suffix must not hide production");
  }
  if (!isExcludedFromProduction("flutter/packages/app/test/foo_test.dart")) {
    throw new Error("named *_test.dart should still be excluded");
  }
});

ok("skill-doc prose with InsertSocketPlugFree / dismantle sets NO flags", () => {
  const skillPath =
    ".cursor/skills/verify-destiny-flutter/SKILL.md";
  if (!isSkillOrMarkdownProsePath(skillPath)) {
    throw new Error("skill path must be skill/markdown prose");
  }
  if (!isExcludedFromProduction(skillPath)) {
    throw new Error("skill path must be excluded from production ADDED");
  }
  const skillPatch = [
    `diff --git a/${skillPath} b/${skillPath}`,
    `--- a/${skillPath}`,
    `+++ b/${skillPath}`,
    "@@ -1,0 +1,3 @@",
    "+Use InsertSocketPlugFree only.",
    "+Assert no dismantle/delete kinds.",
    "+DeleteItem is banned.",
  ].join("\n");
  const stripped = stripSkillOrMarkdownHunks(skillPatch);
  if (stripped.includes("InsertSocketPlugFree")) {
    throw new Error("skill hunk must be stripped from content scan");
  }
  const r = measureSizeRisk({
    numstat: `12\t0\t${skillPath}`,
    nameStatus: `M\t${skillPath}`,
    prodPatch: skillPatch,
    testPatch: "",
    allPaths: [skillPath],
  });
  if (r.added !== 0) {
    throw new Error(`skill docs must not count as ADDED: ${JSON.stringify(r)}`);
  }
  if (r.flags.includes("dest-write") || r.flags.includes("deletes")) {
    throw new Error(
      `skill-doc InsertSocketPlugFree/dismantle must set NO flags: ${JSON.stringify(r)}`,
    );
  }
  if (r.flags.length !== 0) {
    throw new Error(`expected empty flags for skill-only diff: ${JSON.stringify(r)}`);
  }
});

ok("lib Dart with same InsertSocketPlugFree / dismantle tokens still flags", () => {
  const libPath = "flutter/packages/app/lib/src/equip/apply_to_character.dart";
  if (isSkillOrMarkdownProsePath(libPath)) {
    throw new Error("lib Dart must not be skill/markdown prose");
  }
  if (isExcludedFromProduction(libPath)) {
    throw new Error("lib Dart must count as production");
  }
  const r = measureSizeRisk({
    numstat: `3\t0\t${libPath}`,
    nameStatus: `M\t${libPath}`,
    prodPatch: [
      `diff --git a/${libPath} b/${libPath}`,
      `--- a/${libPath}`,
      `+++ b/${libPath}`,
      "@@ -1,0 +1,3 @@",
      "+Use InsertSocketPlugFree only.",
      "+Assert no dismantle/delete kinds.",
      "+DeleteItem is banned.",
    ].join("\n"),
    testPatch: "",
    allPaths: [libPath],
  });
  if (r.added !== 3) {
    throw new Error(`lib Dart must count ADDED: ${JSON.stringify(r)}`);
  }
  if (!r.flags.includes("dest-write")) {
    throw new Error(`lib InsertSocketPlugFree must set dest-write: ${JSON.stringify(r)}`);
  }
  if (!r.flags.includes("deletes")) {
    throw new Error(`lib dismantle/DeleteItem must set deletes: ${JSON.stringify(r)}`);
  }
});

ok("missing base fails closed", () => {
  let threw = false;
  try {
    resolveBase("refs/does-not-exist-size-risk");
  } catch {
    threw = true;
  }
  if (!threw) throw new Error("expected throw");
});

console.log("size-risk self-test: ok");
