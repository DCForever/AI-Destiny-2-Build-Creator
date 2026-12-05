/// Synthetic fixture data for redesign mockups only.
/// Never reads personal stores or live Bungie/DIM data.
library;

enum MockElement {
  solar,
  void_,
  arc,
  strand,
  stasis,
  prismatic,
}

class MockBuild {
  const MockBuild({
    required this.id,
    required this.name,
    required this.exotic,
    required this.element,
    required this.setName,
    required this.readiness,
    required this.dimShareId,
  });

  final String id;
  final String name;
  final String exotic;
  final MockElement element;
  final String setName;
  final String readiness;
  final String dimShareId;
}

class MockCatalogItem {
  const MockCatalogItem({
    required this.name,
    required this.slot,
    required this.owned,
    required this.element,
  });

  final String name;
  final String slot;
  final bool owned;
  final MockElement element;
}

const kMockBuilds = <MockBuild>[
  MockBuild(
    id: 'fx-01',
    name: 'Dawn Chorus Wellkeeper',
    exotic: 'Dawn Chorus',
    element: MockElement.solar,
    setName: 'Well + Radiant',
    readiness: 'Ready',
    dimShareId: 'dim-fixture-solar-01',
  ),
  MockBuild(
    id: 'fx-02',
    name: 'Contraverse Nova Bomb',
    exotic: 'Contraverse Hold',
    element: MockElement.void_,
    setName: 'Nova Lock',
    readiness: 'Needs mods',
    dimShareId: 'dim-fixture-void-02',
  ),
  MockBuild(
    id: 'fx-03',
    name: 'Getaway Artist Arc Turret',
    exotic: 'Getaway Artist',
    element: MockElement.arc,
    setName: 'Bleak Watcher Adj',
    readiness: 'Ready',
    dimShareId: 'dim-fixture-arc-03',
  ),
  MockBuild(
    id: 'fx-04',
    name: 'Swarmers Threadling Nest',
    exotic: 'Swarmers',
    element: MockElement.strand,
    setName: 'Threadling Farm',
    readiness: 'Partial',
    dimShareId: 'dim-fixture-strand-04',
  ),
  MockBuild(
    id: 'fx-05',
    name: 'Osmiomancy Bleak Watcher',
    exotic: 'Osmiomancy Gloves',
    element: MockElement.stasis,
    setName: 'Bleak Turret',
    readiness: 'Ready',
    dimShareId: 'dim-fixture-stasis-05',
  ),
  MockBuild(
    id: 'fx-06',
    name: 'Speaker Prismatic Support',
    exotic: "Speaker's Sight",
    element: MockElement.prismatic,
    setName: 'Prism Heal',
    readiness: 'Needs armor',
    dimShareId: 'dim-fixture-prism-06',
  ),
  MockBuild(
    id: 'fx-07',
    name: 'Starfire Protocol Barrage',
    exotic: 'Starfire Protocol',
    element: MockElement.solar,
    setName: 'Fusion Grenades',
    readiness: 'Ready',
    dimShareId: 'dim-fixture-solar-07',
  ),
  MockBuild(
    id: 'fx-08',
    name: 'Necrotic Grip Weaken Chain',
    exotic: 'Necrotic Grip',
    element: MockElement.void_,
    setName: 'Melee Dot',
    readiness: 'Partial',
    dimShareId: 'dim-fixture-void-08',
  ),
];

const kMockCatalog = <MockCatalogItem>[
  MockCatalogItem(
    name: 'Sunshot',
    slot: 'Energy HC',
    owned: true,
    element: MockElement.solar,
  ),
  MockCatalogItem(
    name: 'Funnelweb',
    slot: 'Energy SMG',
    owned: true,
    element: MockElement.void_,
  ),
  MockCatalogItem(
    name: 'Ammit AR2',
    slot: 'Energy AR',
    owned: false,
    element: MockElement.solar,
  ),
  MockCatalogItem(
    name: 'Riptide',
    slot: 'Kinetic Fusion',
    owned: true,
    element: MockElement.stasis,
  ),
  MockCatalogItem(
    name: 'Edge of Intent',
    slot: 'Heavy Glaive',
    owned: false,
    element: MockElement.void_,
  ),
  MockCatalogItem(
    name: 'The Palindrome',
    slot: 'Energy HC',
    owned: true,
    element: MockElement.void_,
  ),
];

const kMockArmorPool = <String>[
  'Helmet · 68 · Recovery/Discipline',
  'Gloves · 66 · Discipline/Intellect',
  'Chest · 70 · Recovery/Resilience',
  'Boots · 64 · Mobility/Recovery',
  'Class · 62 · Discipline/Strength',
];

String elementLabel(MockElement e) {
  switch (e) {
    case MockElement.solar:
      return 'Solar';
    case MockElement.void_:
      return 'Void';
    case MockElement.arc:
      return 'Arc';
    case MockElement.strand:
      return 'Strand';
    case MockElement.stasis:
      return 'Stasis';
    case MockElement.prismatic:
      return 'Prismatic';
  }
}
