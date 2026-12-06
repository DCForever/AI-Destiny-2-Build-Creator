import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('parseArmorSetProposalPrimaryAndAlt', () {
    test('keeps alt goals for match preference', () {
      final parsed = parseArmorSetProposalPrimaryAndAlt(
        "2pc CODA + 2pc Legacy's Oath (alt: 4pc CODA)",
      );
      expect(parsed.primary.hasGoals, isTrue);
      expect(parsed.primary.pieces, hasLength(2));
      expect(parsed.alt?.pieces.map((p) => '${p.pieces}pc ${p.familyName}'), [
        '4pc CODA',
      ]);
      // Negative: alt must not be dropped into primary.
      expect(parsed.primary.pieces.any((p) => p.pieces == 4), isFalse);
    });
  });

  group('deriveArmorSetFromSpec', () {
    final corpus = [
      const ArmorSetCorpusEntry(
        id: 'a1',
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        name: 'Threadling Army',
        note: 'threadlings go brrr',
        armorSetProposal: '4pc CODA',
        armorSetReason: 'fits threadling, strand',
      ),
      const ArmorSetCorpusEntry(
        id: 'a2',
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        name: 'More Threadlings',
        armorSetProposal: '4pc CODA',
      ),
      const ArmorSetCorpusEntry(
        id: 'a3',
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        name: 'Threadling alt peer',
        armorSetProposal: '2pc CODA + 2pc Apostate\'s Blade (alt: 4pc CODA)',
      ),
      const ArmorSetCorpusEntry(
        id: 'b1',
        exoticName: 'Swarmers',
        subclassKey: 'solar',
        name: 'Wrong subclass threadlings',
        armorSetProposal: '4pc Seventh Seraph',
      ),
      const ArmorSetCorpusEntry(
        id: 'c1',
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        name: 'Cold snap osmi',
        armorSetProposal: '4pc TechSec',
        armorSetReason: 'grenade energy on stasis turret kills',
      ),
    ];

    test('rule 1: majority proposal among exotic+subclass+keyword', () {
      final d = deriveArmorSetFromSpec(
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        keyword: 'threadling',
        corpus: corpus,
      );
      expect(d.rule, ArmorSetDeriveRule.creatorMajority);
      expect(d.rawProposal, equals('4pc CODA'));
      expect(d.primaryGoals.single.familyName, 'CODA');
      expect(d.reason.toLowerCase(), contains('most common'));
      // Negative: must not pick the solar-subclass peer set.
      expect(d.rawProposal?.contains('Seventh Seraph'), isFalse);
    });

    test('hold-out excludes self id from majority', () {
      final d = deriveArmorSetFromSpec(
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        keyword: 'threadling',
        corpus: corpus,
        excludeIds: {'a1', 'a2', 'a3'},
      );
      // No peers left → none; must not invent a proposal.
      expect(
        (d.rule, d.rawProposal),
        (ArmorSetDeriveRule.none, null),
      );
    });

    test('rule 2: exotic+subclass majority without keyword', () {
      final d = deriveArmorSetFromSpec(
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        keyword: 'ignitions',
        corpus: corpus,
      );
      // Keyword misses peer notes → exotic+subclass majority (DBD-45).
      expect(d.rule, ArmorSetDeriveRule.exoticSubclassMajority);
      expect((d.rawProposal ?? '') == '4pc CODA', isTrue);
      expect(d.reason.toLowerCase(), contains('no keyword'));
      // Negative: must not pick solar-subclass Seventh Seraph.
      expect(d.rawProposal == '4pc Seventh Seraph', isFalse);
    });

    test('rule 2 hold-out still excludes self', () {
      final d = deriveArmorSetFromSpec(
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        keyword: 'nomatch',
        corpus: corpus,
        excludeIds: {'c1'},
      );
      expect(
        (d.rule, d.rawProposal),
        (ArmorSetDeriveRule.none, null),
      );
    });

    test('legacy flag skips exotic+subclass majority', () {
      final d = deriveArmorSetFromSpec(
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        keyword: 'ignitions',
        corpus: corpus,
        includeExoticSubclassMajority: false,
      );
      // Pre-DBD-45 path: keyword miss + no reason hit → none.
      expect(
        (d.rule, d.rawProposal),
        (ArmorSetDeriveRule.none, null),
      );
    });

    test('rule 3: keyword in armor_set_reason when majority disabled', () {
      final d = deriveArmorSetFromSpec(
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        keyword: 'turret',
        corpus: corpus,
        includeExoticSubclassMajority: false,
      );
      // Name doesn't say turret; reason does → rule 3.
      expect(d.rule, ArmorSetDeriveRule.reasonOrSetText);
      expect(d.rawProposal, '4pc TechSec');
    });

    test('rule 4: no peers with proposals → none', () {
      final d = deriveArmorSetFromSpec(
        exoticName: 'Missing Exotic',
        subclassKey: 'strand',
        keyword: 'threadling',
        corpus: corpus,
      );
      expect(
        (d.rule, d.rawProposal),
        (ArmorSetDeriveRule.none, null),
      );
      expect(d.primaryGoals, isEmpty);
    });
  });
}
