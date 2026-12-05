/**
 * Static synergy coverage table — read-only multi-column tag scan of
 * entity-store descriptions (verbs, elements, resources, abilities, weapons,
 * weapon_types, stats, origin traits, champions, conditions).
 * See staticCoverageTags.ts.
 */

import { impliedElementForVerb, resolveVerbSubType } from "@/data/synergyVerbs";
import type {
  AbilityRecord,
  ArtifactRecord,
  AspectRecord,
  ExoticArmorRecord,
  ExoticWeaponRecord,
  FragmentRecord,
  ModRecord,
  OriginTraitRecord,
  PerkRecord,
  SetBonusRecord,
} from "@/lib/manifest/types/records";
import {
  gradeFromTags,
  hitsByColumn,
  isChampionWeaponMod,
  isDeprecatedDescription,
  matchCoverageTags,
  sanitizeCoverageItemName,
  type CoverageGrade,
  type OriginTraitRef,
  type TagColumn,
  type TagHit,
} from "./staticCoverageTags";

export { sanitizeCoverageItemName };

export const STATIC_COVERAGE_MATCH_RULE =
  "staticCoverageTags word-boundary multi-column + group expansions + verb inflections";

export const STATIC_COVERAGE_GRADE_RULE =
  "gradeFromTags strong(producer|investment)>weak>none";

export type StaticCoverageGrade = CoverageGrade;

export type StaticCoverageCategory =
  | "armor-mod"
  | "artifact-perk"
  | "weapon-perk"
  | "weapon-intrinsic"
  | "origin-trait"
  | "set-bonus"
  | "exotic-armor-perk"
  | "exotic-weapon-perk"
  | "exotic-weapon-catalyst"
  | "aspect"
  | "fragment"
  | "ability";

export type StaticCoverageSourceItem = {
  category: StaticCoverageCategory;
  name: string;
  hash: number;
  source: string;
  description: string;
};

export type StaticCoverageRow = {
  category: StaticCoverageCategory;
  name: string;
  hash: number;
  source: string;
  description: string;
  verbs: string[];
  elements: string[];
  resources: string[];
  abilities: string[];
  weapons: string[];
  weaponTypes: string[];
  stats: string[];
  originTraits: string[];
  champions: string[];
  conditions: string[];
  grade: StaticCoverageGrade;
  ruleMatched: string;
  /** @deprecated alias of verbs — kept for spot-check helpers */
  verbsMatched: string[];
};

export type StaticCoverageSummary = {
  totalRows: number;
  perCategory: Record<string, number>;
  perGrade: Record<StaticCoverageGrade, number>;
  perTagColumn: Record<TagColumn, number>;
  perVerb: Record<string, number>;
  droppedDeprecated: number;
  droppedChampion: number;
  manifestVersion: string | null;
};

export type StaticCoverageEntityStores = {
  mods: ModRecord[];
  artifacts: ArtifactRecord[];
  weaponPerks: PerkRecord[];
  originTraits: OriginTraitRecord[];
  setBonuses: SetBonusRecord[];
  exoticArmor: ExoticArmorRecord[];
  exoticWeapons: ExoticWeaponRecord[];
  aspects: AspectRecord[];
  fragments: FragmentRecord[];
  abilities: AbilityRecord[];
};

export type CollectCoverageResult = {
  sources: StaticCoverageSourceItem[];
  droppedDeprecated: number;
  droppedChampion: number;
  originTraits: OriginTraitRef[];
};

function dedupe(values: string[]): string[] {
  return [...new Set(values)];
}

/** Implied elements from curated verbs still apply (DBR-SYN-013). */
export function elementsForVerbs(verbs: string[]): string[] {
  const out: string[] = [];
  for (const verb of verbs) {
    const element = impliedElementForVerb(verb);
    if (element) out.push(element);
  }
  return dedupe(out);
}

export function assertVerbsMapCleanly(verbs: string[]): void {
  for (const verb of verbs) {
    const canonical = resolveVerbSubType(verb);
    if (!canonical) {
      throw new Error(
        `Matched verb "${verb}" does not resolve in curated SYNERGY_VERBS`,
      );
    }
  }
}

