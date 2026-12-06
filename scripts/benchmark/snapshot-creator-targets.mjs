#!/usr/bin/env node
/**
 * One-shot offline snapshot builder for the creator-loadout optimizer benchmark.
 *
 * Fetches every dim.gg link in creator_links.json (sequential + delay + one retry),
 * decodes the loadout JSON, resolves armor/set/stat-mod metadata via the PUBLIC
 * Bungie Destiny2 Manifest JSON (no API key), and writes a trimmed checked-in
 * fixture: flutter/packages/domain/test/fixtures/benchmark/creator_targets.json
 *
 * NEVER run from CI. Requires network once; tests/CI consume only the snapshot.
 *
 * Usage (from repo root):
 *   node scripts/benchmark/snapshot-creator-targets.mjs
 *   MANIFEST_CACHE=/tmp/bungie-manifest DELAY_MS=250 node scripts/benchmark/snapshot-creator-targets.mjs
 */
import { createHash } from "node:crypto";
import { mkdir, readFile, writeFile, access } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { assertSafeOutPath } from "../ci/benchmark-out-guard.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "../..");
const LINKS_PATH = path.join(
  REPO_ROOT,
  "flutter/packages/domain/test/fixtures/benchmark/creator_links.json",
);
// Checked-in fixture writer: allow in-repo, still refuse dest drives / symlinks.
const OUT_PATH = assertSafeOutPath(
  path.join(
    REPO_ROOT,
    "flutter/packages/domain/test/fixtures/benchmark/creator_targets.json",
  ),
  {
    envName: "OUT_PATH",
    alwaysRefuseInRepo: false,
    inventoryMode: false,
    repoRoot: REPO_ROOT,
  },
);
const META_PATH = assertSafeOutPath(
  path.join(
    REPO_ROOT,
    "flutter/packages/domain/test/fixtures/benchmark/creator_targets.meta.json",
  ),
  {
    envName: "META_PATH",
    alwaysRefuseInRepo: false,
    inventoryMode: false,
    repoRoot: REPO_ROOT,
  },
);

const DELAY_MS = Number(process.env.DELAY_MS || 250);
const MANIFEST_CACHE =
  process.env.MANIFEST_CACHE || path.join("/tmp", "bungie-manifest");
const USER_AGENT = "dbd35-creator-benchmark/1.0 (+offline snapshot; one-shot)";

const ARMOR_BUCKET_TO_SLOT = {
  3448274439: "helmet",
  3551918588: "arms",
  14239492: "chest",
  20886954: "legs",
  1585787867: "class_item",
};

const STAT_HASH_TO_NAME = {
  392767087: "Health",
  4244567218: "Melee",
  1735777505: "Grenade",
  144602215: "Super",
  1943323491: "Class",
  2996146975: "Weapons",
};

const TIER_EXOTIC = 6;
const ITEM_TYPE_ARMOR = 2;

function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

function dimIdFromUrl(url) {
  try {
    const u = new URL(url);
    const parts = u.pathname.split("/").filter(Boolean);
    return parts[0] || null;
  } catch {
    return null;
  }
}

