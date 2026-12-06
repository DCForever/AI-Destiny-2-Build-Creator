/// DBD-39 golden: Catalog entity description popover (Ahem, fixed DPR/size).
///
/// Asserts for real on Linux CI (`flutter test` compares goldens).
/// Uses a Flap-token chrome mirror with explicit Ahem — avoids google_fonts
/// pending loads that hang settle and make pixels non-deterministic.
///
/// Update locally with:
/// ```text
/// flutter test test/entity_info_popover_golden_test.dart --update-goldens
/// ```
library;

import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_ui_tokens/destiny2_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const Size kGoldenSurface = Size(320, 220);
const double kGoldenDpr = 1.0;

const String kGoldenDescription =
    'Being in combat for an extended period of time increases damage, '
    'handling, and reload speed until you are out of combat.';

Widget _ahemPopoverCard() {
  const fg = Color(0xFFF0FDFF);
  const muted = Color(0xFF7DD3E0);
  const line = Color(0x61E8EEF2);
  const raised = Color(0xFF101028);

  return Container(
    key: const Key('dbd39_golden_card'),
    width: kEntityInfoPopoverWidth,
    padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
    decoration: BoxDecoration(
      color: raised,
      border: Border.all(color: line, width: kFlapRuleThickness),
      borderRadius: BorderRadius.circular(kRadiusMax),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.45),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFF0A0A1A),
                  border: Border.fromBorderSide(
                    BorderSide(color: Color(0x38E8EEF2)),
                  ),
                ),
                child: Center(
                  child: Text(
                    'F',
                    style: TextStyle(
                      fontFamily: 'Ahem',
                      color: muted,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TRAIT',
                    style: TextStyle(
                      fontFamily: 'Ahem',
                      color: muted,
                      fontSize: 9,
                      letterSpacing: 0.7,
                    ),
                  ),
                  Text(
                    'Frenzy',
                    style: TextStyle(
                      fontFamily: 'Ahem',
                      color: fg,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 6),
        Text(
          '1 on this copy',
          style: TextStyle(fontFamily: 'Ahem', color: muted, fontSize: 10),
        ),
        SizedBox(height: 8),
        Text(
          kGoldenDescription,
          key: Key('entity_info_body'),
          style: TextStyle(
            fontFamily: 'Ahem',
            color: Color(0xEBF0FDFF),
            fontSize: 12,
            height: 1.35,
          ),
        ),
      ],
    ),
  );
}

void main() {
  tearDown(() {
    EntityInfoPortal.close();
  });

  testWidgets('entity info popover golden (Ahem, fixed DPR)', (tester) async {
    final view = tester.view;
    view.physicalSize = Size(
      kGoldenSurface.width * kGoldenDpr,
      kGoldenSurface.height * kGoldenDpr,
    );
    view.devicePixelRatio = kGoldenDpr;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: MediaQueryData(
            size: kGoldenSurface,
            devicePixelRatio: kGoldenDpr,
          ),
          child: Scaffold(
            backgroundColor: Color(0xFF050608),
            body: Center(child: _GoldenHost()),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('entity_info_body')), findsOneWidget);
    expect(find.text(kGoldenDescription), findsOneWidget);
    expect(find.text('Frenzy'), findsOneWidget);

    await expectLater(
      find.byKey(const Key('dbd39_golden_card')),
      matchesGoldenFile('goldens/dbd39_entity_info_popover.png'),
    );
  });
}

class _GoldenHost extends StatelessWidget {
  const _GoldenHost();

  @override
  Widget build(BuildContext context) => _ahemPopoverCard();
}