/** @deprecated — prefer matchCoverageTags; kept for unit tests of verb scan. */
export function matchCuratedVerbsInText(text: string): string[] {
  return matchCoverageTags(text)
    .filter((h) => h.column === "verbs")
    .map((h) => h.tag);
}

export function gradeSynergyStrength(
  description: string,
  verbsMatched: string[],
): StaticCoverageGrade {
  // Back-compat for older tests: build synthetic hits from verbs only.
  const hits: TagHit[] = verbsMatched.map((tag) => ({
    column: "verbs" as const,
    tag,
  }));
  return gradeFromTags(description, hits);
}

function pushUnique(
  out: StaticCoverageSourceItem[],
  seen: Set<string>,
  item: StaticCoverageSourceItem,
): void {
  const key = `${item.category}:${item.hash}:${item.name}`;
  if (seen.has(key)) return;
  seen.add(key);
  out.push(item);
}

function weaponPerkCategory(perk: PerkRecord): StaticCoverageCategory {
  const type = (perk.plugTypeName ?? "").toLowerCase();
  if (type === "intrinsic") return "weapon-intrinsic";
  if (type.includes("origin trait")) return "origin-trait";
  return "weapon-perk";
}

function considerItem(
  item: StaticCoverageSourceItem,
  out: StaticCoverageSourceItem[],
  seen: Set<string>,
  counts: { droppedDeprecated: number; droppedChampion: number },
): void {
  const normalized: StaticCoverageSourceItem = {
    ...item,
    name: sanitizeCoverageItemName(item.name),
  };
  if (isDeprecatedDescription(normalized.description)) {
    counts.droppedDeprecated += 1;
    return;
  }
  if (isChampionWeaponMod(normalized.name, normalized.description)) {
    counts.droppedChampion += 1;
    return;
  }
  pushUnique(out, seen, normalized);
}

/** Flatten entity stores; apply exclusions; return origin-trait catalog. */
export function collectStaticCoverageSources(
  stores: StaticCoverageEntityStores,
): CollectCoverageResult {
  const out: StaticCoverageSourceItem[] = [];
  const seen = new Set<string>();
  const counts = { droppedDeprecated: 0, droppedChampion: 0 };

  const originTraits: OriginTraitRef[] = stores.originTraits.map((t) => ({
    name: t.name,
    hash: t.hash,
  }));

  for (const mod of stores.mods) {
    considerItem(
      {
        category: "armor-mod",
        name: mod.name,
        hash: mod.hash,
        source: "entities/mods",
        description: mod.description ?? "",
      },
      out,
      seen,
      counts,
    );
  }

  for (const art of stores.artifacts) {
    for (const perk of art.perks ?? []) {
      considerItem(
        {
          category: "artifact-perk",
          name: perk.name,
          hash: perk.hash,
          source: `entities/artifacts:${art.name}`,
          description: perk.description ?? "",
        },
        out,
        seen,
        counts,
      );
    }
  }

  for (const perk of stores.weaponPerks) {
    considerItem(
      {
        category: weaponPerkCategory(perk),
        name: perk.name,
        hash: perk.hash,
        source: "entities/weapon-perks",
        description: perk.description ?? "",
      },
      out,
      seen,
      counts,
    );
  }

  for (const trait of stores.originTraits) {
    considerItem(
      {
        category: "origin-trait",
        name: trait.name,
        hash: trait.hash,
        source: "entities/origin-traits",
        description: trait.description ?? "",
      },
      out,
      seen,
      counts,
    );
  }

  for (const set of stores.setBonuses) {
    for (const perk of set.perks ?? []) {
      considerItem(
        {
          category: "set-bonus",
          name: `${set.name} ${perk.requiredCount}pc - ${perk.name}`,
          hash: set.hash,
          source: "entities/set-bonuses",
          description: perk.description ?? "",
        },
        out,
        seen,
        counts,
      );
    }
  }

  for (const armor of stores.exoticArmor) {
    considerItem(
      {
        category: "exotic-armor-perk",
        name: armor.intrinsic?.name || armor.name,
        hash: armor.hash,
        source: "entities/exotic-armor",
        description: armor.intrinsic?.description ?? "",
      },
      out,
      seen,
      counts,
    );
  }

  for (const weapon of stores.exoticWeapons) {
    considerItem(
      {
        category: "exotic-weapon-perk",
        name: weapon.intrinsic?.name || weapon.name,
        hash: weapon.hash,
        source: "entities/exotic-weapons",
        description: weapon.intrinsic?.description ?? "",
      },
      out,
      seen,
      counts,
    );
    if (weapon.catalyst) {
      considerItem(
        {
          category: "exotic-weapon-catalyst",
          name: weapon.catalyst.name || `${weapon.name} Catalyst`,
          hash: weapon.hash,
          source: "entities/exotic-weapons",
          description: weapon.catalyst.description ?? "",
        },
        out,
        seen,
        counts,
      );
    }
  }

  for (const aspect of stores.aspects) {
    considerItem(
      {
        category: "aspect",
        name: aspect.name,
        hash: aspect.hash,
        source: "entities/aspects",
        description: aspect.description ?? "",
      },
      out,
      seen,
      counts,
    );
  }

  for (const fragment of stores.fragments) {
    considerItem(
      {
        category: "fragment",
        name: fragment.name,
        hash: fragment.hash,
        source: "entities/fragments",
        description: fragment.description ?? "",
      },
      out,
      seen,
      counts,
    );
  }

  for (const ability of stores.abilities) {
    considerItem(
      {
        category: "ability",
        name: ability.name,
        hash: ability.hash,
        source: `entities/abilities:${ability.kind}`,
        description: ability.description ?? "",
      },
      out,
      seen,
      counts,
    );
  }

  return {
    sources: out,
    droppedDeprecated: counts.droppedDeprecated,
    droppedChampion: counts.droppedChampion,
    originTraits,
  };
}

