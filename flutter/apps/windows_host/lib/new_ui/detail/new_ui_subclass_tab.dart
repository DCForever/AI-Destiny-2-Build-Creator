import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_synergy_toggle.dart';

/// Subclass detail tab (mockup 05-subclass): slots, aspects, fragments, mods.
class NewUiSubclassTab extends StatelessWidget {
  const NewUiSubclassTab({
    super.key,
    required this.subclass,
    required this.abilities,
    required this.aspects,
    required this.fragments,
    required this.rankBySynergy,
    required this.onSynergyChanged,
    this.armorMods = const [],
    this.artifactPerks = const [],
  });

  final String subclass;
  final List<String> abilities;
  final List<String> aspects;
  final List<String> fragments;
  final bool rankBySynergy;
  final ValueChanged<bool> onSynergyChanged;
  final List<String> armorMods;
  final List<String> artifactPerks;

  static const _kSafetyNote =
      'Subclass changes are written to the build draft only. Equipping from '
      'Apply to character needs no confirmation, except one optional backup of '
      'what you\'re wearing.';

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final subclassLabel =
        subclass.trim().isEmpty ? '—' : subclass.trim().toUpperCase();
    final slots = _mapAbilitySlots(abilities);

    return ListView(
      key: const Key('new_ui_detail_subclass'),
      padding: const EdgeInsets.all(NewUiTokens.spaceLg),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'SUBCLASS · $subclassLabel',
                style: TextStyle(
                  color: tokens.foreground,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            NewUiSynergyToggle(
              key: const Key('new_ui_subclass_synergy'),
              on: rankBySynergy,
              onPressed: () => onSynergyChanged(!rankBySynergy),
            ),
          ],
        ),
        const SizedBox(height: NewUiTokens.spaceMd),
        _SlotsRow(slots: slots),
        const SizedBox(height: NewUiTokens.spaceLg),
        _PlugSection(
          title: 'Aspects',
          keyPrefix: 'new_ui_subclass_aspects',
          filled: aspects,
          capacity: 2,
          padOpenWhenSynergy: rankBySynergy,
        ),
        const SizedBox(height: NewUiTokens.spaceMd),
        _PlugSection(
          title: 'Fragments',
          keyPrefix: 'new_ui_subclass_fragments',
          filled: fragments,
          capacity: 5,
          padOpenWhenSynergy: true,
        ),
        if (armorMods.isNotEmpty) ...[
          const SizedBox(height: NewUiTokens.spaceMd),
          _ModsSection(mods: armorMods),
        ],
        const SizedBox(height: NewUiTokens.spaceMd),
        _ArtifactSection(perks: artifactPerks),
        const SizedBox(height: NewUiTokens.spaceLg),
        const _SafetyNote(text: _kSafetyNote),
      ],
    );
  }
}

class _SlotsRow extends StatelessWidget {
  const _SlotsRow({required this.slots});

  final Map<String, String?> slots;

  static const _defs = <({String id, String label})>[
    (id: 'super', label: 'Super'),
    (id: 'class', label: 'Class ability'),
    (id: 'jump', label: 'Jump'),
    (id: 'melee', label: 'Melee'),
    (id: 'grenade', label: 'Grenade'),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _defs.length; i++) ...[
          if (i > 0) const SizedBox(width: NewUiTokens.spaceSm),
          Expanded(
            child: _AbilitySlotBox(
              key: Key('new_ui_subclass_slot_${_defs[i].id}'),
              label: _defs[i].label,
              value: slots[_defs[i].id],
            ),
          ),
        ],
      ],
    );
  }
}

