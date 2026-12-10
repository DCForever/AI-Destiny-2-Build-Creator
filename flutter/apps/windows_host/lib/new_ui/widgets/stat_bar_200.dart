import 'package:destiny2_sandbox_data/destiny2_sandbox_data.dart' as sandbox;
import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_models.dart';
import '../theme/new_ui_tokens.dart';

/// Hard scale for new-UI armor stats (0–200).
const int kNewUiStatBarMax = 200;

/// Start of the secondary-bonus tier on the 0–200 scale.
const int kNewUiStatSecondaryFloor = 100;

/// Formats the readable value line for [StatBar200] (and widget tests).
///
/// Denominator is [target] when set, otherwise [kNewUiStatBarMax] (200).
/// Examples: `60 / 200` (no target), `90 / 100` (target 100).
String formatStatBar200Text({
  required int value,
  int? target,
}) {
  final clamped = value.clamp(0, kNewUiStatBarMax);
  final denom = target ?? kNewUiStatBarMax;
  return '$clamped / $denom';
}

/// Plain-language sub-line under each stat (no "batch" / "secondary" jargon).
///
/// Examples: `Target 100 · current tier 10`, `Current tier 7`.
String formatStatBar200Subline({
  required int value,
  int? target,
}) {
  final clamped = value.clamp(0, kNewUiStatBarMax);
  final tier = clamped ~/ 10;
  if (target != null) {
    return 'Target $target · current tier $tier';
  }
  return 'Current tier $tier';
}

/// Named enhanced (101–200) benefit lines from sandbox [statBenefits].
///
/// Uses public [sandbox.computeBenefitsAt] only (no sandbox edits): lines at
/// [value] that are not present at 100, minus [StatBenefitDefinition.enhancedNotes].
/// Empty at or under 100. Never returns the generic word "secondary".
List<String> formatStatBar200EnhancedBenefits({
  required MockStatId statId,
  required int value,
}) {
  final sandboxStat = _sandboxStatFor(statId);
  if (sandboxStat == null) return const [];
  if (value <= kNewUiStatSecondaryFloor) return const [];
  final atValue = sandbox.computeBenefitsAt(sandboxStat, value);
  final atFloor = sandbox.computeBenefitsAt(
    sandboxStat,
    kNewUiStatSecondaryFloor,
  );
  final notes = {
    for (final n in sandbox.statBenefits[sandboxStat]?.enhancedNotes ??
        const <String>[])
      n,
  };
  final base = atFloor.toSet();
  return [
    for (final line in atValue)
      if (!base.contains(line) && !notes.contains(line)) line,
  ];
}

sandbox.ArmorStatName? _sandboxStatFor(MockStatId id) {
  switch (id) {
    case MockStatId.health:
      return sandbox.ArmorStatName.health;
    case MockStatId.melee:
      return sandbox.ArmorStatName.melee;
    case MockStatId.grenade:
      return sandbox.ArmorStatName.grenade;
    case MockStatId.superAbility:
      return sandbox.ArmorStatName.superStat;
    case MockStatId.classAbility:
      return sandbox.ArmorStatName.classStat;
    case MockStatId.weapons:
      return sandbox.ArmorStatName.weapons;
  }
}

/// Compact 0–200 stat row: tick at 100, gold hatch 100–200, optional target
/// marker, dashed shortfall + "short by N". Named enhanced benefits (not the
/// word "secondary") distinguish the 100+ tier.
///
/// When [target] is null, the value reads `N / 200` and there is no shortfall
/// cue. When set, the value reads `N / target` and shortfall compares to it.
class StatBar200 extends StatelessWidget {
  const StatBar200({
    super.key,
    required this.label,
    required this.value,
    this.target,
    this.statId,
    this.enhancedBenefits,
  });

  final String label;
  final int value;

  /// Preferred soft target. Null = no target (denominator 200, no shortfall).
  final int? target;

  /// When set, enhanced lines come from sandbox [computeBenefitsAt] diff.
  final MockStatId? statId;

  /// Override benefit lines (tests). Null → derive from [statId] + [value].
  final List<String>? enhancedBenefits;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final clamped = value.clamp(0, kNewUiStatBarMax);
    final int? safeTarget =
        target == null ? null : target!.clamp(0, kNewUiStatBarMax);
    final shortBy =
        safeTarget != null && safeTarget > clamped ? safeTarget - clamped : 0;
    final benefits = enhancedBenefits ??
        (statId == null
            ? const <String>[]
            : formatStatBar200EnhancedBenefits(
                statId: statId!,
                value: clamped,
              ));
    final text = formatStatBar200Text(value: clamped, target: safeTarget);
    final subline = formatStatBar200Subline(value: clamped, target: safeTarget);
    final benefitJoined = benefits.join(', ');
    final semantics = [
      text,
      subline,
      if (benefitJoined.isNotEmpty) benefitJoined,
      if (shortBy > 0) 'short by $shortBy',
    ].join(', ');
    final denom = safeTarget ?? kNewUiStatBarMax;
    final slug = label.toLowerCase();