export function buildStaticCoverageRow(
  item: StaticCoverageSourceItem,
  originTraits: OriginTraitRef[] = [],
): StaticCoverageRow {
  const name = sanitizeCoverageItemName(item.name);
  const hits = matchCoverageTags(item.description, originTraits, name);
  const byCol = hitsByColumn(hits);
  // Merge DBR-SYN-013 implied elements from curated verbs into elements column.
  const implied = elementsForVerbs(byCol.verbs);
  const elements = dedupe([...byCol.elements, ...implied]).sort((a, b) =>
    a.localeCompare(b),
  );
  assertVerbsMapCleanly(byCol.verbs);
  const grade = gradeFromTags(item.description, hits);
  return {
    category: item.category,
    name,
    hash: item.hash,
    source: item.source,
    description: item.description,
    verbs: byCol.verbs,
    elements,
    resources: byCol.resources,
    abilities: byCol.abilities,
    weapons: byCol.weapons,
    weaponTypes: byCol.weapon_types,
    stats: byCol.stats,
    originTraits: byCol.origin_traits,
    champions: byCol.champions,
    conditions: byCol.conditions,
    grade,
    ruleMatched:
      grade === "none"
        ? "none"
        : `${STATIC_COVERAGE_MATCH_RULE}; ${STATIC_COVERAGE_GRADE_RULE}`,
    verbsMatched: byCol.verbs,
  };
}

export function buildStaticCoverageRows(
  sources: StaticCoverageSourceItem[],
  originTraits: OriginTraitRef[] = [],
): StaticCoverageRow[] {
  return sources.map((s) => buildStaticCoverageRow(s, originTraits));
}

