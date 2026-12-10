import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_gear_tables.dart';
import '../../builds_mock/builds_mock_models.dart';
import '../../builds_mock/builds_mock_presentation.dart';
import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_synergy_toggle.dart';

/// One synergy-driven weapon row (host supplies real data only).
class NewUiWeaponRecommendation {
  const NewUiWeaponRecommendation({
    required this.slot,
    required this.name,
    this.subtype = '',
    this.why = '',
    this.inventoryLabel = '',
    this.canAdd = false,
    this.isExotic = false,
  });

  final String slot;
  final String name;
  final String subtype;
  final String why;
  final String inventoryLabel;
  final bool canAdd;

  /// When true, draft write may set exotic weapon meta on the build.
  final bool isExotic;
}

/// Weapons detail tab (mockup 04-weapons): current loadout + recommendations.
class NewUiWeaponsTab extends StatelessWidget {
  const NewUiWeaponsTab({
    super.key,
    required this.loadout,
    this.fillInPlan,
    required this.rankBySynergy,
    required this.onSynergyChanged,
    this.synergyRecommendations,
    this.onAddToBuild,
  });

  final MockBuild loadout;
  final FillInSavedBuildPlan? fillInPlan;
  final bool rankBySynergy;
  final ValueChanged<bool> onSynergyChanged;
  final List<NewUiWeaponRecommendation>? synergyRecommendations;
  final void Function(NewUiWeaponRecommendation recommendation)? onAddToBuild;

  @override
  Widget build(BuildContext context) {
    final rows = buildsMockWeaponRows(build: loadout, plan: fillInPlan);
    return ListView(
      key: const Key('new_ui_detail_weapons_tab'),
      padding: const EdgeInsets.all(NewUiTokens.spaceLg),
      children: [
        Text(
          'CURRENT WEAPONS',
          style: _sectionTitleStyle(context),
        ),
        const SizedBox(height: NewUiTokens.spaceSm),
        _CurrentWeaponsSection(rows: rows),
        const SizedBox(height: NewUiTokens.spaceLg),
        _RecommendedHeader(
          rankBySynergy: rankBySynergy,
          onSynergyChanged: onSynergyChanged,
        ),
        const SizedBox(height: NewUiTokens.spaceSm),
        _RecommendedTable(
          rows: rows,
          rankBySynergy: rankBySynergy,
          synergyRecommendations: synergyRecommendations,
          onAddToBuild: onAddToBuild,
        ),
      ],
    );
  }

  static TextStyle _sectionTitleStyle(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return TextStyle(
      color: tokens.foreground,
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    );
  }
}

class _CurrentWeaponsSection extends StatelessWidget {
  const _CurrentWeaponsSection({required this.rows});

  final List<BuildsMockWeaponRow> rows;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('new_ui_weapons_current'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(width: NewUiTokens.spaceSm),
          Expanded(
            child: _CurrentWeaponCard(
              key: Key(
                'new_ui_weapons_current_${rows[i].slotLabel.toLowerCase()}',
              ),
              row: rows[i],
            ),
          ),
        ],
      ],
    );
  }
}

class _CurrentWeaponCard extends StatelessWidget {
  const _CurrentWeaponCard({super.key, required this.row});

  final BuildsMockWeaponRow row;

  bool get _empty =>
      row.itemName.trim().isEmpty || row.itemName.startsWith('Not in');

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final exotic = row.isExotic && !_empty;
    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (exotic)
          Container(
            width: 3,
            margin: const EdgeInsets.only(right: NewUiTokens.spaceSm),
            color: tokens.tier100Plus,
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row.slotLabel.toUpperCase(),
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: NewUiTokens.spaceXs),
              Text(
                _empty ? 'Empty in the link' : row.itemName,
                style: TextStyle(
                  color: _empty
                      ? tokens.muted
                      : (exotic ? tokens.tier100Plus : tokens.foreground),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  fontStyle: _empty ? FontStyle.italic : FontStyle.normal,
                ),
              ),
              if (!_empty) ...[
                const SizedBox(height: NewUiTokens.spaceXs),
                Text(
                  exotic
                      ? 'Exotic · From the DIM link'
                      : 'From the DIM link',
                  style: TextStyle(color: tokens.muted, fontSize: 9.5),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    if (_empty) {
      return _DashedWeaponCard(
        color: tokens.muted.withValues(alpha: 0.45),
        background: tokens.panelRaised,
        child: body,
      );
    }
    return Container(
      padding: const EdgeInsets.all(NewUiTokens.spaceMd),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        border: Border.all(color: tokens.hairlineStrong),
      ),
      child: body,
    );
  }
}

/// Empty kinetic/energy slots use a dashed outline (mockup 04-weapons).
class _DashedWeaponCard extends StatelessWidget {
  const _DashedWeaponCard({
    required this.color,
    required this.background,
    required this.child,
  });

  final Color color;
  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRectPainter(color: color),
      child: Container(
        color: background,
        padding: const EdgeInsets.all(NewUiTokens.spaceMd),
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
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const dash = 4.0;
    const gap = 3.0;
    final path = Path()..addRect(Offset.zero & size);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _RecommendedHeader extends StatelessWidget {
  const _RecommendedHeader({
    required this.rankBySynergy,
    required this.onSynergyChanged,
  });

  final bool rankBySynergy;
  final ValueChanged<bool> onSynergyChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Row(
      key: const Key('new_ui_weapons_recommended'),
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'RECOMMENDED WEAPONS',
                style: NewUiWeaponsTab._sectionTitleStyle(context),
              ),
              Text(
                rankBySynergy
                    ? 'Ranked by synergy with the chosen sets'
                    : 'Turn synergy on to see ranked swaps',
                style: TextStyle(color: tokens.muted, fontSize: 9.5),
              ),
            ],
          ),
        ),
        NewUiSynergyToggle(
          key: const Key('new_ui_weapons_synergy'),
          on: rankBySynergy,
          onPressed: () => onSynergyChanged(!rankBySynergy),
        ),
      ],
    );
  }
}