class _AbilitySlotBox extends StatelessWidget {
  const _AbilitySlotBox({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final filled = (value ?? '').trim().isNotEmpty;
    final body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: tokens.muted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: NewUiTokens.spaceXs),
          Text(
            filled ? value!.trim() : 'Not specified in the source link',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: filled ? tokens.foreground : tokens.muted,
              fontSize: 10.5,
              height: 1.2,
              fontStyle: filled ? FontStyle.normal : FontStyle.italic,
            ),
          ),
          if (filled) ...[
            const SizedBox(height: NewUiTokens.spaceXs),
            Text(
              'From the DIM link',
              style: TextStyle(color: tokens.muted, fontSize: 9),
            ),
          ],
        ],
    );
    return filled
        ? Container(
            padding: const EdgeInsets.all(NewUiTokens.spaceSm),
            decoration: BoxDecoration(
              color: tokens.panelRaised,
              border: Border.all(color: tokens.hairlineStrong),
            ),
            child: body,
          )
        : _DashedOutline(
            color: tokens.muted.withValues(alpha: 0.5),
            padding: const EdgeInsets.all(NewUiTokens.spaceSm),
            background: tokens.panelRaised,
            child: body,
          );
  }
}

class _PlugSection extends StatelessWidget {
  const _PlugSection({
    required this.title,
    required this.keyPrefix,
    required this.filled,
    required this.capacity,
    required this.padOpenWhenSynergy,
  });

  final String title;
  final String keyPrefix;
  final List<String> filled;
  final int capacity;
  final bool padOpenWhenSynergy;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final names = [
      for (final n in filled)
        if (n.trim().isNotEmpty) n.trim(),
    ];
    final openCount = padOpenWhenSynergy
        ? (capacity - names.length).clamp(0, capacity)
        : 0;

    return Column(
      key: Key(keyPrefix),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title.toUpperCase(),
              style: TextStyle(
                color: tokens.foreground,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: NewUiTokens.spaceSm),
            _CountBadge(count: names.length, of: capacity),
          ],
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        Wrap(
          spacing: NewUiTokens.spaceSm,
          runSpacing: NewUiTokens.spaceXs,
          children: [
            for (var i = 0; i < names.length; i++)
              _FilledChip(
                key: Key('${keyPrefix}_filled_$i'),
                label: names[i],
              ),
            for (var i = 0; i < openCount; i++)
              _OpenSlotChip(
                key: Key('${keyPrefix}_open_$i'),
              ),
          ],
        ),
      ],
    );
  }
}

class _ModsSection extends StatelessWidget {
  const _ModsSection({required this.mods});

  final List<String> mods;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Column(
      key: const Key('new_ui_subclass_armor_mods'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ARMOR MODS',
          style: TextStyle(
            color: tokens.foreground,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        Wrap(
          spacing: NewUiTokens.spaceSm,
          runSpacing: NewUiTokens.spaceXs,
          children: [
            for (var i = 0; i < mods.length; i++)
              _FilledChip(
                key: Key('new_ui_subclass_mod_$i'),
                label: mods[i].trim(),
              ),
          ],
        ),
      ],
    );
  }
}

class _ArtifactSection extends StatelessWidget {
  const _ArtifactSection({required this.perks});

  final List<String> perks;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final names = [
      for (final p in perks)
        if (p.trim().isNotEmpty) p.trim(),
    ];
    return Column(
      key: const Key('new_ui_subclass_artifact'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ARTIFACT PERKS',
          style: TextStyle(
            color: tokens.foreground,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        if (names.isEmpty)
          Text(
            'Not stored in the DIM link for this build.',
            style: TextStyle(color: tokens.muted, fontSize: 10.5),
          )
        else
          Wrap(
            spacing: NewUiTokens.spaceSm,
            runSpacing: NewUiTokens.spaceXs,
            children: [
              for (var i = 0; i < names.length; i++)
                _FilledChip(
                  key: Key('new_ui_subclass_artifact_$i'),
                  label: names[i],
                ),
            ],
          ),
      ],
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.of});

  final int count;
  final int of;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: tokens.hairlineStrong),
      ),
      child: Text(
        '$count of $of',
        style: TextStyle(color: tokens.muted, fontSize: 9.5),
      ),
    );
  }
}

class _FilledChip extends StatelessWidget {
  const _FilledChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: tokens.hairlineStrong),
        color: tokens.panelRaised,
      ),
      child: Text(
        label,
        style: TextStyle(color: tokens.foreground, fontSize: 10.5),
      ),
    );
  }
}