async function fetchText(url) {
  const res = await fetch(url, {
    headers: { "User-Agent": USER_AGENT, Accept: "text/html,application/json" },
    redirect: "follow",
  });
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} for ${url}`);
  }
  return res.text();
}

async function fetchJson(url) {
  const text = await fetchText(url);
  return JSON.parse(text);
}

function extractLoadout(html) {
  // Prefer release DIM anchor; fall back to any loadout= query.
  const release = html.match(
    /href="(https:\/\/app\.destinyitemmanager\.com\/loadouts\?loadout=[^"]+)"/i,
  );
  const any = html.match(/href="([^"]*loadout=[^"]+)"/i);
  const href = (release && release[1]) || (any && any[1]);
  if (!href) return null;
  const q = href.indexOf("loadout=");
  if (q < 0) return null;
  const enc = href.slice(q + "loadout=".length);
  const decoded = decodeURIComponent(enc);
  return JSON.parse(decoded);
}

async function ensureManifest() {
  await mkdir(MANIFEST_CACHE, { recursive: true });
  const itemsPath = path.join(MANIFEST_CACHE, "items.json");
  const setsPath = path.join(MANIFEST_CACHE, "sets.json");
  const versionPath = path.join(MANIFEST_CACHE, "version.txt");

  let needItems = false;
  let needSets = false;
  try {
    await access(itemsPath);
  } catch {
    needItems = true;
  }
  try {
    await access(setsPath);
  } catch {
    needSets = true;
  }

  const manifest = await fetchJson(
    "https://www.bungie.net/Platform/Destiny2/Manifest/",
  );
  if (manifest.ErrorCode !== 1) {
    throw new Error(
      `Manifest endpoint ErrorCode=${manifest.ErrorCode} Message=${manifest.Message}`,
    );
  }
  const version = manifest.Response.version;
  const paths = manifest.Response.jsonWorldComponentContentPaths.en;
  const base = "https://www.bungie.net";

  if (needSets) {
    const setUrl = base + paths.DestinyEquipableItemSetDefinition;
    process.stderr.write(`Downloading sets → ${setsPath}\n`);
    const sets = await fetchJson(setUrl);
    await writeFile(setsPath, JSON.stringify(sets));
  }
  if (needItems) {
    const itemUrl = base + paths.DestinyInventoryItemDefinition;
    process.stderr.write(`Downloading items → ${itemsPath}\n`);
    const items = await fetchJson(itemUrl);
    await writeFile(itemsPath, JSON.stringify(items));
  }
  await writeFile(versionPath, version + "\n");
  return {
    version,
    items: JSON.parse(await readFile(itemsPath, "utf8")),
    sets: JSON.parse(await readFile(setsPath, "utf8")),
  };
}

function buildItemToSet(sets) {
  /** @type {Map<number, {key: string, hash: number}>} */
  const map = new Map();
  for (const [sid, s] of Object.entries(sets)) {
    const name = (s.displayProperties?.name || "").trim();
    if (!name) continue;
    const setHash = Number(sid);
    for (const ih of s.setItems || []) {
      if (!map.has(ih)) map.set(ih, { key: name, hash: setHash });
    }
  }
  return map;
}

function itemByHash(items, hash) {
  return items[String(hash)] || items[hash] || null;
}

function resolveArmorPiece(items, itemToSet, hash) {
  const it = itemByHash(items, hash);
  if (!it) return null;
  const bucket = it.inventory?.bucketTypeHash;
  const slot = ARMOR_BUCKET_TO_SLOT[bucket];
  if (!slot) return null;
  if (it.itemType !== ITEM_TYPE_ARMOR) return null;
  const tier = it.inventory?.tierType;
  const isExotic = tier === TIER_EXOTIC;
  const set = itemToSet.get(hash);
  return {
    hash,
    name: (it.displayProperties?.name || "").trim(),
    slot,
    isExotic,
    setBonusKey: isExotic ? null : set?.key ?? null,
    setHash: isExotic ? null : set?.hash ?? null,
  };
}

function countStatMods(items, modHashes) {
  /** @type {Record<string, number>} */
  const counts = {};
  for (const mh of modHashes || []) {
    const it = itemByHash(items, mh);
    if (!it) continue;
    for (const st of it.investmentStats || []) {
      if (st.isConditionallyActive) continue;
      const name = STAT_HASH_TO_NAME[st.statTypeHash];
      if (!name || !st.value) continue;
      // Count each mod once per positive armor-stat investment (creator intent).
      counts[name] = (counts[name] || 0) + 1;
      break;
    }
  }
  return counts;
}

function prioritiesFromCounts(counts) {
  return Object.keys(counts)
    .sort((a, b) => {
      const byCount = (counts[b] || 0) - (counts[a] || 0);
      if (byCount !== 0) return byCount;
      return a.localeCompare(b);
    });
}

function deriveSetGoals(armorPieces) {
  /** @type {Record<string, number>} */
  const counts = {};
  for (const p of armorPieces) {
    if (p.isExotic || !p.setBonusKey) continue;
    counts[p.setBonusKey] = (counts[p.setBonusKey] || 0) + 1;
  }
  const families = Object.entries(counts)
    .filter(([, c]) => c >= 2)
    .sort((a, b) => {
      const byCount = b[1] - a[1];
      if (byCount !== 0) return byCount;
      return a[0].localeCompare(b[0]);
    });
  if (families.length === 0) return { goals: [], reason: "no_set_bonus" };

  // Legal: 1×4pc | 1×2pc | 2×2pc different families.
  if (families[0][1] >= 4) {
    return {
      goals: [{ setBonusKey: families[0][0], minPieces: 4 }],
      reason: null,
    };
  }
  if (families.length >= 2 && families[0][1] >= 2 && families[1][1] >= 2) {
    return {
      goals: [
        { setBonusKey: families[0][0], minPieces: 2 },
        { setBonusKey: families[1][0], minPieces: 2 },
      ],
      reason: null,
    };
  }
  return {
    goals: [{ setBonusKey: families[0][0], minPieces: 2 }],
    reason: null,
  };
}

function parseStatConstraints(raw) {
  if (!Array.isArray(raw) || raw.length === 0) return null;
  const out = [];
  for (const c of raw) {
    const name = STAT_HASH_TO_NAME[c.statHash];
    if (!name) continue;
    const min = c.minStat;
    if (typeof min !== "number") continue;
    out.push({ stat: name, min });
  }
  out.sort((a, b) => a.stat.localeCompare(b.stat));
  return out.length ? out : null;
}

async function fetchLoadoutWithRetry(url) {
  try {
    const html = await fetchText(url);
    return extractLoadout(html);
  } catch (e1) {
    await sleep(DELAY_MS * 2);
    try {
      const html = await fetchText(url);
      return extractLoadout(html);
    } catch (e2) {
      throw new Error(`${e1.message}; retry: ${e2.message}`);
    }
  }
}

function stableStringify(value) {
  return JSON.stringify(value, null, 1) + "\n";
}

async function main() {
  process.stderr.write("Loading creator_links.json…\n");
  const linksDoc = JSON.parse(await readFile(LINKS_PATH, "utf8"));
  const builds = linksDoc.builds || [];
  process.stderr.write(`Builds in list: ${builds.length}\n`);

  process.stderr.write("Ensuring public Bungie manifest cache…\n");
  const { version, items, sets } = await ensureManifest();
  const itemToSet = buildItemToSet(sets);
  process.stderr.write(
    `Manifest ${version}; items=${Object.keys(items).length}; sets=${Object.keys(sets).length}\n`,
  );

  const counts = {
    fetched: 0,
    failed: 0,
    kept: 0,
    dropped: {
      fetch_failed: 0,
      no_loadout: 0,
      no_set_bonus: 0,
      no_armor: 0,
    },
  };
  const failures = [];
  const kept = [];

  for (let i = 0; i < builds.length; i++) {
    const row = builds[i];
    const dimId = dimIdFromUrl(row.dim);
    process.stderr.write(
      `[${i + 1}/${builds.length}] ${dimId || row.dim} … `,
    );
    let loadout;
    try {
      loadout = await fetchLoadoutWithRetry(row.dim);
      counts.fetched += 1;
    } catch (e) {
      counts.failed += 1;
      counts.dropped.fetch_failed += 1;
      failures.push({ dimId, name: row.name, error: String(e.message || e) });
      process.stderr.write(`FAIL fetch\n`);
      await sleep(DELAY_MS);
      continue;
    }
    if (!loadout) {
      counts.dropped.no_loadout += 1;
      process.stderr.write(`DROP no_loadout\n`);
      await sleep(DELAY_MS);
      continue;
    }

    const armor = [];
    for (const eq of loadout.equipped || []) {
      const piece = resolveArmorPiece(items, itemToSet, eq.hash);
      if (piece) armor.push(piece);
    }
    if (armor.length === 0) {
      counts.dropped.no_armor += 1;
      process.stderr.write(`DROP no_armor\n`);
      await sleep(DELAY_MS);
      continue;
    }

    const exotic = armor.find((p) => p.isExotic) || null;

    const { goals, reason } = deriveSetGoals(armor);
    if (!goals.length) {
      counts.dropped.no_set_bonus += 1;
      process.stderr.write(`DROP ${reason}\n`);
      await sleep(DELAY_MS);
      continue;
    }

    const mods = loadout.parameters?.mods || [];
    const statModCounts = countStatMods(items, mods);
    const statPriorities = prioritiesFromCounts(statModCounts);
    const statConstraints = parseStatConstraints(
      loadout.parameters?.statConstraints,
    );
    const artifact = loadout.parameters?.artifactUnlocks;
    const artifactUnlocks = Array.isArray(artifact?.unlockedItemHashes)
      ? [...artifact.unlockedItemHashes].map(Number).sort((a, b) => a - b)
      : null;

    const legendarySetPieces = armor
      .filter((p) => !p.isExotic && p.setBonusKey)
      .map((p) => ({
        hash: p.hash,
        slot: p.slot,
        setBonusKey: p.setBonusKey,
      }))
      .sort((a, b) => {
        const bySlot = a.slot.localeCompare(b.slot);
        if (bySlot !== 0) return bySlot;
        return a.hash - b.hash;
      });

    kept.push({
      dimId: dimId || loadout.id || `idx-${i}`,
      name: row.name,
      season: row.season,
      path: row.path,
      exoticArmorHash: exotic?.hash ?? null,
      exoticArmorName: exotic?.name ?? null,
      exoticSlot: exotic?.slot ?? null,
      setGoals: goals,
      legendarySetPieces,
      statPriorities,
      statModCounts,
      ...(statConstraints ? { statConstraints } : {}),
      ...(artifactUnlocks && artifactUnlocks.length
        ? { artifactUnlocks }
        : {}),
    });
    counts.kept += 1;
    process.stderr.write(
      `KEEP exotic=${exotic?.name || "none"} goals=${goals.map((g) => `${g.minPieces}pc ${g.setBonusKey}`).join("+")}\n`,
    );
    await sleep(DELAY_MS);
  }

  kept.sort((a, b) => {
    const bySeason = String(a.season).localeCompare(String(b.season));
    if (bySeason !== 0) return bySeason;
    const byDim = String(a.dimId).localeCompare(String(b.dimId));
    if (byDim !== 0) return byDim;
    return String(a.name).localeCompare(String(b.name));
  });

  const out = {
    source: linksDoc.source,
    generatedBy: "scripts/benchmark/snapshot-creator-targets.mjs",
    manifestVersion: version,
    counts,
    builds: kept,
  };

  const body = stableStringify(out);
  await writeFile(OUT_PATH, body);
  const sha = createHash("sha256").update(body).digest("hex");
  await writeFile(
    META_PATH,
    stableStringify({
      outPath: path.relative(REPO_ROOT, OUT_PATH),
      sha256: sha,
      counts,
      manifestVersion: version,
      buildCount: kept.length,
      failureCount: failures.length,
      failures: failures.slice(0, 50),
    }),
  );

  process.stderr.write(
    `\nWrote ${OUT_PATH}\nkept=${counts.kept} failed=${counts.failed} dropped=${JSON.stringify(counts.dropped)}\n`,
  );
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
