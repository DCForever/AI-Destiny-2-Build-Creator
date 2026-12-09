/**
 * Weakened-test analysis (production gate logic under scripts/ci/).
 * Self-tests: test/ci/check-weakened-tests.self-test.mjs
 */
import { execSync } from "node:child_process";
import { readdirSync, readFileSync, statSync } from "node:fs";

export function stripComments(src) {
  let out = "";
  let i = 0;
  while (i < src.length) {
    if (src[i] === "/" && src[i + 1] === "/") {
      i += 2;
      while (i < src.length && src[i] !== "\n") i += 1;
      continue;
    }
    if (src[i] === "/" && src[i + 1] === "*") {
      i += 2;
      while (i < src.length && !(src[i] === "*" && src[i + 1] === "/")) i += 1;
      i += 2;
      continue;
    }
    out += src[i++];
  }
  return out;
}

const ASSERT_RE = /\b(expectLater|expect|verify|assert\w*)\s*\(/;
/**
 * skip: true | skip: 'reason' | skip: <expr> | @Skip |
 * it/test/describe .skip/.only | xit / xtest / xdescribe
 */
const SKIP_WEAK_RE =
  /\bskip\s*:\s*(?:true\b|'[^']*'|"[^"]*"|\S)|@Skip\b|\b(?:it|test|describe)\.(?:skip|only)\s*\(|\bx(?:it|test|describe)\s*\(/;
const NEGATIVE_ASSERT_RE =
  /\b(expectLater|expect|verify|assert\w*)\s*\([\s\S]{0,200}?\b(isFalse|isEmpty|throwsA|throws|refuse|ReadFailed|instanceNotOwned|doesNotFit|EnergyCostUnknown|notUnlocked|failClosed|isNull)\b/i;
const ROOT_EXISTS_PAD_RE =
  /\bexpect\s*\(\s*[A-Za-z_][\w.]*\.existsSync\s*\(\s*\)\s*,\s*(?:isTrue|true|equals\s*\(\s*true\s*\))\b/;
const PAD_REASON_RE = /\breason\s*:\s*['"]pad[^'"]*['"]/i;
/** Trivial never-fail pads: expect(1, 1) / expect(x, isNotNull). */
const TRIVIAL_PAD_RE =
  /\bexpect\s*\(\s*1\s*,\s*1\s*\)|\bexpect\s*\(\s*[A-Za-z_][\w.]*\s*,\s*isNotNull\b/;
/**
 * Nullable receiver + isNot(equals(...)) never fails when the left side is null
 * (null is not equal to the forbidden value). Replaces isNotNull poorly.
 */
const NULLABLE_ISNOT_EQUALS_PAD_RE =
  /\bexpect\s*\(\s*[A-Za-z_][\w.]*\?\.\w[\w.]*\s*,\s*isNot\s*\(\s*equals\s*\(/;
/** Tautological matchers that never meaningfully constrain the value. */
export const TAUTOLOGY_ISA_RE = /\bisA\s*<\s*(?:Object|dynamic)\s*>\s*\(/;
export const TAUTOLOGY_ANYTHING_RE =
  /\bexpect\s*\(\s*[^,]+,\s*anything\s*\)/;
/**
 * Existence / isNotEmpty checks OR'd inside an expect — either side alone
 * can pass without proving the intended state (Skeptic #117/#118).
 */
export const TAUTOLOGY_OR_EXISTS_RE =
  /\bexpect\s*\(\s*[^;]*?(?:\.existsSync\s*\(|\.evaluate\s*\(\s*\)\s*\.\s*isNotEmpty)[^;]*?\|\|[^;]*?(?:\.existsSync\s*\(|\.evaluate\s*\(\s*\)\s*\.\s*isNotEmpty)[^;]*?,\s*(?:isTrue|true|equals\s*\(\s*true\s*\))/;
/**
 * Same-operand tautology (always true), both orders + optional parens:
 * `x || !x`, `!x || x`, `(a) || !(a)`, `!(a) || (a)`, dotted receivers.
 */
export const TAUTOLOGY_SAME_OPERAND_OR_NOT_RE =
  /(?:!\s*)?(\w[\w.!?]*)\s*\|\|\s*!\s*\1\b|!\s*(\w[\w.!?]*)\s*\|\|\s*\2\b|\(\s*(\w[\w.!?]*)\s*\)\s*\|\|\s*!\s*\(\s*\3\s*\)|!\s*\(\s*(\w[\w.!?]*)\s*\)\s*\|\|\s*\(\s*\4\s*\)/;
const REAL_IMPORT_RE =
  /(?:^|[;\n])\s*(?:import|export)\s+['"]([^'"]+)['"]/gm;

/**
 * Gate / CI paths — pattern sources here must set ci-runner, not fail tests.
 * Includes test/ci/ so gutting detector self-tests still flags review.
 */
export function isCiGatePath(path) {
  if (!path) return false;
  return (
    path.startsWith("scripts/ci/") ||
    path.startsWith(".github/") ||
    path.startsWith("test/ci/")
  );
}

/** @deprecated use isCiGatePath — test/ci/ is now a gate path. */
export function isDetectorSelfTestPath(path) {
  return isCiGatePath(path) && path.startsWith("test/ci/");
}

export function isTestPath(path) {
  if (!path) return false;
  if (isCiGatePath(path)) return false;
  if (/(^|\/)__tests__\//.test(path)) return true;
  if (/(^|\/)test(s)?\//.test(path)) return true;
  if (/_test\.(dart|ts|tsx|js|mjs|py|go)$/i.test(path)) return true;
  if (/\.test\.(ts|tsx|js|mjs)$/i.test(path)) return true;
  return false;
}

export function resolveBase(preferred) {
  const sh = (c) => execSync(c, { encoding: "utf8" }).trim();
  try {
    sh(`git rev-parse --verify ${preferred}`);
    return preferred;
  } catch {
    throw new Error(
      `Base ref missing or unresolvable: ${preferred} (fail closed; no HEAD~1 fallback)`,
    );
  }
}

const PACKAGE_LIB_ROOTS = {
  destiny2_windows_host: "flutter/apps/windows_host/lib",
  destiny2_web_host: "flutter/apps/web_host/lib",
  destiny2_mobile_host: "flutter/apps/mobile_host/lib",
  destiny2_app: "flutter/packages/app/lib",
  destiny2_domain: "flutter/packages/domain/lib",
  destiny2_bungie: "flutter/packages/bungie/lib",
  destiny2_db: "flutter/packages/db/lib",
  destiny2_storage: "flutter/packages/storage/lib",
  destiny2_manifest: "flutter/packages/manifest/lib",
  destiny2_ui_flutter: "flutter/packages/ui_flutter/lib",
  destiny2_ui_tokens: "flutter/packages/ui_tokens/lib",
  destiny2_sandbox_data: "flutter/packages/sandbox_data/lib",
};

export function resolveDartImportToRepoPath(importUri, fromPath = "") {
  if (!importUri) return null;
  const pkg = importUri.match(/^package:([^/]+)\/(.+)$/);
  if (pkg) {
    const root = PACKAGE_LIB_ROOTS[pkg[1]];
    return root ? `${root}/${pkg[2]}`.replace(/\\/g, "/") : null;
  }
  if (
    !(importUri.startsWith("./") || importUri.startsWith("../")) ||
    !fromPath
  ) {
    return null;
  }
  const parts = fromPath.replace(/\\/g, "/").split("/");
  parts.pop();
  for (const seg of importUri.split("/")) {
    if (seg === "." || seg === "") continue;
    if (seg === "..") parts.pop();
    else parts.push(seg);
  }
  return parts.join("/");
}

export function normalizeAssertForPadCompare(line) {
  return stripComments(line)
    .replace(/\breason\s*:\s*['"][^'"]*['"]/g, "")
    .replace(/\s+/g, " ")
    .trim();
}

/**
 * Classify tautological Dart assert snippets (single line or short multi-line).
 * @returns {string|null} detail kind or null
 */
export function classifyTautologicalAssert(text) {
  const clean = stripComments(text || "").replace(/\s+/g, " ").trim();
  if (!clean) return null;
  if (TAUTOLOGY_ISA_RE.test(clean)) {
    if (/\bisA\s*<\s*Object\s*>/.test(clean)) return "isA<Object>()";
    if (/\bisA\s*<\s*dynamic\s*>/.test(clean)) return "isA<dynamic>()";
    return "isA<Object|dynamic>()";
  }
  if (TAUTOLOGY_ANYTHING_RE.test(clean)) return "expect(..., anything)";
  if (TAUTOLOGY_OR_EXISTS_RE.test(clean)) {
    return "or-ed existence / isNotEmpty checks";
  }
  if (TAUTOLOGY_SAME_OPERAND_OR_NOT_RE.test(clean)) {
    return "same-operand || !operand";
  }
  return null;
}

/**
 * Scan a full Dart test source for tautological asserts.
 * Joins expect( ... ) spanning a few lines so OR'd finders are caught.
 * @returns {{ line: number, detail: string, snippet: string }[]}
 */
export function findTautologicalAssertsInSource(src) {
  const clean = stripComments(src || "");
  const findings = [];
  const lines = clean.split("\n");
  for (let i = 0; i < lines.length; i++) {
    const start = lines[i];
    if (!/\bexpect\s*\(/.test(start) && !/\bisA\s*</.test(start)) continue;
    let chunk = start;
    let end = i;
    // Pull a few following lines until we likely closed the expect.
    while (end + 1 < lines.length && end - i < 8) {
      const opens = (chunk.match(/\(/g) || []).length;
      const closes = (chunk.match(/\)/g) || []).length;
      if (opens > 0 && closes >= opens) break;
      end += 1;
      chunk += ` ${lines[end]}`;
    }
    const detail = classifyTautologicalAssert(chunk);
    if (detail) {
      findings.push({
        line: i + 1,
        detail,
        snippet: chunk.trim().slice(0, 160),
      });
    }
  }
  return findings;
}

function countAsserts(line) {
  const clean = stripComments(line);
  const re = new RegExp(ASSERT_RE.source, "g");
  let n = 0;
  while (re.exec(clean)) n += 1;
  return n;
}

const SKIP_ARG_RE =
  /\bskip\s*:\s*(?:true\b|'[^']*'|"[^"]*")/;

/**
 * Line ranges (1-based, inclusive) of Dart `group` / `test` / `testWidgets`
 * bodies marked `skip: true` or `skip: '…'` (Skeptic #121).
 * @param {string} src
 * @returns {{ start: number, end: number }[]}
 */
export function findSkippedBodyLineRanges(src) {
  const clean = stripComments(src || "");
  const ranges = [];
  const openerRe = /\b(group|testWidgets|test)\s*\(/g;
  let m;
  while ((m = openerRe.exec(clean))) {
    const callStart = m.index;
    let i = callStart + m[0].length;
    let depth = 1;
    let bodyOpen = -1;
    // Scan args until callback `{` at paren depth 1, or call closes.
    while (i < clean.length && depth > 0) {
      const ch = clean[i];
      if (ch === "(") depth += 1;
      else if (ch === ")") {
        depth -= 1;
        if (depth === 0) break;
      } else if (ch === "{" && depth === 1) {
        const args = clean.slice(callStart, i);
        if (SKIP_ARG_RE.test(args)) {
          bodyOpen = i;
        }
        break;
      }
      i += 1;
    }
    if (bodyOpen < 0) continue;
    let brace = 0;
    let j = bodyOpen;
    for (; j < clean.length; j++) {
      if (clean[j] === "{") brace += 1;
      else if (clean[j] === "}") {
        brace -= 1;
        if (brace === 0) break;
      }
    }
    if (brace !== 0) continue;
    const startLine = clean.slice(0, bodyOpen).split("\n").length;
    const endLine = clean.slice(0, j + 1).split("\n").length;
    ranges.push({ start: startLine, end: endLine });
  }
  return ranges;
}

export function lineInSkippedRange(line, ranges) {
  return (ranges || []).some((r) => line >= r.start && line <= r.end);
}

/**
 * Map unified-diff added lines that look like asserts to new-file line numbers.
 * @returns {{ path: string, line: number, text: string }[]}
 */
export function findAddedAssertLinesWithNumbers(diff) {
  const out = [];
  let cur = null;
  let newLine = 0;
  for (const line of (diff || "").split("\n")) {
    const file = line.match(/^diff --git a\/(.+) b\/(.+)$/);
    if (file) {
      cur = file[2];
      newLine = 0;
      continue;
    }
    const hunk = line.match(/^@@\s+-(\d+)(?:,\d+)?\s+\+(\d+)(?:,\d+)?\s+@@/);
    if (hunk) {
      newLine = Number(hunk[2]);
      continue;
    }
    if (!cur || isCiGatePath(cur) || !isTestPath(cur)) continue;
    if (line.startsWith("+") && !line.startsWith("+++")) {
      const body = line.slice(1);
      if (ASSERT_RE.test(stripComments(body))) {
        out.push({ path: cur, line: newLine, text: body });
      }
      newLine += 1;
    } else if (line.startsWith("-") && !line.startsWith("---")) {
      // removed — do not advance newLine
    } else if (line.startsWith(" ") || line === "") {
      newLine += 1;
    }
  }
  return out;
}

function detectLoosening(removed, added) {
  const tips = [];
  const rm = stripComments(removed);
  const ad = stripComments(added);
  if (
    /(?:==|equals\s*\(|toEqual\s*\()/.test(rm) &&
    !/(?:>=|greaterThanOrEqualTo|toBeGreaterThanOrEqual)/.test(rm) &&
    /(?:>=|greaterThanOrEqualTo|toBeGreaterThanOrEqual)/.test(ad)
  ) {
    tips.push("eq-to-gte");
  }
  if (/\bfindsOneWidget\b/.test(rm) && /\bfindsWidgets\b/.test(ad)) {
    tips.push("one-to-widgets");
  }
  if (/\bfindsNothing\b/.test(rm) && /\bfindsWidgets\b/.test(ad)) {
    tips.push("nothing-to-widgets");
  }
  // expect(x?.id, y.id) / expect(x.id, y.id) loosened to expect(x?.field, …)
  // (exact id assert on Apply path rewritten as a looser field equality).
  const idRm = rm.match(
    /\bexpect\s*\(\s*([A-Za-z_][\w.?]*)(?:\?\.|\.)id\b/,
  );
  const fieldAd = ad.match(
    /\bexpect\s*\(\s*([A-Za-z_][\w.?]*)(?:\?\.|\.)(?!id\b)([A-Za-z_][\w]*)\b/,
  );
  if (idRm && fieldAd) {
    const recvRm = idRm[1].replace(/\?$/g, "");
    const recvAd = fieldAd[1].replace(/\?$/g, "");
    if (recvRm === recvAd) {
      tips.push("id-to-field");
    }
  }
  // expect(x, isNotNull) → expect(x?.field, isNot(equals(...))) (null-safe pad).
  if (
    /\bisNotNull\b/.test(rm) &&
    NULLABLE_ISNOT_EQUALS_PAD_RE.test(ad)
  ) {
    tips.push("isnull-to-nullable-isnot-equals");
  }
  return tips;
}

function flushHunkLoosening(removed, added, st) {
  for (const rm of removed) {
    for (const ad of added) {
      for (const tip of detectLoosening(rm, ad)) {
        st.loose.push(tip);
      }
    }
  }
}

export function deletedProductionPaths(nameStatusLines = []) {
  const out = [];
  for (const line of nameStatusLines) {
    if (!line.trim()) continue;
    const [status, ...rest] = line.split("\t");
    if (!status.startsWith("D")) continue;
    const path = rest[rest.length - 1];
    if (!path || isTestPath(path) || isCiGatePath(path)) continue;
    out.push(path.replace(/\\/g, "/"));
  }
  return out;
}

export function extractDartPublicTopLevelNames(src) {
  const clean = stripComments(src || "");
  const names = new Set();
  const pats = [
    /^(?:(?:abstract|sealed|base|final|interface)\s+)*(?:class|enum|mixin|typedef|extension)\s+([A-Za-z_][\w]*)/gm,
    /^(?:(?:String|bool|int|double|num|void|dynamic|Object|Future|List|Map|Set|Iterable|Stream)\b[\w<>,\s?]*)\s+([a-zA-Z_][\w]*)\s*\(/gm,
    /^const\s+(?:[A-Za-z_][\w.<>?\s]*\s+)?([a-zA-Z_][\w]*)\s*=/gm,
  ];
  for (const re of pats) {
    let m;
    while ((m = re.exec(clean))) names.add(m[1]);
  }
  return names;
}

export function testImportsDeletedProduction(
  testPath,
  baseTestSource,
  deletedProd,
  readBaseFile,
) {
  const deleted = deletedProd instanceof Set ? deletedProd : new Set(deletedProd);
  if (!deleted.size || !baseTestSource) return false;
  const cleanSrc = stripComments(baseTestSource);
  const seen = new Set();
  const queue = [];
  const barrelDeleted = new Set();
  REAL_IMPORT_RE.lastIndex = 0;
  let m;
  while ((m = REAL_IMPORT_RE.exec(cleanSrc))) queue.push(m[1]);
  while (queue.length) {
    const uri = queue.shift();
    if (!uri || seen.has(uri)) continue;
    seen.add(uri);
    const resolved = resolveDartImportToRepoPath(uri, testPath);
    if (!resolved) continue;
    if (deleted.has(resolved)) return true;
    if (!readBaseFile || !/\.dart$/i.test(resolved)) continue;
    let barrel;
    try {
      barrel = readBaseFile(resolved);
    } catch {
      barrel = null;
    }
    if (!barrel) continue;
    const barrelClean = stripComments(barrel);
    REAL_IMPORT_RE.lastIndex = 0;
    let em;
    while ((em = REAL_IMPORT_RE.exec(barrelClean))) {
      if (!/\bexport\s+['"]/.test(em[0])) continue;
      const expUri = em[1];
      if (expUri.startsWith("package:")) {
        queue.push(expUri);
        continue;
      }
      const rel = resolveDartImportToRepoPath(
        expUri.startsWith(".") ? expUri : `./${expUri}`,
        resolved,
      );
      if (rel && deleted.has(rel)) barrelDeleted.add(rel);
      if (rel) seen.add(`path:${rel}`);
    }
  }
  if (!barrelDeleted.size || !readBaseFile) return false;
  for (const delPath of barrelDeleted) {
    let delSrc;
    try {
      delSrc = readBaseFile(delPath);
    } catch {
      delSrc = null;
    }
    if (!delSrc) continue;
    for (const name of extractDartPublicTopLevelNames(delSrc)) {
      if (name.length < 2) continue;
      const esc = name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      if (new RegExp(`\\b${esc}\\b`).test(cleanSrc)) return true;
    }
  }
  return false;
}

/**
 * @param {string} diff
 * @param {string[]} [nameStatusLines]
 * @param {{
 *   deletedProductionPaths?: string[],
 *   readBaseFile?: Function,
 *   readHeadFile?: Function,
 * }} [options]
 */
export function analyzeWeakenedDiff(diff, nameStatusLines = [], options = {}) {
  const safety =
    /(skeptic_|fail_closed|ownership|guard|undo|apply_socket|cache_write|path_guard|no_dismantle)/i;
  const deletedProd = new Set(
    (options.deletedProductionPaths || deletedProductionPaths(nameStatusLines)).map(
      (p) => p.replace(/\\/g, "/"),
    ),
  );
  const readBaseFile = options.readBaseFile;
  const readHeadFile = options.readHeadFile;
  const files = new Map();
  const state = (p) => {
    if (!files.has(p)) {
      files.set(p, {
        rm: 0,
        add: 0,
        loose: [],
        neg: false,
        skipWeak: false,
        hit: false,
        deletedFile: false,
        addedAssertLines: [],
      });
    }
    return files.get(p);
  };

  for (const line of nameStatusLines) {
    if (!line.trim()) continue;
    const [status, ...rest] = line.split("\t");
    if (status.startsWith("R") && rest.length >= 2) {
      const [from, to] = rest;
      if (isTestPath(from) && !isTestPath(to)) {
        const st = state(from);
        st.hit = true;
        st.rm += 1;
        st.loose.push("test-path-renamed-away");
      }
    }
    if (status.startsWith("D")) {
      const path = rest[rest.length - 1];
      if (isTestPath(path)) {
        const st = state(path);
        st.hit = true;
        st.rm += 1;
        st.deletedFile = true;
        st.loose.push("test-file-deleted");
      }
    }
  }

  let cur = null;
  let hunkRemoved = [];
  let hunkAdded = [];
  const endHunk = () => {
    if (cur && isTestPath(cur) && (hunkRemoved.length || hunkAdded.length)) {
      flushHunkLoosening(hunkRemoved, hunkAdded, state(cur));
    }
    hunkRemoved = [];
    hunkAdded = [];
  };

  for (const line of diff.split("\n")) {
    const m = line.match(/^diff --git a\/(.+) b\/(.+)$/);
    if (m) {
      endHunk();
      cur = m[2];
      continue;
    }
    if (line.startsWith("@@")) {
      endHunk();
      continue;
    }
    if (!cur || isCiGatePath(cur) || !isTestPath(cur)) continue;
    const st = state(cur);
    st.hit = true;
    if (line.startsWith("-") && !line.startsWith("---")) {
      const body = line.slice(1);
      st.rm += countAsserts(body);
      hunkRemoved.push(body);
    } else if (line.startsWith("+") && !line.startsWith("+++")) {
      const body = line.slice(1);
      const n = countAsserts(body);
      st.add += n;
      hunkAdded.push(body);
      if (n > 0) st.addedAssertLines.push(body);
      if (SKIP_WEAK_RE.test(stripComments(body))) st.skipWeak = true;
      if (NEGATIVE_ASSERT_RE.test(stripComments(body))) st.neg = true;
    }
  }
  endHunk();

  const findings = [];
  for (const [path, st] of files) {
    if (!st.hit || isCiGatePath(path)) continue;

    const padNorms = new Map();
    for (const al of st.addedAssertLines) {
      const clean = stripComments(al);
      if (!ASSERT_RE.test(clean) && !TAUTOLOGY_ISA_RE.test(clean)) continue;
      const tautology = classifyTautologicalAssert(clean);
      if (tautology) {
        findings.push({
          path,
          kind: "tautological-assert",
          detail: tautology,
        });
        continue;
      }
      if (!ASSERT_RE.test(clean)) continue;
      if (
        PAD_REASON_RE.test(clean) ||
        ROOT_EXISTS_PAD_RE.test(clean) ||
        TRIVIAL_PAD_RE.test(clean) ||
        NULLABLE_ISNOT_EQUALS_PAD_RE.test(clean)
      ) {
        findings.push({
          path,
          kind: "padding-assert",
          detail: clean.trim().slice(0, 120),
        });
        continue;
      }
      const norm = normalizeAssertForPadCompare(al);
      if (!norm || !ASSERT_RE.test(norm)) continue;
      if (/^(expectLater|expect|verify|assert\w*)\s*\(\s*$/i.test(norm)) continue;
      if (norm.length < 24) continue;
      padNorms.set(norm, (padNorms.get(norm) || 0) + 1);
    }
    for (const [norm, count] of padNorms) {
      if (count >= 2) {
        findings.push({
          path,
          kind: "padding-assert",
          detail: `identical-assert-x${count}: ${norm.slice(0, 100)}`,
        });
      }
    }

    const dropped = st.rm > 0 && st.add - st.rm < 0;
    const fileDeleted = st.deletedFile || st.loose.includes("test-file-deleted");
    let retired = false;
    if ((dropped || fileDeleted) && deletedProd.size && readBaseFile) {
      let baseSrc = null;
      try {
        baseSrc = readBaseFile(path);
      } catch {
        baseSrc = null;
      }
      if (
        baseSrc &&
        testImportsDeletedProduction(path, baseSrc, deletedProd, readBaseFile)
      ) {
        retired = true;
        findings.push({
          path,
          kind: "retired-test",
          detail: fileDeleted
            ? "test-file-deleted; imported production file deleted in this PR"
            : `assert-drop rm ${st.rm} add ${st.add}; imported production file deleted in this PR`,
        });
      }
    }

    if (!retired && dropped) {
      findings.push({
        path,
        kind: "dropped-asserts",
        detail: `rm ${st.rm} add ${st.add}`,
      });
    }
    for (const tip of st.loose) {
      if (retired && tip === "test-file-deleted") continue;
      findings.push({ path, kind: "loosened-matcher", detail: tip });
    }
    if (st.skipWeak) {
      findings.push({
        path,
        kind: "test-weakening",
        detail: "added skip / @Skip / *.skip",
      });
    }
    if (safety.test(path) && st.hit && st.rm > 0 && !st.neg) {
      findings.push({
        path,
        kind: "safety-test-no-negative",
        detail: "changed safety test without a negative-case assert",
      });
    }
  }

  // Assert edits inside skip: true / skip: '…' groups never execute (Skeptic #121).
  if (readHeadFile) {
    const added = findAddedAssertLinesWithNumbers(diff);
    const rangesByPath = new Map();
    for (const hit of added) {
      if (!rangesByPath.has(hit.path)) {
        let headSrc = null;
        try {
          headSrc = readHeadFile(hit.path);
        } catch {
          headSrc = null;
        }
        rangesByPath.set(
          hit.path,
          headSrc ? findSkippedBodyLineRanges(headSrc) : [],
        );
      }
      const ranges = rangesByPath.get(hit.path) || [];
      if (lineInSkippedRange(hit.line, ranges)) {
        findings.push({
          path: hit.path,
          kind: "assert-in-skipped-test",
          detail: `assert edited inside skip:true/@Skip body @${hit.line}: ${hit.text.trim().slice(0, 100)}`,
        });
      }
    }
  }

  return findings;
}

/** retired-test is review-noted but non-blocking. */
export function failingWeakenedFindings(findings) {
  return findings.filter((f) => f.kind !== "retired-test");
}

/**
 * Full-tree scan of Dart tests for tautological asserts (CI + self-test proof).
 * @param {{ root?: string, readFile?: (path: string, enc?: string) => string }} [opts]
 */
export function scanDartTestsForTautologies(opts = {}) {
  const root = (opts.root || "flutter").replace(/\\/g, "/");
  const readFile = opts.readFile || ((p) => readFileSync(p, "utf8"));
  const files = [];
  const walk = (dir) => {
    let entries;
    try {
      entries = readdirSync(dir);
    } catch {
      return;
    }
    for (const name of entries) {
      const p = `${dir}/${name}`.replace(/\\/g, "/");
      let st;
      try {
        st = statSync(p);
      } catch {
        continue;
      }
      if (st.isDirectory()) {
        if (
          name === ".dart_tool" ||
          name === "build" ||
          name === "node_modules"
        ) {
          continue;
        }
        walk(p);
        continue;
      }
      if (/_test\.dart$/i.test(name)) files.push(p);
    }
  };
  walk(root);
  const findings = [];
  for (const path of files) {
    let src;
    try {
      src = readFile(path, "utf8");
    } catch {
      continue;
    }
    if (!src) continue;
    for (const hit of findTautologicalAssertsInSource(src)) {
      findings.push({
        path,
        kind: "tautological-assert",
        detail: `${hit.detail} @${hit.line}: ${hit.snippet}`,
      });
    }
  }
  return findings;
}