class _OpenSlotChip extends StatelessWidget {
  const _OpenSlotChip({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return _DashedOutline(
      color: tokens.muted.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Text(
        'Open slot',
        style: TextStyle(
          color: tokens.muted,
          fontSize: 10.5,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

class _DashedOutline extends StatelessWidget {
  const _DashedOutline({
    required this.color,
    required this.child,
    this.padding = const EdgeInsets.all(NewUiTokens.spaceSm),
    this.background,
  });

  final Color color;
  final Widget child;
  final EdgeInsets padding;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRectPainter(color: color),
      child: Container(
        color: background,
        padding: padding,
        child: child,
      ),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  _DashedRectPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 3.0;
    _drawDashedLine(
      canvas,
      paint,
      Offset(0, 0),
      Offset(size.width, 0),
      dash,
      gap,
    );
    _drawDashedLine(
      canvas,
      paint,
      Offset(size.width, 0),
      Offset(size.width, size.height),
      dash,
      gap,
    );
    _drawDashedLine(
      canvas,
      paint,
      Offset(size.width, size.height),
      Offset(0, size.height),
      dash,
      gap,
    );
    _drawDashedLine(
      canvas,
      paint,
      Offset(0, size.height),
      Offset(0, 0),
      dash,
      gap,
    );
  }

  void _drawDashedLine(
    Canvas canvas,
    Paint paint,
    Offset start,
    Offset end,
    double dash,
    double gap,
  ) {
    final delta = end - start;
    final len = delta.distance;
    if (len == 0) return;
    final dir = delta / len;
    var dist = 0.0;
    while (dist < len) {
      final seg = (dist + dash > len) ? len - dist : dash;
      final a = start + dir * dist;
      final b = start + dir * (dist + seg);
      canvas.drawLine(a, b, paint);
      dist += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      key: const Key('new_ui_subclass_safety_note'),
      padding: const EdgeInsets.all(NewUiTokens.spaceMd),
      decoration: BoxDecoration(
        color: tokens.signalDim,
        border: Border.all(color: tokens.hairline),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: tokens.muted,
          fontSize: 10,
          height: 1.35,
        ),
      ),
    );
  }
}

Map<String, String?> _mapAbilitySlots(List<String> abilities) {
  const order = ['super', 'class', 'jump', 'melee', 'grenade'];
  final result = <String, String?>{for (final k in order) k: null};
  if (abilities.isEmpty) return result;

  final used = <int>{};

  void assign(String slot, bool Function(String lower) test) {
    if ((result[slot] ?? '').trim().isNotEmpty) return;
    for (var i = 0; i < abilities.length; i++) {
      if (used.contains(i)) continue;
      final name = abilities[i].trim();
      if (name.isEmpty) continue;
      if (test(name.toLowerCase())) {
        used.add(i);
        result[slot] = name;
        return;
      }
    }
  }

  assign('super', (s) => s.contains('super'));
  assign('grenade', (s) => s.contains('grenade'));
  assign('melee', (s) => s.contains('melee'));
  assign(
    'jump',
    (s) =>
        s.contains('jump') ||
        s.contains('glide') ||
        s.contains('lift') ||
        s.contains('dash'),
  );
  assign(
    'class',
    (s) =>
        s.contains('rift') ||
        s.contains('barricade') ||
        s.contains('dodge') ||
        s.contains('class ability'),
  );

  // Remaining names fill empty slots in display order (skip jump when other
  // combat slots still need a home so Jump stays empty for partial links).
  for (final slot in order) {
    if ((result[slot] ?? '').trim().isNotEmpty) continue;
    if (slot == 'jump') continue;
    for (var i = 0; i < abilities.length; i++) {
      if (used.contains(i)) continue;
      final name = abilities[i].trim();
      if (name.isEmpty) continue;
      used.add(i);
      result[slot] = name;
      break;
    }
  }
  // Only then fill Jump from leftovers.
  if ((result['jump'] ?? '').trim().isEmpty) {
    for (var i = 0; i < abilities.length; i++) {
      if (used.contains(i)) continue;
      final name = abilities[i].trim();
      if (name.isEmpty) continue;
      result['jump'] = name;
      break;
    }
  }
  return result;
}