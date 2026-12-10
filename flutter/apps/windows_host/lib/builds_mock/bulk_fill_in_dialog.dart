import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:flutter/material.dart';

import '../fill_in/bulk_fill_in_engine.dart';
import 'builds_mock_controller.dart';
import 'builds_mock_models.dart';

/// Opens Bulk Fill In: dry-run → Confirm → progress (Cancel / Undo).
Future<void> showBulkFillInDialog({
  required BuildContext context,
  required BuildsMockController controller,
  required BulkFillInEngine engine,
  required List<String> frozenBuildIds,
  required bool filtered,
  Map<String, FillInSavedBuildPlan>? existingPlans,
  VoidCallback? onPlansChanged,
  Map<int, String> catalogSlotByHash = const {},
  Map<int, int> manifestBucketByHash = const {},
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return BulkFillInDialog(
        controller: controller,
        engine: engine,
        frozenBuildIds: frozenBuildIds,
        filtered: filtered,
        existingPlans: existingPlans,
        onPlansChanged: onPlansChanged,
        catalogSlotByHash: catalogSlotByHash,
        manifestBucketByHash: manifestBucketByHash,
      );
    },
  );
}

/// Bulk Fill In dialog (dry-run → confirm → progress).
class BulkFillInDialog extends StatefulWidget {
  const BulkFillInDialog({
    super.key,
    required this.controller,
    required this.engine,
    required this.frozenBuildIds,
    required this.filtered,
    this.existingPlans,
    this.onPlansChanged,
    this.catalogSlotByHash = const {},
    this.manifestBucketByHash = const {},
  });

  final BuildsMockController controller;
  final BulkFillInEngine engine;
  final List<String> frozenBuildIds;
  final bool filtered;
  final Map<String, FillInSavedBuildPlan>? existingPlans;
  final VoidCallback? onPlansChanged;
  final Map<int, String> catalogSlotByHash;
  final Map<int, int> manifestBucketByHash;

  @override
  State<BulkFillInDialog> createState() => _BulkFillInDialogState();
}

enum _BulkPhase { loading, dryRun, applying, done }

class _BulkFillInDialogState extends State<BulkFillInDialog> {
  _BulkPhase _phase = _BulkPhase.loading;
  String? _error;
  BulkFillInDryRun? _dryRun;
  String _rowFilter = 'all';
  final _cancel = BulkFillInCancelToken();
  var _completed = 0;
  var _applyTotal = 0;
  String? _progressDetail;
  BulkFillInApplySummary? _summary;
  var _hasUndo = false;

  @override
  void initState() {
    super.initState();
    _runDryRun();
  }

  MockBuild? _liveBuild(String buildId) {
    for (final b in widget.controller.fixture.builds) {
      if (b.id == buildId) return b;
    }
    return null;
  }

  /// Undo only when this Confirm's capture completed — not disk hasSnapshot alone.
  bool get _canUndoThisRun => widget.engine.captureSucceededThisRun;

  Future<void> _refreshUndoAvailability() async {
    if (!mounted) return;
    setState(() => _hasUndo = _canUndoThisRun);
  }

  Future<void> _runDryRun() async {
    setState(() {
      _phase = _BulkPhase.loading;
      _error = null;
    });
    try {
      final buildsById = <String, MockBuild>{
        for (final b in widget.controller.fixture.builds) b.id: b,
      };
      final dry = await widget.engine.dryRun(
        buildIds: widget.frozenBuildIds,
        buildsById: buildsById,
        filtered: widget.filtered,
        existingPlans: widget.existingPlans,
        dimByBuild: {
          for (final id in widget.frozenBuildIds)
            if (buildsById[id] != null)
              id: widget.controller.dimLoadoutFor(buildsById[id]!),
        },
        catalogSlotByHash: widget.catalogSlotByHash,
        manifestBucketByHash: widget.manifestBucketByHash,
      );
      if (!mounted) return;
      setState(() {
        _dryRun = dry;
        _phase = _BulkPhase.dryRun;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _phase = _BulkPhase.dryRun;
      });
    }
  }

