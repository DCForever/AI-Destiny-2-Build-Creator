import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_build_detail_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/new_ui/widgets/dim_share_url.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MockBuild _build({String? dimLink}) {
  return MockBuild(
    id: 'dim-a',
    name: 'Synthetic DIM gate',
    subclass: 'Prismatic',
    exoticArmor: 'Dawn Chorus',
    exoticWeapon: 'Ergo Sum',
    slots: const [],
    loop: 'Synthetic loop',
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [],
    stats: const [
      MockStatTotal(id: MockStatId.health, value: 70),
    ],
    dimLink: dimLink,
  );
}

const _derived = BuildsMockDerivedName(
  classLabel: 'Warlock',
  elementLabel: 'Prismatic',
  superLabel: null,
  exoticArmor: 'Dawn Chorus',
  exoticWeapon: 'Ergo Sum',
  synergy: null,
  duplicateSuffix: null,
  sourceName: 'Synthetic DIM gate',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('allowedDimShareUri accepts https dim.gg only', () {
    final ok = allowedDimShareUri('https://dim.gg/abc123');
    expect(ok?.scheme, 'https');
    expect(ok?.host, 'dim.gg');
    expect(ok?.path, '/abc123');

    // Case-insensitive host + scheme.
    expect(
      allowedDimShareUri('HTTPS://DIM.GG/share')?.host,
      'dim.gg',
    );
  });

  test('allowedDimShareUri rejects unsafe schemes hosts and userinfo', () {
    expect(allowedDimShareUri('http://dim.gg/abc'), isNull);
    expect(allowedDimShareUri('file:///tmp/x'), isNull);
    expect(allowedDimShareUri('javascript:alert(1)'), isNull);
    expect(allowedDimShareUri('intent://dim.gg/#Intent;end'), isNull);
    expect(allowedDimShareUri('https://dim.gg.example.com/abc'), isNull);
    expect(allowedDimShareUri('https://user@dim.gg/abc'), isNull);
    expect(allowedDimShareUri('https://dim.gg./abc'), isNull);
    expect(allowedDimShareUri('https://notdim.gg/abc'), isNull);
    expect(allowedDimShareUri('https://app.destinyitemmanager.com/'), isNull);
    expect(allowedDimShareUri(''), isNull);
    expect(allowedDimShareUri(null), isNull);
    expect(allowedDimShareUri('   '), isNull);
  });

  Future<void> pumpDetail(
    WidgetTester tester, {
    required String? dimLink,
    Future<void> Function(Uri uri)? onOpenDimLink,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1100, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.dark).copyWith(
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: NewUiBuildDetailPage(
            build: _build(dimLink: dimLink),
            derivedName: _derived,
            onApply: () {},
            applyEnabled: false,
            onOpenDimLink: onOpenDimLink,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('allowed https dim.gg shows DIM link and launches validated URI',
      (tester) async {
    final launched = <Uri>[];
    const raw = 'https://dim.gg/synth-share';
    await pumpDetail(
      tester,
      dimLink: raw,
      onOpenDimLink: (uri) async => launched.add(uri),
    );

    expect(find.byKey(const Key('new_ui_detail_dim_dim-a')), findsOneWidget);
    expect(find.text('DIM link'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_detail_dim_dim-a')));
    await tester.pump();
    expect(launched, hasLength(1));
    expect(launched.single.toString(), raw);
    expect(launched.single.host, 'dim.gg');
  });

  testWidgets('http dim.gg renders no DIM link button', (tester) async {
    final launched = <Uri>[];
    await pumpDetail(
      tester,
      dimLink: 'http://dim.gg/synth',
      onOpenDimLink: (uri) async => launched.add(uri),
    );
    expect(find.byKey(const Key('new_ui_detail_dim_dim-a')), findsNothing);
    expect(find.text('DIM link'), findsNothing);
    expect(launched, isEmpty);
  });

  testWidgets('file and javascript dim candidates render no DIM link',
      (tester) async {
    final launched = <Uri>[];
    await pumpDetail(
      tester,
      dimLink: 'file:///tmp/dim',
      onOpenDimLink: (uri) async => launched.add(uri),
    );
    expect(find.text('DIM link'), findsNothing);
    expect(launched, isEmpty);

    await pumpDetail(
      tester,
      dimLink: 'javascript:alert(1)',
      onOpenDimLink: (uri) async => launched.add(uri),
    );
    expect(find.byKey(const Key('new_ui_detail_dim_dim-a')), findsNothing);
    expect(launched, isEmpty);
  });

  testWidgets('dim.gg lookalike host renders no DIM link button',
      (tester) async {
    final launched = <Uri>[];
    await pumpDetail(
      tester,
      dimLink: 'https://dim.gg.example.com/synth',
      onOpenDimLink: (uri) async => launched.add(uri),
    );
    expect(find.byKey(const Key('new_ui_detail_dim_dim-a')), findsNothing);
    // Exact label only — weapons rows say "Not in DIM link".
    expect(find.text('DIM link'), findsNothing);
    expect(launched, isEmpty);
  });
}
