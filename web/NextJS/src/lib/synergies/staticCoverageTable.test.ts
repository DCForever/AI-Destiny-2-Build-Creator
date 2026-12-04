import { describe, expect, it } from "vitest";

import {
  assertBoltChargeMapsToArc,
  assertCoverageComplete,
  assertScorchMapsToSolar,
  assertVerbsMapCleanly,
  buildStaticCoverageRow,
  buildStaticCoverageRows,
  collectStaticCoverageSources,
  elementsForVerbs,
  formatStaticCoverageCsv,
  matchCuratedVerbsInText,
  summarizeStaticCoverage,
  type StaticCoverageEntityStores,
  type StaticCoverageSourceItem,
} from "./staticCoverageTable";

describe("matchCuratedVerbsInText", () => {
  it("word-boundary matches Bolt Charge and Amplified", () => {
    const verbs = matchCuratedVerbsInText(
      "Final blows grant Bolt Charge. While amplified, final blows grant additional Bolt Charge.",
    );
    expect(verbs).toEqual(expect.arrayContaining(["Bolt Charge", "Amplified"]));
  });

  it("maps Scorch via word-boundary (case-insensitive)", () => {
    expect(matchCuratedVerbsInText("Defeating a target spreads scorch to those nearby.")).toEqual([
      "Scorch",
    ]);
  });

  it("resolves Suppress alias to Suppression", () => {
    expect(matchCuratedVerbsInText("This will Suppress the target.")).toEqual([
      "Suppression",
    ]);
  });

  it("does not match partial substrings", () => {
    expect(matchCuratedVerbsInText("The scorched earth policy")).toEqual([]);
  });
});

describe("elementsForVerbs / assertVerbsMapCleanly", () => {
  it("maps Bolt Charge → Arc and Scorch → Solar", () => {
    expect(elementsForVerbs(["Bolt Charge"])).toEqual(["Arc"]);
    expect(elementsForVerbs(["Scorch"])).toEqual(["Solar"]);
  });

  it("allows agnostic verbs with null element", () => {
    expect(() => assertVerbsMapCleanly(["Armor Charge", "Exhaust"])).not.toThrow();
    expect(elementsForVerbs(["Armor Charge", "Exhaust"])).toEqual([]);
  });

  it("rejects unknown verbs", () => {
    expect(() => assertVerbsMapCleanly(["NotARealVerb"])).toThrow(/does not resolve/);
  });
});

describe("buildStaticCoverageRow", () => {
  it("grades no synergy when description has no curated verbs", () => {
    const row = buildStaticCoverageRow({
      category: "armor-mod",
      name: "Minor Mobility",
      hash: 1,
      source: "entities/mods",
      description: "Increases mobility.",
    });
    expect(row.grade).toBe("no synergy");
    expect(row.ruleMatched).toBe("no synergy");
    expect(row.verbsMatched).toEqual([]);
  });

  it("grades has synergy when verbs match", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Incandescent",
      hash: 4293542123,
      source: "entities/weapon-perks",
      description: "Defeating a target spreads scorch to those nearby.",
    });
    expect(row.grade).toBe("has synergy");
    expect(row.verbsMatched).toEqual(["Scorch"]);
    expect(row.elements).toEqual(["Solar"]);
  });
});