export function summarizeStaticCoverage(
  rows: StaticCoverageRow[],
  manifestVersion: string | null = null,
  dropped: { droppedDeprecated: number; droppedChampion: number } = {
    droppedDeprecated: 0,
    droppedChampion: 0,
  },
): StaticCoverageSummary {
  const perCategory: Record<string, number> = {};
  const perVerb: Record<string, number> = {};
  const perGrade: Record<StaticCoverageGrade, number> = {
    strong: 0,
    weak: 0,
    none: 0,
  };
  const perTagColumn: Record<TagColumn, number> = {
    verbs: 0,
    elements: 0,
    resources: 0,
    abilities: 0,
    weapons: 0,
    weapon_types: 0,
    stats: 0,
    origin_traits: 0,
    champions: 0,
    conditions: 0,
  };

  for (const row of rows) {
    perCategory[row.category] = (perCategory[row.category] ?? 0) + 1;
    perGrade[row.grade] += 1;
    if (row.verbs.length) perTagColumn.verbs += 1;
    if (row.elements.length) perTagColumn.elements += 1;
    if (row.resources.length) perTagColumn.resources += 1;
    if (row.abilities.length) perTagColumn.abilities += 1;
    if (row.weapons.length) perTagColumn.weapons += 1;
    if (row.weaponTypes.length) perTagColumn.weapon_types += 1;
    if (row.stats.length) perTagColumn.stats += 1;
    if (row.originTraits.length) perTagColumn.origin_traits += 1;
    if (row.champions.length) perTagColumn.champions += 1;
    if (row.conditions.length) perTagColumn.conditions += 1;
    for (const verb of row.verbs) {
      perVerb[verb] = (perVerb[verb] ?? 0) + 1;
    }
  }

  return {
    totalRows: rows.length,
    perCategory,
    perGrade,
    perTagColumn,
    perVerb,
    droppedDeprecated: dropped.droppedDeprecated,
    droppedChampion: dropped.droppedChampion,
    manifestVersion,
  };
}