    return Semantics(
      label: '$label $semantics',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 64,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.foreground,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            const SizedBox(width: NewUiTokens.spaceSm),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _BarTrack(
                  value: clamped,
                  target: safeTarget,
                  shortOfTarget: shortBy > 0,
                  tokens: tokens,
                ),
              ),
            ),
            const SizedBox(width: NewUiTokens.spaceSm),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 108, maxWidth: 168),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$clamped',
                          style: TextStyle(
                            color: tokens.foreground,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        TextSpan(
                          text: ' / $denom',
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 11,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    key: Key('stat_bar_200_text_$slug'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                  ),
                  Text(
                    subline,
                    key: Key('stat_bar_200_subline_$slug'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 9.5,
                      height: 1.15,
                    ),
                  ),
                  for (var i = 0; i < benefits.length; i++)
                    Text(
                      benefits[i],
                      key: i == 0
                          ? Key('stat_bar_200_secondary_$slug')
                          : Key('stat_bar_200_secondary_${slug}_$i'),
                      textAlign: TextAlign.right,
                      softWrap: true,
                      style: TextStyle(
                        color: tokens.tier100Plus,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        height: 1.15,
                      ),
                    ),
                  if (shortBy > 0)
                    Text(
                      'short by $shortBy',
                      key: Key('stat_bar_200_short_$slug'),
                      style: TextStyle(
                        color: tokens.tier100Plus,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarTrack extends StatelessWidget {
  const _BarTrack({
    required this.value,
    required this.target,
    required this.shortOfTarget,
    required this.tokens,
  });

  final int value;
  final int? target;
  final bool shortOfTarget;
  final NewUiTokens tokens;

  @override
  Widget build(BuildContext context) {
    // Thin track matching 12-stats-200 mockup (not a thick block).
    return SizedBox(
      height: 8,
      child: CustomPaint(
        painter: _StatBar200Painter(
          value: value,
          target: target,
          shortOfTarget: shortOfTarget,
          track: tokens.hairlineStrong,
          fill: tokens.foreground.withValues(alpha: 0.62),
          hatchFace: tokens.tier100Plus,
          hatchStroke: tokens.tier100PlusHatch,
          tick: tokens.muted.withValues(alpha: 0.7),
          targetMark: tokens.signal,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _StatBar200Painter extends CustomPainter {
  _StatBar200Painter({
    required this.value,
    required this.target,
    required this.shortOfTarget,
    required this.track,
    required this.fill,
    required this.hatchFace,
    required this.hatchStroke,
    required this.tick,
    required this.targetMark,
  });

  final int value;
  final int? target;
  final bool shortOfTarget;
  final Color track;
  final Color fill;
  final Color hatchFace;
  final Color hatchStroke;
  final Color tick;
  final Color targetMark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(1));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = track,
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = track.withValues(alpha: 0.18),
    );

    final primaryEnd =
        (value.clamp(0, kNewUiStatSecondaryFloor) / kNewUiStatBarMax) *
            size.width;
    if (primaryEnd > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, primaryEnd, size.height),
        Paint()..color = fill,
      );
    }

    if (value > kNewUiStatSecondaryFloor) {
      final start =
          (kNewUiStatSecondaryFloor / kNewUiStatBarMax) * size.width;
      final end =
          (value.clamp(0, kNewUiStatBarMax) / kNewUiStatBarMax) * size.width;
      final hatchRect = Rect.fromLTRB(start, 0, end, size.height);
      canvas.drawRect(
        hatchRect,
        Paint()..color = hatchFace.withValues(alpha: 0.22),
      );
      final stroke = Paint()
        ..color = hatchStroke
        ..strokeWidth = 1;
      const step = 4.0;
      for (double x = hatchRect.left - hatchRect.height;
          x < hatchRect.right + hatchRect.height;
          x += step) {
        canvas.drawLine(
          Offset(x, hatchRect.bottom),
          Offset(x + hatchRect.height, hatchRect.top),
          stroke,
        );
      }
    }

    // 100 tick (start of secondary).
    final tickX =
        (kNewUiStatSecondaryFloor / kNewUiStatBarMax) * size.width;
    canvas.drawLine(
      Offset(tickX, 0),
      Offset(tickX, size.height),
      Paint()
        ..color = tick
        ..strokeWidth = 1,
    );

    // Target marker only when a real target is set.
    if (target != null) {
      final targetX = (target! / kNewUiStatBarMax) * size.width;
      canvas.drawLine(
        Offset(targetX, -1),
        Offset(targetX, size.height + 1),
        Paint()
          ..color = targetMark
          ..strokeWidth = 1.5,
      );
    }

    if (shortOfTarget) {
      final dash = Paint()
        ..color = hatchFace
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;
      _dashRect(canvas, rect.deflate(0.5), dash, 3, 2);
    }
  }

  void _dashRect(
    Canvas canvas,
    Rect rect,
    Paint paint,
    double dash,
    double gap,
  ) {
    void dashLine(Offset a, Offset b) {
      final total = (b - a).distance;
      if (total <= 0) return;
      final dir = (b - a) / total;
      var drawn = 0.0;
      var on = true;
      while (drawn < total) {
        final len = on ? dash : gap;
        final next = (drawn + len).clamp(0, total).toDouble();
        if (on) {
          canvas.drawLine(a + dir * drawn, a + dir * next, paint);
        }
        drawn = next;
        on = !on;
      }
    }

    dashLine(rect.topLeft, rect.topRight);
    dashLine(rect.topRight, rect.bottomRight);
    dashLine(rect.bottomRight, rect.bottomLeft);
    dashLine(rect.bottomLeft, rect.topLeft);
  }

  @override
  bool shouldRepaint(covariant _StatBar200Painter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.target != target ||
        oldDelegate.shortOfTarget != shortOfTarget ||
        oldDelegate.track != track ||
        oldDelegate.fill != fill ||
        oldDelegate.hatchFace != hatchFace ||
        oldDelegate.hatchStroke != hatchStroke ||
        oldDelegate.tick != tick ||
        oldDelegate.targetMark != targetMark;
  }
}