describe("collectStaticCoverageSources + completeness", () => {
  const stores: StaticCoverageEntityStores = {
    mods: [
      {
        hash: 10,
        name: "Mod A",
        searchName: "mod a",
        icon: null,
        description: "Grants Armor Charge.",
        slotCategory: "general",
        energyCost: 1,
      },
    ],
    artifacts: [
      {
        hash: 20,
        name: "Artifact",
        searchName: "artifact",
        icon: null,
        description: "",
        perks: [
          {
            hash: 21,
            name: "Art Perk",
            searchName: "art perk",
            icon: null,
            description: "Apply Jolt.",
            column: 0,
            row: 0,
          },
        ],
      },
    ],
    weaponPerks: [
      {
        hash: 3218042543,
        name: "Rolling Storm",
        searchName: "rolling storm",
        icon: null,
        description:
          "Final blows grant Bolt Charge.\nWhile amplified, final blows grant additional Bolt Charge.",
        plugTypeName: "Trait",
      },
      {
        hash: 4293542123,
        name: "Incandescent",
        searchName: "incandescent",
        icon: null,
        description: "Defeating a target spreads scorch to those nearby.",
        plugTypeName: "Trait",
      },
      {
        hash: 30,
        name: "Adaptive Frame",
        searchName: "adaptive frame",
        icon: null,
        description: "Well-rounded.",
        plugTypeName: "Intrinsic",
      },
    ],
    originTraits: [
      {
        hash: 40,
        name: "Origin",
        searchName: "origin",
        icon: null,
        description: "Gain Radiant on kills.",
      },
    ],
    setBonuses: [
      {
        hash: 50,
        name: "Set",
        searchName: "set",
        icon: null,
        itemHashes: [],
        perks: [
          {
            requiredCount: 2,
            name: "Two",
            description: "Create a Firesprite.",
          },
        ],
      },
    ],
    exoticArmor: [
      {
        hash: 60,
        name: "Exotic Helm",
        searchName: "exotic helm",
        icon: null,
        classType: "Warlock",
        slot: "Helmet",
        intrinsic: { name: "Exotic Perk", description: "Become Amplified." },
        archetype: null,
        flavorText: "",
      },
    ],
    exoticWeapons: [
      {
        hash: 70,
        name: "Exotic Gun",
        searchName: "exotic gun",
        icon: null,
        slot: "Energy",
        element: "Solar",
        ammo: "Primary",
        frame: "Exotic",
        intrinsic: { name: "Gun Perk", description: "Applies Scorch." },
        catalyst: { name: "Catalyst", description: "Also Ignition." },
        flavorText: "",
      },
    ],
    aspects: [
      {
        hash: 80,
        name: "Aspect",
        searchName: "aspect",
        icon: null,
        description: "Grant Woven Mail.",
        classType: "Hunter",
        element: "Strand",
        fragmentCapacity: 2,
      },
    ],
    fragments: [
      {
        hash: 90,
        name: "Fragment",
        searchName: "fragment",
        icon: null,
        description: "Gain Frost Armor.",
        element: "Stasis",
        statModifiers: {},
      },
    ],
  };

  it("covers every collected source with a row", () => {
    const sources = collectStaticCoverageSources(stores);
    const rows = buildStaticCoverageRows(sources);
    expect(() => assertCoverageComplete(sources, rows)).not.toThrow();
    expect(sources.some((s) => s.category === "weapon-intrinsic")).toBe(true);
    expect(sources.some((s) => s.category === "exotic-weapon-catalyst")).toBe(
      true,
    );
  });

  it("spot-checks bolt charge → Arc and scorch → Solar on real hashes", () => {
    const sources = collectStaticCoverageSources(stores);
    const rows = buildStaticCoverageRows(sources);
    expect(() => assertBoltChargeMapsToArc(rows)).not.toThrow();
    expect(() => assertScorchMapsToSolar(rows)).not.toThrow();
  });

  it("summary counts no-synergy and per-verb", () => {
    const sources: StaticCoverageSourceItem[] = [
      {
        category: "armor-mod",
        name: "A",
        hash: 1,
        source: "t",
        description: "nothing special",
      },
      {
        category: "weapon-perk",
        name: "B",
        hash: 2,
        source: "t",
        description: "grants Jolt and Amplified",
      },
    ];
    const rows = buildStaticCoverageRows(sources);
    const summary = summarizeStaticCoverage(rows, "test");
    expect(summary.totalRows).toBe(2);
    expect(summary.noSynergyCount).toBe(1);
    expect(summary.hasSynergyCount).toBe(1);
    expect(summary.perVerb.Jolt).toBe(1);
    expect(summary.perVerb.Amplified).toBe(1);
    expect(formatStaticCoverageCsv(rows)).toContain("weapon-perk");
  });
});
