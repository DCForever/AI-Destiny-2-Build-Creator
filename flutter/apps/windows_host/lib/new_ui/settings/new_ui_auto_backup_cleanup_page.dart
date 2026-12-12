import 'package:destiny2_db/destiny2_db.dart';
import 'package:flutter/material.dart';

import '../theme/new_ui_button_style.dart';
import '../theme/new_ui_tokens.dart';
import 'new_ui_account_panel.dart';

/// One row in the auto-backup cleanup list.
class AutoBackupCleanupRow {
  const AutoBackupCleanupRow({
    required this.buildId,
    required this.name,
    required this.createdAt,
    required this.untouched,
  });

  final String buildId;
  final String name;
  final String createdAt;
  final bool untouched;
}

/// Settings / Builds screen: list auto-backups, select untouched only, delete.
class NewUiAutoBackupCleanupPage extends StatefulWidget {
  const NewUiAutoBackupCleanupPage({
    super.key,
    required this.db,
    required this.userId,
    this.attentionMessage,
    this.bannerEnabled = true,
    this.onBannerEnabledChanged,
    this.onDeleted,
    this.onBack,
    this.rowsForTest,
  });

  final AppDatabase db;
  final int userId;
  final String? attentionMessage;
  final bool bannerEnabled;
  final ValueChanged<bool>? onBannerEnabledChanged;
  final VoidCallback? onDeleted;
  final VoidCallback? onBack;

  /// Test inject: skip Drift list load.
  final List<AutoBackupCleanupRow>? rowsForTest;

  @override
  State<NewUiAutoBackupCleanupPage> createState() =>
      _NewUiAutoBackupCleanupPageState();
}

