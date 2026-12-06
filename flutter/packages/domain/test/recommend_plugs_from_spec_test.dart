import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('splitSubclassPlugNames', () {
    test('DIM order ≥7 → 5 abilities, 2 aspects, rest fragments', () {
      final names = [
        for (var i = 1; i <= 10; i++) 'P$i',
      ];
      final split = splitSubclassPlugNames(names);
      expect(split.abilities, ['P1', 'P2', 'P3', 'P4', 'P5']);
      expect(split.aspects, ['P6', 'P7']);
      expect(split.fragments, ['P8', 'P9', 'P10']);
    });
  });

  group('recommendPlugsFromSpec', () {
    final corpus = [
      const PlugPeerCorpusEntry(
        id: 'a1',
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        name: 'easy pvp warlock',
        aspectNames: ['Iceflare Bolts', 'Bleak Watcher'],
        fragmentNames: ['Whisper of Bonds'],
        modNames: ['Ashes to Assets'],
      ),
      const PlugPeerCorpusEntry(
        id: 'a2',
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        name: 'easy pvp twin',
        aspectNames: ['Iceflare Bolts', 'Bleak Watcher'],
        fragmentNames: ['Whisper of Hedrons'],
        modNames: ['Ashes to Assets'],
      ),
    ];

    final candidates = [
      const PlugCandidate(name: 'Iceflare Bolts', kind: PlugRecommendKind.aspect),
      const PlugCandidate(name: 'Bleak Watcher', kind: PlugRecommendKind.aspect),
      const PlugCandidate(name: 'Frostpulse', kind: PlugRecommendKind.aspect),
      const PlugCandidate(
        name: 'Whisper of Bonds',
        kind: PlugRecommendKind.fragment,
      ),
      const PlugCandidate(
        name: 'Ashes to Assets',
        kind: PlugRecommendKind.armorMod,
        description: 'Grenade final blows grant Super energy',
      ),
      const PlugCandidate(
        name: 'Unrelated Mod',
        kind: PlugRecommendKind.armorMod,
      ),
    ];

    test('peers prefer Iceflare + Bleak Watcher; hold-out excludes self', () {
      final on = recommendPlugsFromSpec(
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        keyword: 'pvp',
        corpus: corpus,
        candidates: candidates,
        emptyKinds: {
          PlugRecommendKind.aspect,
          PlugRecommendKind.fragment,
          PlugRecommendKind.armorMod,
        },
        excludeIds: {'a1'},
      );
      expect(on.rule, 'creatorPeers');
      final aspects = on.byKind
          .firstWhere((k) => k.kind == PlugRecommendKind.aspect)
          .picks
          .map((p) => p.name)
          .toList();
      expect(aspects, containsAll(['Iceflare Bolts', 'Bleak Watcher']));
      expect(aspects, isNot(contains('Frostpulse')));
    });

    test('empty corpus + no keyword → none', () {
      final none = recommendPlugsFromSpec(
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        keyword: '',
        corpus: const [],
        candidates: candidates,
        emptyKinds: {PlugRecommendKind.aspect},
      );
      expect(none.rule, 'none');
    });

    test('keyword-only matches description', () {
      final on = recommendPlugsFromSpec(
        exoticName: 'Osmiomancy Gloves',
        subclassKey: 'stasis',
        keyword: 'grenade',
        corpus: const [],
        candidates: candidates,
        emptyKinds: {PlugRecommendKind.armorMod},
      );
      expect(on.rule, 'keywordOrElement');
      final mods = on.byKind.single.picks.map((p) => p.name).toList();
      expect(mods, contains('Ashes to Assets'));
      expect(mods, isNot(contains('Unrelated Mod')));
    });
  });

  group('hold-out benchmark', () {
    test('ON beats empty-corpus OFF when peers share plugs', () {
      final corpus = [
        const PlugPeerCorpusEntry(
          id: '1',
          exoticName: 'X',
          subclassKey: 'solar',
          name: 'well dps',
          aspectNames: ['Touch of Flame', 'Heat Rises'],
          fragmentNames: ['Ember of Empyrean'],
          modNames: ['Solar Siphon'],
        ),
        const PlugPeerCorpusEntry(
          id: '2',
          exoticName: 'X',
          subclassKey: 'solar',
          name: 'well twin',
          aspectNames: ['Touch of Flame', 'Heat Rises'],
          fragmentNames: ['Ember of Empyrean'],
          modNames: ['Solar Siphon'],
        ),
      ];
      final cmp = runPlugRecommendHoldOut(corpus: corpus);
      expect(cmp.scored, 2);
      expect(cmp.onHitRate, greaterThan(cmp.offHitRate));
    });
  });
}
