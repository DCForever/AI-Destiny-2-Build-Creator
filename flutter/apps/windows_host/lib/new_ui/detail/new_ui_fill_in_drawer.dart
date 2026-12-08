import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_synergy_toggle.dart';

/// Dry-run row marker (+ add, ~ change, = keep, – skip).
enum NewUiFillInDryRunMarker {
  add('+'),
  change('~'),
  keep('='),
  skip('–');

  const NewUiFillInDryRunMarker(this.symbol);
  final String symbol;
}

class NewUiFillInDryRunItem {
  const NewUiFillInDryRunItem({
    required this.marker,
    required this.text,
    this.detail = '',
  });

  final NewUiFillInDryRunMarker marker;
  final String text;
  final String detail;
}

class NewUiFillInDryRunStep {
  const NewUiFillInDryRunStep({
    required this.title,
    this.why = '',
    this.items = const [],
  });

  final String title;
  final String why;
  final List<NewUiFillInDryRunItem> items;
}

/// Right-side Fill In dry-run panel (embed beside detail; not a [ModalRoute]).
class NewUiFillInDrawer extends StatelessWidget {
  const NewUiFillInDrawer({
    super.key,
    required this.buildTitle,
    required this.onClose,
    required this.rankBySynergy,
    required this.onSynergyChanged,
    this.exoticOk = false,
    this.subclassOk = false,
    this.setsOk = false,
    this.statsOk = false,
    this.weaponsOk = false,
    this.steps = const [],
    required this.onApply,
    this.onSaveMissing,
    this.onUndo,
    this.applying = false,
    this.width = 380,
  });

  final String buildTitle;
  final VoidCallback onClose;
  final bool rankBySynergy;
  final ValueChanged<bool> onSynergyChanged;
  final bool exoticOk;
  final bool subclassOk;
  final bool setsOk;
  final bool statsOk;
  final bool weaponsOk;
  final List<NewUiFillInDryRunStep> steps;
  final VoidCallback onApply;
  final VoidCallback? onSaveMissing;
  final VoidCallback? onUndo;
  final bool applying;
  final double width;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final title = buildTitle.trim().isEmpty ? '—' : buildTitle.trim();

    return SizedBox(
      width: width,
      child: ColoredBox(
        color: tokens.panelRaised,
        child: Column(
          key: const Key('new_ui_fill_in_drawer'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NewUiTokens.spaceMd,
                NewUiTokens.spaceMd,
                NewUiTokens.spaceXs,
                NewUiTokens.spaceSm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fill In · dry run',
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.foreground,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('new_ui_fill_in_close'),
                      onTap: onClose,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          'Close',
                          style: TextStyle(color: tokens.muted, fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: tokens.hairline),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(NewUiTokens.spaceMd),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Synergy decides what Fill In applies',
                          style: TextStyle(
                            color: tokens.foreground,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      NewUiSynergyToggle(
                        key: const Key('new_ui_fill_in_synergy'),
                        on: rankBySynergy,
                        onPressed: () => onSynergyChanged(!rankBySynergy),
                      ),
                    ],
                  ),
                  const SizedBox(height: NewUiTokens.spaceSm),
                  Wrap(
                    spacing: NewUiTokens.spaceSm,
                    runSpacing: NewUiTokens.spaceXs,
                    children: [
                      _StatusChip(label: 'Exotic armor', ok: exoticOk),
                      _StatusChip(label: 'Subclass', ok: subclassOk),
                      _StatusChip(label: 'Sets', ok: setsOk),
                      _StatusChip(label: 'Stat targets', ok: statsOk),
                      _StatusChip(label: 'Weapons', ok: weaponsOk),
                    ],
                  ),
                  const SizedBox(height: NewUiTokens.spaceMd),
                  if (steps.isEmpty)
                    Text(
                      'No dry-run steps yet.',
                      style: TextStyle(color: tokens.muted, fontSize: 11),
                    )
                  else
                    for (var i = 0; i < steps.length; i++)
                      _StepBlock(index: i + 1, step: steps[i]),
                  const SizedBox(height: NewUiTokens.spaceMd),
                  _Legend(),
                ],
              ),
            ),
            Divider(height: 1, color: tokens.hairline),
            Padding(
              padding: const EdgeInsets.all(NewUiTokens.spaceMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: applying
                        ? tokens.signal.withValues(alpha: 0.4)
                        : tokens.signal,
                    child: InkWell(
                      key: const Key('new_ui_fill_in_apply'),
                      onTap: applying ? null : onApply,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          applying ? 'Applying…' : 'Apply to build',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: tokens.panelRaised,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onSaveMissing != null) ...[
                    const SizedBox(height: NewUiTokens.spaceXs),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('new_ui_fill_in_save_missing'),
                        onTap: applying ? null : onSaveMissing,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            border: Border.all(color: tokens.hairlineStrong),
                          ),
                          child: Text(
                            'Save missing list',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: tokens.foreground,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (onUndo != null) ...[
                    const SizedBox(height: NewUiTokens.spaceXs),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('new_ui_fill_in_undo'),
                        onTap: applying ? null : onUndo,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            'Undo fill in',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: tokens.muted,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: NewUiTokens.spaceSm),
                  Text(
                    'Writes to the build draft only. Your Guardian and Bungie '
                    'inventory are unchanged until you choose Apply to character.',
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 9.5,
                      height: 1.25,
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.ok});

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: tokens.hairlineStrong),
      ),
      child: Text(
        ok ? '✓ $label' : '× $label',
        style: TextStyle(
          color: ok ? tokens.foreground : tokens.muted,
          fontSize: 10,
        ),
      ),
    );
  }
}

class _StepBlock extends StatelessWidget {
  const _StepBlock({required this.index, required this.step});

  final int index;
  final NewUiFillInDryRunStep step;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: NewUiTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$index. ${step.title}',
            style: TextStyle(
              color: tokens.foreground,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (step.why.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              step.why.trim(),
              style: TextStyle(color: tokens.muted, fontSize: 10.5),
            ),
          ],
          if (step.items.isNotEmpty) ...[
            const SizedBox(height: NewUiTokens.spaceXs),
            for (final item in step.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: _DryRunItemRow(item: item),
              ),
          ],
        ],
      ),
    );
  }
}

class _DryRunItemRow extends StatelessWidget {
  const _DryRunItemRow({required this.item});

  final NewUiFillInDryRunItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 14,
          child: Text(
            item.marker.symbol,
            style: TextStyle(
              color: tokens.signal,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.text,
                style: TextStyle(color: tokens.foreground, fontSize: 11),
              ),
              if (item.detail.trim().isNotEmpty)
                Text(
                  item.detail.trim(),
                  style: TextStyle(color: tokens.muted, fontSize: 10),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    const entries = <(NewUiFillInDryRunMarker, String)>[
      (NewUiFillInDryRunMarker.add, 'Adds'),
      (NewUiFillInDryRunMarker.change, 'Changes'),
      (NewUiFillInDryRunMarker.keep, 'Keeps'),
      (NewUiFillInDryRunMarker.skip, 'Skips'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Legend',
          style: TextStyle(
            color: tokens.muted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              '${e.$1.symbol} ${e.$2}',
              style: TextStyle(color: tokens.muted, fontSize: 10),
            ),
          ),
      ],
    );
  }
}