  Future<void> _confirm() async {
    final dry = _dryRun;
    if (dry == null || dry.report.wouldFill == 0) return;
    setState(() {
      _phase = _BulkPhase.applying;
      _error = null;
      _completed = 0;
      _applyTotal = dry.report.wouldFill;
      _progressDetail = null;
      _summary = null;
      _hasUndo = false;
    });
    try {
      final summary = await widget.engine.apply(
        dryRun: dry,
        onBuildUpdated: widget.controller.replaceBuild,
        resolveLiveBuild: _liveBuild,
        cancel: _cancel,
        onProgress: ({
          required int completed,
          required int total,
          required String buildId,
          required BulkFillInOutcome outcome,
          String? detail,
        }) {
          if (!mounted) return;
          setState(() {
            _completed = completed;
            _applyTotal = total;
            _progressDetail = '$buildId · ${detail ?? outcome.name}';
          });
        },
      );
      widget.onPlansChanged?.call();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _hasUndo = _canUndoThisRun;
        _phase = _BulkPhase.done;
      });
    } catch (e) {
      widget.onPlansChanged?.call();
      if (!mounted) return;
      // S2: leave applying even when snapshot probes fail; Undo only if
      // this run's capture completed (never an older run's leftover file).
      final canUndo = _canUndoThisRun;
      setState(() {
        _error = '$e';
        _hasUndo = canUndo;
        _phase = _BulkPhase.done;
        _progressDetail = 'Apply failed — Close available'
            '${canUndo ? '; Undo bulk Fill In restores the pre-bulk snapshot.' : '.'}';
      });
    }
  }

  Future<void> _undo() async {
    try {
      await widget.engine.undo(
        onBuildRestored: widget.controller.replaceBuild,
        resolveLiveBuild: _liveBuild,
      );
      widget.onPlansChanged?.call();
      if (!mounted) return;
      setState(() {
        _error = null;
        _hasUndo = false;
        _summary = null;
        _progressDetail = 'Undo bulk Fill In restored the pre-bulk snapshot.';
      });
    } catch (e) {
      if (!mounted) return;
      await _refreshUndoAvailability();
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _phase = _BulkPhase.done;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = bulkFillInActionLabel(
      visibleCount: widget.frozenBuildIds.length,
      filtered: widget.filtered,
    );
    return AlertDialog(
      key: const Key('bulk_fill_in_dialog'),
      title: Text(label),
      content: SizedBox(
        width: 520,
        height: 420,
        child: _buildBody(context),
      ),
      actions: _buildActions(context),
    );
  }

  List<Widget> _buildActions(BuildContext context) {
    switch (_phase) {
      case _BulkPhase.loading:
        return [
          TextButton(
            key: const Key('bulk_fill_in_close'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ];
      case _BulkPhase.dryRun:
        final would = _dryRun?.report.wouldFill ?? 0;
        return [
          TextButton(
            key: const Key('bulk_fill_in_cancel'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('bulk_fill_in_confirm'),
            onPressed: would == 0 ? null : _confirm,
            child: Text('Confirm Fill In ($would)'),
          ),
        ];
      case _BulkPhase.applying:
        return [
          TextButton(
            key: const Key('bulk_fill_in_cancel_apply'),
            onPressed: _cancel.cancel,
            child: const Text('Cancel'),
          ),
        ];
      case _BulkPhase.done:
        return [
          if (_hasUndo)
            TextButton(
              key: const Key('bulk_fill_in_undo'),
              onPressed: _undo,
              child: const Text('Undo bulk Fill In'),
            ),
          TextButton(
            key: const Key('bulk_fill_in_close'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ];
    }
  }

  Widget _buildBody(BuildContext context) {
    if (_phase == _BulkPhase.loading) {
      return const Center(
        child: CircularProgressIndicator(key: Key('bulk_fill_in_loading')),
      );
    }
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_error!, key: const Key('bulk_fill_in_error')),
          if (_progressDetail != null) ...[
            const SizedBox(height: 12),
            Text(
              _progressDetail!,
              key: const Key('bulk_fill_in_progress_detail'),
            ),
          ],
        ],
      );
    }
    if (_phase == _BulkPhase.applying || _phase == _BulkPhase.done) {
      return _progressBody(context);
    }
    return _dryRunBody(context);
  }

  Widget _dryRunBody(BuildContext context) {
    final report = _dryRun?.report;
    if (report == null) {
      return const Text('No dry-run report.');
    }
    final rows = [
      for (final row in report.rows)
        if (_rowFilter == 'all' ||
            (_rowFilter == 'skipped' &&
                row.outcome == BulkFillInOutcome.skipped) ||
            (_rowFilter == 'would' &&
                row.outcome == BulkFillInOutcome.wouldFill))
          row,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.filtered
              ? 'Dry-run on the frozen filtered id list. Complete-fill only — '
                  'any empty slot left → skipped. Nothing written until Confirm.'
              : 'Dry-run on all visible builds. Complete-fill only. '
                  'Nothing written until Confirm.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            _statChip('Would fill', report.wouldFill),
            _statChip('Skipped', report.skipped),
            _statChip('Already filled', report.alreadyFilled),
            _statChip('In scope', report.scopeTotal),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              key: const Key('bulk_fill_in_filter_all'),
              label: const Text('All'),
              selected: _rowFilter == 'all',
              onSelected: (_) => setState(() => _rowFilter = 'all'),
            ),
            ChoiceChip(
              key: const Key('bulk_fill_in_filter_skipped'),
              label: const Text('Unfilled / skipped'),
              selected: _rowFilter == 'skipped',
              onSelected: (_) => setState(() => _rowFilter = 'skipped'),
            ),
            ChoiceChip(
              key: const Key('bulk_fill_in_filter_would'),
              label: const Text('Would fill'),
              selected: _rowFilter == 'would',
              onSelected: (_) => setState(() => _rowFilter = 'would'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            key: const Key('bulk_fill_in_rows'),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              return ListTile(
                dense: true,
                title: Text(row.name),
                subtitle: Text(
                  [
                    row.buildId,
                    row.outcome.name,
                    if (row.reason != null) row.reason!,
                  ].join(' · '),
                ),
              );
            },
          ),
        ),
        Text(
          'Confirm writes only the frozen ${report.scopeTotal} builds to the '
          'app store. Never calls Bungie. One Undo bulk Fill In restores the '
          'pre-bulk snapshot.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _progressBody(BuildContext context) {
    final total = _applyTotal == 0 ? 1 : _applyTotal;
    final value = _completed / total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _phase == _BulkPhase.applying
              ? 'Writing Fill In plans for the frozen scope. Cancel stops; '
                  'completed rows stay until Undo bulk Fill In.'
              : (_summary?.cancelled == true
                  ? 'Cancelled after ${_summary!.filled} fill(s). '
                      'Completed rows kept until Undo.'
                  : 'Done — ${_summary?.filled ?? 0} build(s) filled.'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Text(
          key: const Key('bulk_fill_in_progress_label'),
          'Applying · $_completed / $_applyTotal',
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          key: const Key('bulk_fill_in_progress_bar'),
          value: _phase == _BulkPhase.applying ? value : 1,
        ),
        const SizedBox(height: 12),
        if (_progressDetail != null)
          Text(
            _progressDetail!,
            key: const Key('bulk_fill_in_progress_detail'),
          ),
        const Spacer(),
        Text(
          'UI stays responsive. Cancel keeps already-applied builds; '
          'Undo bulk Fill In reverts the whole frozen run.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _statChip(String label, int value) {
    return Chip(
      label: Text('$value $label'),
    );
  }
}
