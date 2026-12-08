import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/new_ui/detail/creator_claims_section.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CreatorClaim claim({
  required String date,
  required String activity,
  required String quote,
  required String videoUrl,
}) {
  return CreatorClaim(
    text: quote,
    date: date,
    activity: activity,
    metricType: 'kills',
    value: '100',
    unit: 'kills',
    quote: quote,
    videoUrl: videoUrl,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: ThemeData(
        brightness: Brightness.dark,
        extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
      ),
      home: Scaffold(body: child),
    );
  }

  testWidgets('hidden when no creator claims', (tester) async {
    await tester.pumpWidget(
      wrap(const CreatorClaimsSection(claims: [])),
    );
    expect(find.byKey(const Key('new_ui_creator_claims')), findsNothing);
  });

  testWidgets('shows date activity quote video in matrix order unranked',
      (tester) async {
    final opened = <String>[];
    final claims = [
      claim(
        date: '2026-01-02',
        activity: 'Salvation\'s Edge',
        quote: 'First clear claim',
        videoUrl: 'https://www.youtube.com/watch?v=one',
      ),
      claim(
        date: '2025-12-01',
        activity: 'Onslaught',
        quote: 'Second claim stays second',
        videoUrl: 'https://youtu.be/two',
      ),
    ];

    await tester.pumpWidget(
      wrap(
        CreatorClaimsSection(
          claims: claims,
          onOpenVideo: (url) async => opened.add(url),
        ),
      ),
    );

    expect(find.byKey(const Key('new_ui_creator_claims')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_creator_claim_0')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_creator_claim_1')), findsOneWidget);
    expect(find.textContaining('2026-01-02'), findsOneWidget);
    expect(find.textContaining("Salvation's Edge"), findsOneWidget);
    expect(find.text('First clear claim'), findsOneWidget);
    expect(find.text('Second claim stays second'), findsOneWidget);
    expect(find.text('Watch video'), findsNWidgets(2));

    // Order: claim 0 appears above claim 1 (not ranked by date).
    final y0 = tester.getTopLeft(find.byKey(const Key('new_ui_creator_claim_0'))).dy;
    final y1 = tester.getTopLeft(find.byKey(const Key('new_ui_creator_claim_1'))).dy;
    expect(y0, lessThan(y1));

    await tester.tap(find.byKey(const Key('new_ui_creator_claim_video_0')));
    await tester.pump();
    expect(opened, ['https://www.youtube.com/watch?v=one']);
  });

  testWidgets('non-youtube video is not a link', (tester) async {
    await tester.pumpWidget(
      wrap(
        CreatorClaimsSection(
          claims: [
            claim(
              date: '2026-01-01',
              activity: 'Raid',
              quote: 'No video host',
              videoUrl: 'https://example.com/v',
            ),
          ],
        ),
      ),
    );
    expect(find.byKey(const Key('new_ui_creator_claim_video_0')), findsNothing);
    expect(find.text('Watch video'), findsNothing);
  });

  testWidgets('youtube lookalike host hides Watch video and never opens',
      (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(
      wrap(
        CreatorClaimsSection(
          claims: [
            claim(
              date: '2026-03-01',
              activity: 'Onslaught',
              quote: 'Lookalike must not link',
              videoUrl: 'https://youtube.com.example.com/watch?v=abc',
            ),
          ],
          onOpenVideo: (url) async => opened.add(url),
        ),
      ),
    );
    expect(
      tester.widgetList(find.byKey(const Key('new_ui_creator_claim_video_0'))),
      isEmpty,
    );
    expect(tester.widgetList(find.text('Watch video')), isEmpty);
    expect(opened, isEmpty);
  });
}
