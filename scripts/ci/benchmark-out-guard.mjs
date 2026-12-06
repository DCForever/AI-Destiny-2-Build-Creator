/**
 * Shared out-path guard for private benchmark / enrich writers (DBD-45).
 *
 * Refuses: Windows dest drives (D:/E:/Z:), symlink / dangling-symlink outs,
 * and in-repo paths when inventoryMode is on (or alwaysInRepoRefuse).
 *
 * Used by scripts/benchmark/enrich-creator-plugs-weapons.mjs and scanned by
 * scripts/ci/check-benchmark-out-writers.mjs.
 */
import {
  existsSync,
  lstatSync,
  realpathSync,
} from "node:fs";
import { dirname, isAbsolute, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

export const DEST_DRIVE_RE = /(?<![A-Za-z])[DdEeZz]:[\\/]/

export const REPO_ROOT = resolve(
  dirname(fileURLToPath(import.meta.url)),
  "../..",
);

export function isPathInsideDir(parentDir, targetPath) {
  const rel = relative(parentDir, targetPath);
  return (
    Boolean(rel) &&
    rel !== "." &&
    !rel.startsWith("..") &&
    !isAbsolute(rel)
  );
}

/**
 * @param {string} outPath
 * @param {{
 *   envName?: string,
 *   inventoryMode?: boolean,
 *   alwaysRefuseInRepo?: boolean,
 *   repoRoot?: string,
 * }} [opts]
 * @returns {string} resolved absolute path
 */
export function assertSafeOutPath(outPath, opts = {}) {
  const envName = opts.envName || "OUT";
  const inventoryMode = Boolean(opts.inventoryMode);
  const alwaysRefuseInRepo = Boolean(opts.alwaysRefuseInRepo);
  const repoRoot = opts.repoRoot || REPO_ROOT;
  const trimmed = String(outPath ?? "").trim();
  if (!trimmed) {
    throw new Error(`Refusing empty ${envName}`);
  }
  if (DEST_DRIVE_RE.test(trimmed)) {
    throw new Error(
      `Refusing ${envName} on dest drive (D:/E:/Z:): ${trimmed}`,
    );
  }

  const resolvedOut = resolve(trimmed);
  let outStat = null;
  try {
    outStat = lstatSync(resolvedOut);
  } catch {
    outStat = null;
  }

  if (outStat?.isSymbolicLink()) {
    try {
      realpathSync(resolvedOut);
    } catch {
      throw new Error(
        `Refusing ${envName} via dangling symlink: ${trimmed}`,
      );
    }
    throw new Error(`Refusing ${envName} via symlink: ${trimmed}`);
  }

  const parent = dirname(resolvedOut);
  if (existsSync(parent)) {
    let parentStat = null;
    try {
      parentStat = lstatSync(parent);
    } catch {
      parentStat = null;
    }
    if (parentStat?.isSymbolicLink()) {
      throw new Error(
        `Refusing ${envName} via parent symlink: ${trimmed}`,
      );
    }
  }

  const refuseInRepo = alwaysRefuseInRepo || inventoryMode;
  if (refuseInRepo) {
    let realRepo;
    try {
      realRepo = realpathSync(repoRoot);
    } catch {
      realRepo = resolve(repoRoot);
    }
    let comparePath = resolvedOut;
    if (!existsSync(resolvedOut) && existsSync(parent)) {
      try {
        comparePath = resolve(realpathSync(parent), trimmed.split(/[\\/]/).pop());
      } catch {
        comparePath = resolvedOut;
      }
    } else if (existsSync(resolvedOut)) {
      try {
        comparePath = realpathSync(resolvedOut);
      } catch {
        comparePath = resolvedOut;
      }
    }
    if (
      comparePath === realRepo ||
      isPathInsideDir(realRepo, comparePath)
    ) {
      throw new Error(
        `Refusing in-repo ${envName}${inventoryMode ? " while inventory is set" : ""}: ${trimmed}`,
      );
    }
  }

  return resolvedOut;
}