class _RecommendedTable extends StatefulWidget {
  const _RecommendedTable({
    required this.rows,
    required this.rankBySynergy,
    this.synergyRecommendations,
    this.onAddToBuild,
  });

  final List<BuildsMockWeaponRow> rows;
  final bool rankBySynergy;
  final List<NewUiWeaponRecommendation>? synergyRecommendations;
  final void Function(NewUiWeaponRecommendation recommendation)? onAddToBuild;

  @override
  State<_RecommendedTable> createState() => _RecommendedTableState();
}

class _RecommendedTableState extends State<_RecommendedTable> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant _RecommendedTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(
          oldWidget.synergyRecommendations,
          widget.synergyRecommendations,
        ) ||
        oldWidget.rankBySynergy != widget.rankBySynergy) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Mockup 04-weapons: ranked table only while synergy is on.
    if (!widget.rankBySynergy) {
      return _emptyHint(
        context,
        'Turn synergy on to see ranked swaps.',
      );
    }
    final recs = widget.synergyRecommendations;
    if (recs != null && recs.isNotEmpty) {
      return _TableShell(
        child: Column(
          children: [
            for (var i = 0; i < recs.length; i++)
              _RecRow(
                key: Key('new_ui_weapons_rec_$i'),
                slot: recs[i].slot,
                weapon: _weaponLine(recs[i]),
                why: recs[i].why,
                inventory: recs[i].inventoryLabel,
                selected: _selectedIndex == i,
                // Show Add for addable rows whenever the host wired a callback.
                // Enabled only after the row is selected (BUG-20261210-002).
                showAdd: recs[i].canAdd && widget.onAddToBuild != null,
                onSelect: () => setState(() => _selectedIndex = i),
                onAdd: recs[i].canAdd &&
                        widget.onAddToBuild != null &&
                        _selectedIndex == i
                    ? () => widget.onAddToBuild!(recs[i])
                    : null,
              ),
          ],
        ),
      );
    }
    return _emptyHint(context, 'No recommendations yet');
  }

  static String _weaponLine(NewUiWeaponRecommendation r) {
    final sub = r.subtype.trim();
    if (sub.isEmpty) return r.name.trim();
    return '${r.name.trim()} · $sub';
  }

  Widget _emptyHint(BuildContext context, String message) {
    final tokens = NewUiTokens.of(context);
    return Container(
      key: const Key('new_ui_weapons_rec_empty'),
      padding: const EdgeInsets.all(NewUiTokens.spaceMd),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        border: Border.all(color: tokens.hairline),
      ),
      child: Text(
        message,
        style: TextStyle(color: tokens.muted, fontSize: 10.5),
      ),
    );
  }
}

class _TableShell extends StatelessWidget {
  const _TableShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      key: const Key('new_ui_weapons_rec_table'),
      padding: const EdgeInsets.all(NewUiTokens.spaceMd),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TableHeader(),
          Divider(height: NewUiTokens.spaceMd, color: tokens.hairline),
          child,
        ],
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    Text cell(String label, {int flex = 1}) => Text(
          label.toUpperCase(),
          style: TextStyle(
            color: tokens.muted,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.35,
          ),
        );
    return Row(
      children: [
        Expanded(flex: 2, child: cell('Slot')),
        Expanded(flex: 4, child: cell('Weapon')),
        Expanded(flex: 4, child: cell('Why it fits')),
        Expanded(flex: 3, child: cell('Inventory')),
        const SizedBox(width: 96),
      ],
    );
  }
}

class _RecRow extends StatelessWidget {
  const _RecRow({
    super.key,
    required this.slot,
    required this.weapon,
    required this.why,
    required this.inventory,
    required this.selected,
    required this.showAdd,
    required this.onSelect,
    this.onAdd,
  });

  final String slot;
  final String weapon;
  final String why;
  final String inventory;
  final bool selected;
  final bool showAdd;
  final VoidCallback onSelect;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    TextStyle data = TextStyle(color: tokens.foreground, fontSize: 10.5);
    final addEnabled = onAdd != null;
    return Material(
      color: selected ? tokens.signalDim.withValues(alpha: 0.18) : Colors.transparent,
      child: InkWell(
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  slot.toUpperCase(),
                  style: data.copyWith(color: tokens.muted),
                ),
              ),
              Expanded(flex: 4, child: Text(weapon, style: data)),
              Expanded(
                flex: 4,
                child: Text(why, style: data.copyWith(color: tokens.muted)),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  inventory,
                  style: data.copyWith(color: tokens.muted),
                ),
              ),
              if (showAdd)
                TextButton(
                  key: addEnabled
                      ? const Key('new_ui_weapons_add_to_build')
                      : const Key('new_ui_weapons_add_to_build_disabled'),
                  onPressed: onAdd,
                  style: TextButton.styleFrom(
                    foregroundColor:
                        addEnabled ? tokens.signal : tokens.muted,
                    disabledForegroundColor: tokens.muted,
                    minimumSize: const Size(96, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text(
                    '+ Add to build',
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
              else
                const SizedBox(width: 96),
            ],
          ),
        ),
      ),
    );
  }
}