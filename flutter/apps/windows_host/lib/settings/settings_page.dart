import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../host_bootstrap.dart';
import '../new_ui/settings/new_ui_auto_backup_cleanup_page.dart';
import '../new_ui/settings/new_ui_settings_page.dart';
import '../new_ui/apply/character_backups_db_import.dart';
import 'bulk_fill_in_enabled_controller.dart';
import 'dim_csv_import_card.dart';
import 'dim_csv_import_controller.dart';
import 'inventory_sync_card.dart';
import 'inventory_sync_controller.dart';
import 'legacy_db_import_card.dart';
import 'legacy_db_import_controller.dart';
import 'new_ui_enabled_controller.dart';
import 'oauth_account_card.dart';
import 'open_file_path_picker.dart';
import 'warlock_matrix_path_card.dart';
import 'warlock_matrix_path_controller.dart';
import 'package:destiny2_db/destiny2_db.dart';

/// Settings: account (OAuth) + inventory sync + DIM CSV / legacy DB import +
/// Warlock matrix path + Bulk Fill In / New UI gates + manifest
/// (DART-019/023/025/048).
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.services,
    this.legacyImportController,
    this.dimArmorImportController,
    this.dimWeaponsImportController,
    this.warlockMatrixPathController,
    this.bulkFillInEnabledController,
    this.newUiEnabledController,
    this.onWarlockMatrixPathSaved,
    this.onBulkFillInEnabledChanged,
    this.onNewUiEnabledChanged,
    this.themeMode = ThemeMode.light,
    this.onThemeModeChanged,
    this.openFilePicker,
    this.isActive = true,
  });

  final AppServices services;

  /// Injectable open-file picker (tests). Defaults to [defaultOpenFilePathPicker].
  final OpenFilePathPicker? openFilePicker;

  /// Optional injectable importer controller (tests).
  final LegacyDbImportController? legacyImportController;

  /// Optional injectable DIM Armor CSV import controller (tests).
  final DimCsvImportController? dimArmorImportController;

  /// Optional injectable DIM Weapons CSV import controller (tests).
  final DimCsvImportController? dimWeaponsImportController;

  /// Optional injectable Warlock matrix path controller (tests).
  final WarlockMatrixPathController? warlockMatrixPathController;

  /// Optional injectable Bulk Fill In gate controller (tests).
  final BulkFillInEnabledController? bulkFillInEnabledController;

  /// Optional injectable New UI (preview) gate controller (tests).
  final NewUiEnabledController? newUiEnabledController;

  /// Invoked after a successful matrix path Save (null when cleared).
  final ValueChanged<String?>? onWarlockMatrixPathSaved;

  /// Invoked after the Bulk Fill In Settings toggle changes.
  final ValueChanged<bool>? onBulkFillInEnabledChanged;

  /// Invoked after the New UI (preview) Settings toggle changes.
  final ValueChanged<bool>? onNewUiEnabledChanged;

  /// Appearance preference (Cold Graphite dark / Paper Ledger light).
  final ThemeMode themeMode;

  /// When non-null, shows [FlapThemeModeTile] to cycle appearance.
  final ValueChanged<ThemeMode>? onThemeModeChanged;

  /// Defers manifest-status IO while this page is offstage in the host stack.
  final bool isActive;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  ManifestStatus? _status;
  Object? _error;
  bool _loading = true;
  bool _refreshing = false;
  Object? _refreshError;
  String? _refreshMessage;
  late final LegacyDbImportController _legacyImport;
  late final DimCsvImportController _dimArmorImport;
  late final DimCsvImportController _dimWeaponsImport;
  late final WarlockMatrixPathController _matrixPath;
  late final BulkFillInEnabledController _bulkFillIn;
  late final NewUiEnabledController _newUi;
  var _ownsLegacyImport = false;
  var _ownsDimArmorImport = false;
  var _ownsDimWeaponsImport = false;
  var _ownsMatrixPath = false;
  var _ownsBulkFillIn = false;
  var _ownsNewUi = false;
  var _activated = false;

  @override
  void initState() {
    super.initState();
    if (widget.legacyImportController != null) {
      _legacyImport = widget.legacyImportController!;
    } else {
      _legacyImport = LegacyDbImportController(
        storageRoot: widget.services.storageRoot,
      );
      _ownsLegacyImport = true;
    }
    if (widget.dimArmorImportController != null) {
      _dimArmorImport = widget.dimArmorImportController!;
    } else {
      _dimArmorImport = DimCsvImportController.armor(
        storageRoot: widget.services.storageRoot,
      );
      _ownsDimArmorImport = true;
    }
    if (widget.dimWeaponsImportController != null) {
      _dimWeaponsImport = widget.dimWeaponsImportController!;
    } else {
      _dimWeaponsImport = DimCsvImportController.weapons(
        storageRoot: widget.services.storageRoot,
      );
      _ownsDimWeaponsImport = true;
    }
    if (widget.warlockMatrixPathController != null) {
      _matrixPath = widget.warlockMatrixPathController!;
    } else {
      _matrixPath = WarlockMatrixPathController(
        storageRoot: widget.services.storageRoot,
      );
      _ownsMatrixPath = true;
    }
    if (widget.bulkFillInEnabledController != null) {
      _bulkFillIn = widget.bulkFillInEnabledController!;
    } else {
      _bulkFillIn = BulkFillInEnabledController(
        storageRoot: widget.services.storageRoot,
      );
      _ownsBulkFillIn = true;
    }
    if (widget.newUiEnabledController != null) {
      _newUi = widget.newUiEnabledController!;
    } else {
      _newUi = NewUiEnabledController(
        storageRoot: widget.services.storageRoot,
      );
      _ownsNewUi = true;
    }
    _bulkFillIn.addListener(_onGateChanged);
    _newUi.addListener(_onGateChanged);
    _matrixPath.addListener(_onGateChanged);
    _dimArmorImport.addListener(_onGateChanged);
    _dimWeaponsImport.addListener(_onGateChanged);
    _legacyImport.addListener(_onGateChanged);
    widget.services.inventorySync.addListener(_onGateChanged);
    if (widget.isActive) _activate();
  }

  void _activate() {
    if (_activated) return;
    _activated = true;
    _loadStatus();
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _activate();
    }
  }

  /// Rebuild after gate/sync/matrix changes without marking dirty mid-build
  /// (IndexedStack keeps Settings alive beside Catalog).
  void _onGateChanged() {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      setState(() {});
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    widget.services.inventorySync.removeListener(_onGateChanged);
    _legacyImport.removeListener(_onGateChanged);
    _dimWeaponsImport.removeListener(_onGateChanged);
    _dimArmorImport.removeListener(_onGateChanged);
    _matrixPath.removeListener(_onGateChanged);
    _bulkFillIn.removeListener(_onGateChanged);
    _newUi.removeListener(_onGateChanged);
    if (_ownsLegacyImport) {
      _legacyImport.dispose();
    }
    if (_ownsDimArmorImport) {
      _dimArmorImport.dispose();
    }
    if (_ownsDimWeaponsImport) {
      _dimWeaponsImport.dispose();
    }
    if (_ownsMatrixPath) {
      _matrixPath.dispose();
    }
    if (_ownsBulkFillIn) {
      _bulkFillIn.dispose();
    }
    if (_ownsNewUi) {
      _newUi.dispose();
    }
    super.dispose();
  }

  /// True when entity stores are missing or report zero entities (GAP-INV-06).
  static bool _isEntityCacheEmpty(ManifestStatus status) {
    final meta = status.entityCache;
    if (meta == null) return true;
    final total = meta.counts.values.fold<int>(0, (a, b) => a + b);
    return total == 0;
  }

  /// Partial rebuilds can omit stores (e.g. exotic-weapons) while weapons exist.
  static bool _isEntityCacheIncomplete(ManifestStatus status) {
    final meta = status.entityCache;
    if (meta == null) return true;
    if (_isEntityCacheEmpty(status)) return true;
    // Expected MVP stems — missing key or zero count means rebuild needed.
    const required = [
      'weapons',
      'exotic-weapons',
      'exotic-armor',
      'legendary-armor',
    ];
    for (final key in required) {
      final n = meta.counts[key] ?? 0;
      if (n <= 0) return true;
    }
    return false;
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await widget.services.manifestRefresh.status();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Download/partial update + rebuild entity stores (DART-018). Inventory sync
  /// alone cannot populate entity definitions (GAP-INV-06).
  Future<void> _refreshManifest() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _refreshError = null;
      _refreshMessage = null;
    });
    try {
      final status = await widget.services.manifestRefresh.refresh();
      if (!mounted) return;

      var message = 'Manifest refreshed.';
      if (widget.services.inventorySync.isSignedIn) {
        await widget.services.inventorySync.syncNow();
        if (!mounted) return;
        final syncError = widget.services.inventorySync.errorMessage;
        if (syncError != null &&
            widget.services.inventorySync.phase == InventorySyncPhase.error) {
          message =
              'Manifest refreshed. Inventory sync failed: $syncError';
        } else {
          final count = widget.services.inventorySync.itemCount;
          message = count == null
              ? 'Manifest refreshed. Inventory synced.'
              : 'Manifest refreshed. Inventory synced ($count items).';
        }
      }

      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
        _error = null;
        _refreshing = false;
        _refreshMessage = message;
      });

      // Warm OfflineCatalog for Catalog's next loadBase (tab select reloads too).
      try {
        await widget.services.offlineCatalog.loadBase(force: true);
      } catch (_) {
        // Non-fatal: Catalog retries on next visit / reloadToken.
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _refreshError = e;
        _refreshing = false;
      });
    }
  }

  OpenFilePathPicker get _pickFile =>
      widget.openFilePicker ?? defaultOpenFilePathPicker;

  /// Same browse + Save path as [WarlockMatrixPathCard].
  Future<void> _changeMatrixFile() async {
    final path = await _pickFile(
      extensions: const <String>['json'],
      label: 'JSON',
    );
    if (path == null || !mounted) return;
    _matrixPath.setPathField(path);
    await _matrixPath.save(onSaved: widget.onWarlockMatrixPathSaved);
  }

  /// Same browse + Import path as [DimCsvImportCard] (armor).
  Future<void> _importDimArmorCsv() async {
    final path = await _pickFile(
      extensions: const <String>['csv'],
      label: 'CSV',
    );
    if (path == null || !mounted) return;
    _dimArmorImport.setSourcePath(path);
    await _dimArmorImport.importFromPath();
  }

  /// Same browse + Import path as [DimCsvImportCard] (weapons).
  Future<void> _importDimWeaponsCsv() async {
    final path = await _pickFile(
      extensions: const <String>['csv'],
      label: 'CSV',
    );
    if (path == null || !mounted) return;
    _dimWeaponsImport.setSourcePath(path);
    await _dimWeaponsImport.importFromPath();
  }

  /// Same browse + dry-run/apply entry as [LegacyDbImportCard] (path fill).
  Future<void> _importLegacyDb() async {
    final path = await _pickFile(
      extensions: const <String>['db'],
      label: 'SQLite DB',
    );
    if (path == null || !mounted) return;
    _legacyImport.setSourcePath(path);
    await _legacyImport.dryRun();
  }

  @override
  Widget build(BuildContext context) {
    if (_newUi.enabled) {
      final sync = widget.services.inventorySync;
      return NewUiSettingsPage(
        session: widget.services.oauthSession,
        inventorySignedIn: sync.isSignedIn,
        inventoryLastSyncLabel: formatLastSyncLabel(
          lastFullSyncAt: sync.lastFullSyncAt,
        ),
        inventorySyncing: sync.isSyncing,
        onSyncInventory: () {
          sync.syncNow();
        },
        matrixPathLabel: _matrixPath.pathField,
        matrixStatus: _matrixPath.displayStatus,
        onChangeMatrixFile: () {
          _changeMatrixFile();
        },
        dimArmorStatus: _dimArmorImport.displayStatus,
        dimWeaponsStatus: _dimWeaponsImport.displayStatus,
        onImportDimArmorCsv: () {
          _importDimArmorCsv();
        },
        onImportDimWeaponsCsv: () {
          _importDimWeaponsCsv();
        },
        onImportLegacyDb: () {
          _importLegacyDb();
        },
        legacyImport: _legacyImport,
        onApplyLegacyDb: () {
          _legacyImport.apply();
        },
        bulkFillIn: _bulkFillIn,
        newUi: _newUi,
        onBulkFillInChanged: (value) {
          widget.onBulkFillInEnabledChanged?.call(value);
        },
        onNewUiChanged: (value) {
          widget.onNewUiEnabledChanged?.call(value);
        },
        themeMode: widget.themeMode,
        onThemeModeChanged: widget.onThemeModeChanged ?? (_) {},
        manifestStatus: _status,
        manifestLoading: _loading,
        manifestRefreshing: _refreshing,
        manifestError: _refreshError ?? _error,
        manifestMessage: _refreshMessage,
        onRefreshManifest: _refreshManifest,
        onOpenAutoBackupCleanup: () {
          _openAutoBackupCleanup();
        },
        autoBackupAttentionMessage: _autoBackupAttention,
        autoBackupBannerEnabled: _autoBackupBannerEnabled,
        onAutoBackupBannerEnabledChanged: (value) {
          _setAutoBackupBannerEnabled(value);
        },
      );
    }
    return _buildLegacySettings(context);
  }

  String? _autoBackupAttention;
  bool _autoBackupBannerEnabled = true;
  var _autoBackupMetaLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_autoBackupMetaLoaded && _newUi.enabled) {
      _autoBackupMetaLoaded = true;
      _loadAutoBackupSettingsMeta();
    }
  }

  Future<void> _loadAutoBackupSettingsMeta() async {
    final db = widget.services.db;
    final attention = await getCharacterBackupsImportAttention(db);
    final bannerOn = await isAutoBackupCleanupBannerEnabled(db);
    if (!mounted) return;
    setState(() {
      _autoBackupAttention = attention;
      _autoBackupBannerEnabled = bannerOn;
    });
  }

  Future<void> _setAutoBackupBannerEnabled(bool value) async {
    await setAutoBackupCleanupBannerEnabled(widget.services.db, value);
    if (!mounted) return;
    setState(() => _autoBackupBannerEnabled = value);
  }

  Future<void> _openAutoBackupCleanup() async {
    final db = widget.services.db;
    final userId = await resolveAutoBackupUserId(db);
    final attention = await getCharacterBackupsImportAttention(db);
    final bannerOn = await isAutoBackupCleanupBannerEnabled(db);
    if (!mounted) return;
    setState(() {
      _autoBackupAttention = attention;
      _autoBackupBannerEnabled = bannerOn;
    });
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NewUiAutoBackupCleanupPage(
          db: db,
          userId: userId,
          attentionMessage: attention,
          bannerEnabled: bannerOn,
          onBannerEnabledChanged: (v) {
            if (mounted) setState(() => _autoBackupBannerEnabled = v);
          },
        ),
      ),
    );
    if (!mounted) return;
    final refreshed = await getCharacterBackupsImportAttention(db);
    final bannerAfter = await isAutoBackupCleanupBannerEnabled(db);
    if (!mounted) return;
    setState(() {
      _autoBackupAttention = refreshed;
      _autoBackupBannerEnabled = bannerAfter;
    });
  }

  Widget _buildLegacySettings(BuildContext context) {
    final busy = _loading || _refreshing;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.onThemeModeChanged != null) ...[
            Text(
              'Appearance',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Card(
              child: FlapThemeModeTile(
                mode: widget.themeMode,
                onChanged: widget.onThemeModeChanged!,
              ),
            ),
            const SizedBox(height: 24),
          ],
          Text(
            'Account',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          OAuthAccountCard(
            key: const Key('settings_oauth_card'),
            session: widget.services.oauthSession,
          ),
          const SizedBox(height: 24),
          Text(
            'Inventory',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          InventorySyncCard(
            key: const Key('settings_inventory_sync_card'),
            controller: widget.services.inventorySync,
            session: widget.services.oauthSession,
          ),
          const SizedBox(height: 24),
          Text(
            'Warlock matrix',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          WarlockMatrixPathCard(
            key: const Key('settings_warlock_matrix_path_card'),
            controller: _matrixPath,
            onSaved: widget.onWarlockMatrixPathSaved,
          ),
          const SizedBox(height: 24),
          Text(
            'Builds',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('settings_bulk_fill_in_toggle'),
                  title: const Text('Bulk Fill In'),
                  subtitle: const Text(
                    'Show AppBar action on Builds · no Settings entry button',
                  ),
                  value: _bulkFillIn.enabled,
                  onChanged: _bulkFillIn.loading
                      ? null
                      : (value) async {
                          await _bulkFillIn.setEnabled(value);
                          widget.onBulkFillInEnabledChanged?.call(value);
                        },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  key: const Key('settings_new_ui_toggle'),
                  title: const Text('New UI (preview)'),
                  subtitle: const Text(
                    'Restyled shell · default off · restart keeps preference',
                  ),
                  value: _newUi.enabled,
                  onChanged: _newUi.loading
                      ? null
                      : (value) async {
                          await _newUi.setEnabled(value);
                          widget.onNewUiEnabledChanged?.call(value);
                        },
                ),
              ],
            ),
          ),
          if (_bulkFillIn.error != null) ...[
            const SizedBox(height: 8),
            Text(
              _bulkFillIn.error!,
              key: const Key('settings_bulk_fill_in_error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_newUi.error != null) ...[
            const SizedBox(height: 8),
            Text(
              _newUi.error!,
              key: const Key('settings_new_ui_error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Data migration',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          LegacyDbImportCard(
            key: const Key('settings_legacy_db_import_card'),
            controller: _legacyImport,
          ),
          const SizedBox(height: 12),
          DimCsvImportCard(
            key: const Key('settings_dim_armor_csv_import_card'),
            controller: _dimArmorImport,
          ),
          const SizedBox(height: 12),
          DimCsvImportCard(
            key: const Key('settings_dim_weapons_csv_import_card'),
            controller: _dimWeaponsImport,
          ),
          const SizedBox(height: 24),
          Text(
            'Manifest status',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Bungie manifest tables and derived entity stores. Required for '
            'catalog, Owned joins, and composition. Inventory sync alone does '
            'not build entity definitions — use Refresh manifest (needs '
            'BUNGIE_API_KEY). When signed in, refresh also syncs inventory.',
            key: const Key('manifest_section_help'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Local SQLite: ${widget.services.storageRoot.appDbPath}',
            key: const Key('db_path'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(key: Key('status_loading')),
              ),
            )
          else if (_error != null)
            Card(
              key: const Key('status_error'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Failed to load manifest status: $_error',
                  key: const Key('status_error_text'),
                ),
              ),
            )
          else if (_status != null) ...[
            if (_isEntityCacheEmpty(_status!)) ...[
              Card(
                key: const Key('entity_cache_empty_warning'),
                color: Theme.of(context).colorScheme.tertiaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Entity cache is empty or missing. Catalog Owned joins '
                    'inventory counts onto entity definitions — empty Owned is '
                    'not solely an inventory sync problem. Use Refresh manifest '
                    'below so entity stores are built (GAP-INV-06).',
                    key: const Key('entity_cache_empty_warning_text'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ] else if (_isEntityCacheIncomplete(_status!)) ...[
              Card(
                key: const Key('entity_cache_incomplete_warning'),
                color: Theme.of(context).colorScheme.tertiaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Entity cache is incomplete (e.g. missing exotic-weapons or '
                    'legendary-armor). Catalog Weapons will show legendaries only. '
                    'Use Refresh manifest below to rebuild all MVP stores.',
                    key: const Key('entity_cache_incomplete_warning_text'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _ManifestStatusCard(status: _status!),
          ],
          if (_refreshing) ...[
            const SizedBox(height: 12),
            Row(
              key: const Key('manifest_refresh_progress'),
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Downloading manifest and rebuilding entity stores… '
                    'this can take a few minutes',
                    key: const Key('manifest_refresh_progress_text'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          if (_refreshError != null) ...[
            const SizedBox(height: 12),
            Card(
              key: const Key('manifest_refresh_error'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Manifest refresh failed: $_refreshError',
                  key: const Key('manifest_refresh_error_text'),
                ),
              ),
            ),
          ],
          if (_refreshMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _refreshMessage!,
              key: const Key('manifest_refresh_message'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('refresh_manifest'),
                onPressed: busy ? null : _refreshManifest,
                icon: const Icon(Icons.cloud_download),
                label: Text(_refreshing ? 'Refreshing…' : 'Refresh manifest'),
              ),
              OutlinedButton.icon(
                key: const Key('reload_status'),
                onPressed: busy ? null : _loadStatus,
                icon: const Icon(Icons.refresh),
                label: const Text('Reload status'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ManifestStatusCard extends StatelessWidget {
  const _ManifestStatusCard({required this.status});

  final ManifestStatus status;

  @override
  Widget build(BuildContext context) {
    final cached = status.cachedVersion ?? 'none';
    final remote = status.remoteVersion ?? 'unknown';
    final readiness = manifestReadiness(
      hasEntityCache: status.entityCache != null,
      isStale: status.isStale,
    );
    final readyLabel = manifestReadinessLabel(readiness);
    final entitySummary = _entitySummary(status);
    final counts = status.entityCache?.counts ?? const <String, int>{};

    return Card(
      key: const Key('manifest_status_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(
                  key: const Key('manifest_readiness_badge'),
                  label: Text(readyLabel),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: readiness == ManifestReadiness.ready
                      ? Theme.of(context).colorScheme.primaryContainer
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
              ],
            ),
            const SizedBox(height: 8),
            _row('Cached version', cached, 'cached_version'),
            _row('Remote version', remote, 'remote_version'),
            _row(
              'Status',
              status.isStale ? 'stale' : 'up to date',
              'stale_status',
            ),
            _row('Entity cache', entitySummary, 'entity_cache'),

            if (counts.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                key: const Key('manifest_entity_count_chips'),
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final e in counts.entries)
                    Chip(
                      key: Key('manifest_entity_chip_${e.key}'),
                      visualDensity: VisualDensity.compact,
                      label: Text('${e.key}: ${e.value}'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _entitySummary(ManifestStatus status) {
    final meta = status.entityCache;
    if (meta == null) return 'none';
    final total = meta.counts.values.fold<int>(0, (a, b) => a + b);
    return '${meta.manifestVersion} · $total entities · built ${meta.builtAt}';
  }

  Widget _row(String label, String value, String keyName) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(value, key: Key(keyName)),
          ),
        ],
      ),
    );
  }
}
