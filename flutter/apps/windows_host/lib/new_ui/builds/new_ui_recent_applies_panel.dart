import 'package:flutter/material.dart';

import '../apply/apply_log_store.dart';
import '../theme/new_ui_tokens.dart';

/// "Recent applies" list for the new-UI Builds browse pane.
///
/// Collapsed by default (in-memory only; resets on page open). Header toggles
/// expansion; empty / error / entry rows render only when expanded.
class NewUiRecentAppliesPanel extends StatefulWidget {
  const NewUiRecentAppliesPanel({
    super.key,
    required this.entries,
    this.loadError = false,
    this.onOpenBuild,
  });

  final List<ApplyLogEntry> entries;
  final bool loadError;
  final void Function(String buildId)? onOpenBuild;

  @override
  State<NewUiRecentAppliesPanel> createState() =>
      _NewUiRecentAppliesPanelState();
}

class _NewUiRecentAppliesPanelState extends State<NewUiRecentAppliesPanel> {
  bool _expanded = false;

  void _toggleExpanded() {
    setState(() => _expanded = !_expanded);
  }

  String get _headerTitle => 'Recent applies (${widget.entries.length})';

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Padding(
      key: const Key('new_ui_recent_applies'),
      padding: const EdgeInsets.fromLTRB(
        NewUiTokens.spaceMd,
        NewUiTokens.spaceSm,
        NewUiTokens.spaceMd,
        0,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.panelRaised,
          border: Border.all(color: tokens.hairlineStrong),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            NewUiTokens.spaceMd,
            NewUiTokens.spaceSm,
            NewUiTokens.spaceMd,
            _expanded ? NewUiTokens.spaceMd : NewUiTokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _CollapseHeader(
                title: _headerTitle,
                expanded: _expanded,
                onToggle: _toggleExpanded,
              ),
              if (_expanded) ...[
                const SizedBox(height: NewUiTokens.spaceSm),
                if (widget.loadError)
                  Text(
                    'Could not read apply log',
                    key: const Key('new_ui_recent_applies_error'),
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  )
                else if (widget.entries.isEmpty)
                  Text(
                    'No applies yet',
                    key: const Key('new_ui_recent_applies_empty'),
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 148),
                    child: ListView.separated(
                      key: const Key('new_ui_recent_applies_list'),
                      shrinkWrap: true,
                      itemCount: widget.entries.length,
                      separatorBuilder: (_, __) => SizedBox(
                        height: 1,
                        child: ColoredBox(color: tokens.hairline),
                      ),
                      itemBuilder: (context, index) {
                        final entry = widget.entries[index];
                        return _ApplyLogRow(
                          entry: entry,
                          onOpenBuild: widget.onOpenBuild,
                        );
                      },
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CollapseHeader extends StatefulWidget {
  const _CollapseHeader({
    required this.title,
    required this.expanded,
    required this.onToggle,
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  State<_CollapseHeader> createState() => _CollapseHeaderState();
}

class _CollapseHeaderState extends State<_CollapseHeader> {
  bool _showFocusRing = false;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Semantics(
      button: true,
      expanded: widget.expanded,
      label: widget.title,
      child: FocusableActionDetector(
        onShowFocusHighlight: (show) {
          if (show == _showFocusRing) return;
          setState(() => _showFocusRing = show);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onToggle();
              return null;
            },
          ),
        },
        mouseCursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const Key('new_ui_recent_applies_header'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onToggle,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: _showFocusRing
                  ? tokens.signal.withValues(alpha: 0.12)
                  : null,
              border: Border.all(
                color: _showFocusRing ? tokens.signal : Colors.transparent,
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: NewUiTokens.spaceXs,
                horizontal: 2,
              ),
              child: Row(
                children: [
                  Icon(
                    widget.expanded ? Icons.expand_more : Icons.chevron_right,
                    key: Key(
                      widget.expanded
                          ? 'new_ui_recent_applies_chevron_expanded'
                          : 'new_ui_recent_applies_chevron_collapsed',
                    ),
                    size: 16,
                    color: tokens.muted,
                  ),
                  const SizedBox(width: NewUiTokens.spaceXs),
                  Expanded(
                    child: Text(
                      widget.title,
                      key: const Key('new_ui_recent_applies_title'),
                      style: TextStyle(
                        color: tokens.foreground,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApplyLogRow extends StatelessWidget {
  const _ApplyLogRow({
    required this.entry,
    this.onOpenBuild,
  });

  final ApplyLogEntry entry;
  final void Function(String buildId)? onOpenBuild;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final timeLabel = formatApplyLogTimestampLocal(entry.timestamp);
    final canOpen = onOpenBuild != null;
    return Padding(
      key: Key('new_ui_recent_applies_row_${entry.buildId}_$timeLabel'),
      padding: const EdgeInsets.symmetric(vertical: NewUiTokens.spaceXs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  key: Key('new_ui_recent_applies_build_${entry.buildId}'),
                  onTap: canOpen ? () => onOpenBuild!(entry.buildId) : null,
                  child: Text(
                    entry.buildName,
                    style: TextStyle(
                      color: canOpen ? tokens.signal : tokens.foreground,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      decoration:
                          canOpen ? TextDecoration.underline : null,
                      decorationColor: tokens.signal,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$timeLabel · ${entry.characterLabel}',
                  style: TextStyle(
                    color: tokens.muted,
                    fontSize: 10.5,
                    height: 1.25,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.equips} equips · ${entry.moves} moves · '
                  '${entry.backupOutcome}',
                  style: TextStyle(
                    color: tokens.muted,
                    fontSize: 10.5,
                    height: 1.25,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: NewUiTokens.spaceSm),
          _ResultBadge(result: entry.result),
        ],
      ),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  const _ResultBadge({required this.result});

  final String result;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final (Color fg, String label) = switch (result) {
      kApplyLogResultSucceeded => (const Color(0xFF2EE6A6), 'Succeeded'),
      kApplyLogResultPartlySucceeded => (
          const Color(0xFFF5C542),
          'Partly succeeded',
        ),
      kApplyLogResultFailed => (const Color(0xFFE57373), 'Failed'),
      _ => (tokens.muted, result.isEmpty ? 'Unknown' : result),
    };
    return Container(
      key: Key(
        'new_ui_recent_applies_result_${result.toLowerCase().replaceAll(' ', '_')}',
      ),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: fg.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
    );
  }
}