class _NewUiAutoBackupCleanupPageState
    extends State<NewUiAutoBackupCleanupPage> {
  final Set<String> _selected = {};
  var _busy = false;
  var _loading = true;
  late bool _bannerEnabled;
  List<AutoBackupCleanupRow> _rows = const [];

  @override
  void initState() {
    super.initState();
    _bannerEnabled = widget.bannerEnabled;
    _load();
  }

  Future<void> _load() async {
    final injected = widget.rowsForTest;
    if (injected != null) {
      setState(() {
        _rows = List<AutoBackupCleanupRow>.from(injected);
        _loading = false;
      });
      return;
    }
    try {
      final listed = await listAutoBackupBuilds(widget.db, widget.userId);
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final row in listed)
            AutoBackupCleanupRow(
              buildId: row.build.id,
              name: row.build.name,
              createdAt: row.build.backupCreatedAt ?? row.build.createdAt,
              untouched: row.untouched,
            ),
        ];
        _loading = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Auto-backup cleanup load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _setBannerEnabled(bool value) async {
    try {
      await setAutoBackupCleanupBannerEnabled(widget.db, value);
      if (!mounted) return;
      setState(() => _bannerEnabled = value);
      widget.onBannerEnabledChanged?.call(value);
    } catch (error, stackTrace) {
      debugPrint('Auto-backup cleanup banner update failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _confirmDelete() async {
    final ids = _selected
        .where((id) => _rows.any((r) => r.buildId == id && r.untouched))
        .toSet();
    if (ids.isEmpty || _busy) return;
    final tokens = NewUiTokens.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('new_ui_auto_backup_cleanup_confirm'),
        backgroundColor: tokens.panelRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
          side: BorderSide(color: tokens.hairlineStrong),
        ),
        title: Text(
          'Delete untouched auto-backups?',
          style: TextStyle(
            color: tokens.foreground,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Deletes ${ids.length} untouched auto-backup '
          '${ids.length == 1 ? 'build' : 'builds'} from the local library. '
          'This does not touch inventory, Bungie, or character_backups.json.',
          style: TextStyle(color: tokens.muted, fontSize: 12.5, height: 1.35),
        ),
        actions: [
          TextButton(
            key: const Key('new_ui_auto_backup_cleanup_confirm_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: newUiButtonLabelStyle(ctx, color: tokens.muted),
            ),
          ),
          FilledButton(
            key: const Key('new_ui_auto_backup_cleanup_confirm_delete'),
            onPressed: () => Navigator.of(ctx).pop(true),
            style: newUiFilledButtonStyle(
              ctx,
              background: tokens.signal,
              foreground: tokens.panel,
            ),
            child: Text(
              'Delete',
              style: newUiButtonLabelStyle(ctx, color: tokens.panel),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final deleted = await deleteUntouchedAutoBackups(
        widget.db,
        widget.userId,
        ids,
      );
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final r in _rows)
            if (!deleted.contains(r.buildId)) r,
        ];
        _selected.removeAll(deleted);
        _busy = false;
      });
      if (deleted.isNotEmpty) widget.onDeleted?.call();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final attention = (widget.attentionMessage ?? '').trim();
    final selectable = _rows.where((r) => r.untouched).length;
    final selectedCount = _selected.length;

    return Material(
      key: const Key('new_ui_auto_backup_cleanup_page'),
      color: tokens.panel,
      child: ListView(
        padding: const EdgeInsets.all(NewUiTokens.spaceLg),
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('new_ui_auto_backup_cleanup_back'),
                onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.arrow_back, color: tokens.foreground),
              ),
              Expanded(
                child: Text(
                  'Clean up auto-backed-up builds',
                  style: TextStyle(
                    color: tokens.foreground,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: NewUiTokens.spaceXs),
          Text(
            'Only untouched auto-backups can be selected. Touched or promoted '
            'builds stay in your library.',
            style: TextStyle(color: tokens.muted, fontSize: 12.5),
          ),
          if (attention.isNotEmpty) ...[
            const SizedBox(height: NewUiTokens.spaceMd),
            NewUiSettingsCard(
              key: const Key('new_ui_auto_backup_attention'),
              title: 'ATTENTION',
              trailing: const NewUiSettingsStatusBadge(
                label: 'Needs attention',
                warn: true,
              ),
              child: Text(
                'Auto-backups need attention: $attention',
                style: TextStyle(
                  color: tokens.foreground,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ),
          ],
          const SizedBox(height: NewUiTokens.spaceMd),
          NewUiSettingsCard(
            key: const Key('new_ui_auto_backup_banner_toggle_card'),
            title: 'WEEKLY BANNER',
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Remind me about untouched auto-backups (at most once per 7 days).',
                    style: TextStyle(color: tokens.muted, fontSize: 12.5),
                  ),
                ),
                Switch.adaptive(
                  key: const Key('settings_auto_backup_banner_toggle'),
                  value: _bannerEnabled,
                  onChanged: _busy ? null : _setBannerEnabled,
                ),
              ],
            ),
          ),
          const SizedBox(height: NewUiTokens.spaceMd),
          NewUiSettingsCard(
            title: 'AUTO-BACKUPS',
            trailing: Text(
              _loading
                  ? 'Loading…'
                  : '$selectable selectable · ${_rows.length} total',
              style: TextStyle(color: tokens.muted, fontSize: 11),
            ),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : _rows.isEmpty
                    ? Text(
                        'No auto-backed-up builds in the library.',
                        key: const Key('new_ui_auto_backup_cleanup_empty'),
                        style: TextStyle(color: tokens.muted, fontSize: 12.5),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < _rows.length; i++) ...[
                            if (i > 0)
                              Divider(height: 1, color: tokens.hairline),
                            _CleanupRowTile(
                              row: _rows[i],
                              selected: _selected.contains(_rows[i].buildId),
                              onChanged: _rows[i].untouched
                                  ? (v) {
                                      setState(() {
                                        if (v == true) {
                                          _selected.add(_rows[i].buildId);
                                        } else {
                                          _selected.remove(_rows[i].buildId);
                                        }
                                      });
                                    }
                                  : null,
                            ),
                          ],
                        ],
                      ),
          ),
          const SizedBox(height: NewUiTokens.spaceMd),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: const Key('new_ui_auto_backup_cleanup_delete'),
              onPressed: selectedCount > 0 && !_busy ? _confirmDelete : null,
              style: newUiFilledButtonStyle(
                context,
                background: tokens.signal,
                foreground: tokens.panel,
                disabledBackground: tokens.hairlineStrong,
              ),
              child: Text(
                selectedCount == 0
                    ? 'Delete selected'
                    : 'Delete selected ($selectedCount)',
                style: newUiButtonLabelStyle(
                  context,
                  color: selectedCount > 0 ? tokens.panel : tokens.muted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CleanupRowTile extends StatelessWidget {
  const _CleanupRowTile({
    required this.row,
    required this.selected,
    required this.onChanged,
  });

  final AutoBackupCleanupRow row;
  final bool selected;
  final ValueChanged<bool?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return CheckboxListTile(
      key: Key('new_ui_auto_backup_cleanup_row_${row.buildId}'),
      value: selected,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        row.name,
        style: TextStyle(
          color: tokens.foreground,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        [
          if (row.createdAt.trim().isNotEmpty) row.createdAt.trim(),
          row.untouched ? 'Untouched' : 'Edited — not selectable',
        ].join(' · '),
        style: TextStyle(color: tokens.muted, fontSize: 11.5),
      ),
    );
  }
}