function csvEscape(value: string): string {
  if (/[",\n\r]/.test(value)) {
    return `"${value.replace(/"/g, '""')}"`;
  }
  return value;
}

export const STATIC_COVERAGE_CSV_HEADER = [
  "category",
  "item_name",
  "item_hash",
  "source",
  "description",
  "verbs",
  "elements",
  "resources",
  "abilities",
  "weapons",
  "weapon_types",
  "stats",
  "origin_traits",
  "champions",
  "conditions",
  "grade",
  "rule_matched",
] as const;

/** UTF-8 BOM so Excel on Windows shows ▲ correctly (byte 0 of the file). */
export const UTF8_BOM = "\uFEFF";

export function formatStaticCoverageCsv(rows: StaticCoverageRow[]): string {
  const lines = [STATIC_COVERAGE_CSV_HEADER.join(",")];
  for (const row of rows) {
    lines.push(
      [
        row.category,
        csvEscape(row.name),
        String(row.hash),
        csvEscape(row.source),
        csvEscape(row.description.replace(/\r\n/g, "\n")),
        csvEscape(row.verbs.join("; ")),
        csvEscape(row.elements.join("; ")),
        csvEscape(row.resources.join("; ")),
        csvEscape(row.abilities.join("; ")),
        csvEscape(row.weapons.join("; ")),
        csvEscape(row.weaponTypes.join("; ")),
        csvEscape(row.stats.join("; ")),
        csvEscape(row.originTraits.join("; ")),
        csvEscape(row.champions.join("; ")),
        csvEscape(row.conditions.join("; ")),
        csvEscape(row.grade),
        csvEscape(row.ruleMatched),
      ].join(","),
    );
  }
  return `${UTF8_BOM}${lines.join("\n")}\n`;
}

function sortRecord(rec: Record<string, number>): [string, number][] {
  return Object.entries(rec).sort((a, b) => a[0].localeCompare(b[0]));
}

export function formatStaticCoverageMarkdown(
  _rows: StaticCoverageRow[],
  summary: StaticCoverageSummary,
): string {
  const lines: string[] = [];
  lines.push("# Static synergy coverage table");
  lines.push("");
  lines.push(
    "Read-only multi-column tag scan of offline entity-store descriptions.",
  );
  lines.push(
    "Columns: verbs · elements · resources · abilities · weapons · weapon_types · stats · origin_traits · champions · conditions. Group terms expand; verb inflections + Round-3 wording variants.",
  );
  lines.push(
    "Grade: `strong` (producer/apply/investment) · `weak` (reactive/benefit/bare) · `none` (no tags).",
  );
  lines.push("");
  if (summary.manifestVersion) {
    lines.push(`- Manifest version: \`${summary.manifestVersion}\``);
  }
  lines.push(`- Total rows: **${summary.totalRows}**`);
  lines.push(`- Grade strong: **${summary.perGrade.strong}**`);
  lines.push(`- Grade weak: **${summary.perGrade.weak}**`);
  lines.push(`- Grade none: **${summary.perGrade.none}**`);
  lines.push(
    `- Dropped deprecated: **${summary.droppedDeprecated}** · Dropped champion weapon mods: **${summary.droppedChampion}**`,
  );
  lines.push("");
  lines.push("## Counts by category");
  lines.push("");
  lines.push("| Category | Count |");
  lines.push("| --- | ---: |");
  for (const [cat, count] of sortRecord(summary.perCategory)) {
    lines.push(`| ${cat} | ${count} |`);
  }
  lines.push("");
  lines.push("## Counts by grade");
  lines.push("");
  lines.push("| Grade | Count |");
  lines.push("| --- | ---: |");
  for (const g of ["strong", "weak", "none"] as const) {
    lines.push(`| ${g} | ${summary.perGrade[g]} |`);
  }
  lines.push("");
  lines.push("## Rows with ≥1 tag by column");
  lines.push("");
  lines.push("| Tag column | Rows with hits |");
  lines.push("| --- | ---: |");
  for (const [col, count] of sortRecord(summary.perTagColumn)) {
    lines.push(`| ${col} | ${count} |`);
  }
  lines.push("");
  lines.push("## Counts by matched verb");
  lines.push("");
  lines.push("| Verb | Rows |");
  lines.push("| --- | ---: |");
  const verbs = sortRecord(summary.perVerb);
  if (verbs.length === 0) {
    lines.push("| _(none)_ | 0 |");
  } else {
    for (const [verb, count] of verbs) {
      lines.push(`| ${verb} | ${count} |`);
    }
  }
  lines.push("");
  lines.push("## Full rows");
  lines.push("");
  lines.push(
    "Per-item rows live in [`coverage-table.csv`](./coverage-table.csv) (UTF-8 BOM for Excel).",
  );
  lines.push("");
  return lines.join("\n");
}

export type StaticCoverageSnapshot = {
  manifestVersion: string | null;
  generatedAt: string;
  sources: StaticCoverageSourceItem[];
  originTraits: OriginTraitRef[];
  droppedDeprecated: number;
  droppedChampion: number;
};

export function buildSnapshot(
  collected: CollectCoverageResult,
  manifestVersion: string | null,
): StaticCoverageSnapshot {
  return {
    manifestVersion,
    generatedAt: new Date().toISOString(),
    sources: collected.sources,
    originTraits: collected.originTraits,
    droppedDeprecated: collected.droppedDeprecated,
    droppedChampion: collected.droppedChampion,
  };
}

export function assertCoverageComplete(
  sources: StaticCoverageSourceItem[],
  rows: StaticCoverageRow[],
): void {
  if (sources.length !== rows.length) {
    throw new Error(
      `Coverage row count ${rows.length} !== source count ${sources.length}`,
    );
  }
  const rowKeys = new Set(
    rows.map((r) => `${r.category}:${r.hash}:${r.name}`),
  );
  for (const src of sources) {
    const key = `${src.category}:${src.hash}:${src.name}`;
    if (!rowKeys.has(key)) {
      throw new Error(`Missing coverage row for ${key}`);
    }
  }
}

export function findRowByHash(
  rows: StaticCoverageRow[],
  hash: number,
): StaticCoverageRow | undefined {
  return rows.find((r) => r.hash === hash);
}

export function assertBoltChargeMapsToArc(rows: StaticCoverageRow[]): void {
  const row = findRowByHash(rows, 3218042543);
  if (!row) {
    throw new Error("Expected Rolling Storm (3218042543) in coverage rows");
  }
  if (!row.verbs.includes("Bolt Charge")) {
    throw new Error(
      `Rolling Storm verbs ${JSON.stringify(row.verbs)} missing Bolt Charge`,
    );
  }
  if (!row.elements.includes("Arc")) {
    throw new Error(
      `Rolling Storm elements ${JSON.stringify(row.elements)} missing Arc`,
    );
  }
}

export function assertScorchMapsToSolar(rows: StaticCoverageRow[]): void {
  const row = findRowByHash(rows, 4293542123);
  if (!row) {
    throw new Error("Expected Incandescent (4293542123) in coverage rows");
  }
  if (!row.verbs.includes("Scorch")) {
    throw new Error(
      `Incandescent verbs ${JSON.stringify(row.verbs)} missing Scorch`,
    );
  }
  if (!row.elements.includes("Solar")) {
    throw new Error(
      `Incandescent elements ${JSON.stringify(row.elements)} missing Solar`,
    );
  }
}
