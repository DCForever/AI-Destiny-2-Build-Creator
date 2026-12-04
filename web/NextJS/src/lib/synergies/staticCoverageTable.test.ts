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
  gradeSynergyStrength,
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
    expect(
      matchCuratedVerbsInText(
        "Defeating a target spreads scorch to those nearby.",
      ),
    ).toEqual(["Scorch"]);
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
    expect(() =>
      assertVerbsMapCleanly(["Armor Charge", "Exhaust"]),
    ).not.toThrow();
    expect(elementsForVerbs(["Armor Charge", "Exhaust"])).toEqual([]);
  });

  it("rejects unknown verbs", () => {
    expect(() => assertVerbsMapCleanly(["NotARealVerb"])).toThrow(
      /does not resolve/,
    );
  });
});

describe("gradeSynergyStrength", () => {
  it("returns none when no curated verbs matched", () => {
    expect(gradeSynergyStrength("Increases mobility.", [])).toBe("none");
    expect(gradeSynergyStrength("Increases mobility.", [])).not.toBe("strong");
    expect(gradeSynergyStrength("Increases mobility.", [])).not.toBe("weak");
  });

  it("grades strong when text grants/applies/spreads the verb", () => {
    const text =
      "Final blows grant Bolt Charge.\nWhile amplified, final blows grant additional Bolt Charge.";
    const verbs = matchCuratedVerbsInText(text);
    expect(gradeSynergyStrength(text, verbs)).toBe("strong");
    expect(gradeSynergyStrength(text, verbs)).not.toBe("weak");
    expect(gradeSynergyStrength(text, verbs)).not.toBe("none");
  });

  it("grades weak when text only reacts while/when amplified", () => {
    const text =
      "While amplified, ammo is gradually transferred from reserves to the magazine.";
    const verbs = matchCuratedVerbsInText(text);
    expect(verbs).toEqual(["Amplified"]);
    expect(gradeSynergyStrength(text, verbs)).toBe("weak");
    expect(gradeSynergyStrength(text, verbs)).not.toBe("strong");
    expect(gradeSynergyStrength(text, verbs)).not.toBe("none");
  });

  it("takes strong when both producer and reactive cues appear", () => {
    const text =
      "Dealing repeated damage with this weapon inflicts Jolt.\nWhile amplified, Jolt is applied faster.";
    const verbs = matchCuratedVerbsInText(text);
    expect(verbs).toEqual(expect.arrayContaining(["Jolt", "Amplified"]));
    expect(gradeSynergyStrength(text, verbs)).toBe("strong");
    expect(gradeSynergyStrength(text, verbs)).not.toBe("weak");
  });
});

describe("buildStaticCoverageRow grades (real description rows)", () => {
  it("strong: Rolling Storm grants Bolt Charge (not weak/none)", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Rolling Storm",
      hash: 3218042543,
      source: "entities/weapon-perks",
      description:
        "Final blows grant Bolt Charge.\nWhile amplified, final blows grant additional Bolt Charge.",
    });
    expect(row.grade).toBe("strong");
    expect(row.grade).not.toBe("weak");
    expect(row.grade).not.toBe("none");
    expect(row.verbsMatched).toEqual(
      expect.arrayContaining(["Bolt Charge", "Amplified"]),
    );
    expect(row.elements).toEqual(["Arc"]);
  });

  it("weak: Supercharged Magazine only reacts while amplified (not strong/none)", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Supercharged Magazine",
      hash: 1511100135,
      source: "entities/weapon-perks",
      description:
        "While amplified, ammo is gradually transferred from reserves to the magazine.",
    });
    expect(row.grade).toBe("weak");
    expect(row.grade).not.toBe("strong");
    expect(row.grade).not.toBe("none");
    expect(row.verbsMatched).toEqual(["Amplified"]);
    expect(row.elements).toEqual(["Arc"]);
  });

  it("none: Arrowhead Brake has no curated verb (not strong/weak)", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Arrowhead Brake",
      hash: 839105230,
      source: "entities/weapon-perks",
      description:
        "Lightly vented barrel.\n  •  Greatly controls recoil\n  •  Increases handling speed",
    });
    expect(row.grade).toBe("none");
    expect(row.grade).not.toBe("strong");
    expect(row.grade).not.toBe("weak");
    expect(row.verbsMatched).toEqual([]);
    expect(row.ruleMatched).toBe("none");
  });

  it("both cues → strong: Jolting Feedback (not weak)", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Jolting Feedback",
      hash: 3966416502,
      source: "entities/weapon-perks",
      description:
        "Dealing repeated damage with this weapon inflicts Jolt.\n\nWhile amplified, Jolt is applied faster.",
    });
    expect(row.grade).toBe("strong");
    expect(row.grade).not.toBe("weak");
    expect(row.grade).not.toBe("none");
    expect(row.verbsMatched).toEqual(
      expect.arrayContaining(["Jolt", "Amplified"]),
    );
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
    abilities: [
      {
        hash: 100,
        name: "Chaos Reach",
        searchName: "chaos reach",
        icon: null,
        description: "Unleashes a beam that applies Jolt on sustained damage.",
        kind: "super",
        classType: "Warlock",
        element: "Arc",
        subclassAffinities: ["Stormcaller"],
        verbs: ["Jolt"],
      },
    ],
  };

  it("covers every collected source including abilities", () => {
    const sources = collectStaticCoverageSources(stores);
    const rows = buildStaticCoverageRows(sources);
    expect(() => assertCoverageComplete(sources, rows)).not.toThrow();
    expect(sources.some((s) => s.category === "weapon-intrinsic")).toBe(true);
    expect(sources.some((s) => s.category === "exotic-weapon-catalyst")).toBe(
      true,
    );
    expect(sources.some((s) => s.category === "ability")).toBe(true);
    expect(sources.some((s) => s.category === "ability")).not.toBe(false);
  });

  it("spot-checks bolt charge → Arc and scorch → Solar on real hashes", () => {
    const sources = collectStaticCoverageSources(stores);
    const rows = buildStaticCoverageRows(sources);
    expect(() => assertBoltChargeMapsToArc(rows)).not.toThrow();
    expect(() => assertScorchMapsToSolar(rows)).not.toThrow();
  });

  it("summary counts per grade and per-verb", () => {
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
      {
        category: "weapon-perk",
        name: "C",
        hash: 3,
        source: "t",
        description: "While amplified, handling increases.",
      },
    ];
    const rows = buildStaticCoverageRows(sources);
    const summary = summarizeStaticCoverage(rows, "test");
    expect(summary.totalRows).toBe(3);
    expect(summary.perGrade.none).toBe(1);
    expect(summary.perGrade.strong).toBe(1);
    expect(summary.perGrade.weak).toBe(1);
    expect(summary.perGrade.none).not.toBe(0);
    expect(summary.perVerb.Jolt).toBe(1);
    expect(summary.perVerb.Amplified).toBe(2);
    expect(formatStaticCoverageCsv(rows)).toContain("weapon-perk");
    expect(formatStaticCoverageCsv(rows)).toContain(",strong,");
    expect(formatStaticCoverageCsv(rows)).toContain(",weak,");
    expect(formatStaticCoverageCsv(rows)).toContain(",none,");
  });
});
