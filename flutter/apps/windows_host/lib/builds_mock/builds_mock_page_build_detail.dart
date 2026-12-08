part of 'builds_mock_page.dart';

extension _BuildsMockBuildDetail on _BuildsMockPageState {
  Widget _buildBuildDetail(BuildContext context) {
    final build = _controller.selected;
    if (build == null) {
      return const Center(
        child: Text(
          'Select a build',
          key: Key('builds_mock_detail_empty'),
        ),
      );
    }
    final binding = _controller.dimBindingFor(build);
    final loadout = binding.loadout;
    final displayBuild = _enrichmentCache.enrich(build, loadout);
    final dupes = buildsMockDerivedNameDuplicateIndices(
      builds: _controller.visibleBuilds,
      enrich: (b) => _enrichmentCache.enrich(b, _controller.dimLoadoutFor(b)),
      loadoutFor: _controller.dimLoadoutFor,
    );
    final derived = deriveBuildsMockName(
      build: displayBuild,
      loadout: loadout,
      duplicateIndexWithinClass: dupes[build.id] ?? 1,
    );
    final icons = _segmentIcons(build: displayBuild, loadout: loadout);
    final plan = _savedFillInPlans[build.id];
    final plugs = splitSubclassPlugs(loadout?.subclassPlugs ?? const []);
    final placed = placeDimMods(
      mods: loadout?.mods ?? const [],
      build: displayBuild,
      slotCategoryByModHash: _modSlotCategoryByHash,
    );
    final statsResolution = resolveBuildsMockStats(
      build: displayBuild,
      armorItems: _optimize.armorItems,
      fillInPlan: plan,
    );
    final displayWithStats = statsResolution.isAvailable
        ? displayBuild.copyWith(stats: statsResolution.stats)
        : displayBuild;
    final palette = FlapPalette.of(context);
    final applyProgress = _applyProgressByBuild[build.id];
    // Prefer DIM artifact perk names; fall back to mock artifact.perks.
    final perkNames = (loadout?.artifactPerks.isNotEmpty ?? false)
        ? [
            for (final p in loadout!.artifactPerks)
              if (p.name.trim().isNotEmpty) p.name.trim(),
          ]
        : artifactPerksFromBuild(displayBuild);

    final optimizeEnabled = buildsOptimizeEnabled(_optimize);
    final optimizeDisabledReason = buildsOptimizeDisabledReason(_optimize);

    final armorModNames = <String>[
      for (final mods in placed.bySlot.values)
        for (final m in mods)
          if (m.trim().isNotEmpty) m.trim(),
    ];

    if (widget.newUiEnabled) {
      return NewUiBuildDetailPage(
        build: displayWithStats,
        derivedName: derived,
        fillInPlan: plan,
        armorItems: _optimize.armorItems,
        setBonusKeyByItemHash: _optimize.setBonusKeyByItemHash,
        setBonusDescriptionsBySetAndPieces:
            _setBonusDescriptionsBySetAndPieces,
        setBonusPerkNamesByLowerKey: _setBonusPerkNamesByLowerKey,
        computeFillInPreview: () => _computeFillInPreviewDiffs(build),
        readinessRows: _controller.readiness,
        statTargets: _newUiStatTargets(),
        statsUnavailableReason: statsResolution.unavailableReason,
        subclassAbilities: plugs.abilities,
        subclassAspects: plugs.aspects,
        subclassFragments: plugs.fragments,
        gapReport: widget.gapReportsByBuildId?[build.id],
        optimizeController: _optimize,
        applying: _applyingBuildId == build.id,
        applyEnabled: _isApplyButtonEnabled,
        applyTargetLabel: _applyTargetLabel == null
            ? null
            : 'Applies to: $_applyTargetLabel',
        applyDisabledReason: _applyDisabledReason,
        applyError: _applyErrorByBuild[build.id],
        applyProgress: applyProgress == null
            ? null
            : _ApplyProgressPanel(
                buildId: build.id,
                progress: applyProgress,
              ),
        optimizeDisabledReason:
            !optimizeEnabled ? optimizeDisabledReason : null,
        fillInEnabled: !_optimize.running && !_optimize.applying,
        optimizeEnabled:
            optimizeEnabled && !_optimize.running && !_optimize.applying,
        onFillInApply: () => _applyFillInFromDrawer(build),
        onFillInSaveMissing: () => _saveFillInMissingList(build),
        onFillInUndo: _optimize.canUndo
            ? () => _undoFillInOptimize(build)
            : null,
        onOptimize: () => _runOptimizePanel(context, build),
        onApply: () => _applyToCharacter(build),
        onUseOptimizeResult: (index) =>
            _useOptimizeResult(context, build, index),
        onCancelOptimize: () => _optimize.closePanel(),
        artifactPerks: perkNames,
        armorMods: armorModNames,
        weaponRecommendations:
            _newUiWeaponRecommendations(_optimize.weaponRecommendations),
        onFindInCatalog: widget.onOpenCatalog,
      );
    }

    return Column(
      key: const Key('builds_mock_build_detail'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
          child: Row(
            children: [
              TextButton.icon(
                key: const Key('builds_mock_detail_back'),
                onPressed: () {
                  _detailTab = 'detail';
                  _optimize.closePanel();
                  _controller.closeBuildDetail();
                },
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BuildsMockDerivedTitle(
                  name: derived,
                  iconSize: 19,
                  fontSize: 14,
                  superIconPath: icons.superIconPath,
                  exoticArmorIconPath: icons.exoticArmorIconPath,
                  exoticWeaponIconPath: icons.exoticWeaponIconPath,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: SegmentedButton<String>(
            key: const Key('builds_mock_optimize_tabs'),
            segments: [
              const ButtonSegment(value: 'detail', label: Text('Detail')),
              const ButtonSegment(
                value: 'pool',
                label: Text('Armor pool'),
              ),
              if (kBuildsShowReoptimizeTab)
                const ButtonSegment(
                  value: 'reopt',
                  label: Text('Re-optimize'),
                  enabled: false,
                ),
            ],
            selected: {_detailTab == 'reopt' ? 'detail' : _detailTab},
            onSelectionChanged: (s) => _selectDetailTab(s.first),
          ),
        ),
        if (_detailTab == 'pool' || kBuildsShowReoptimizeTab)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Text(
              _detailTab == 'pool'
                  ? 'Armor pool is read-only set coverage from the DIM Armor CSV.'
                  : 'Re-optimize is not available yet.',
              style: neonMono(color: palette.muted, fontSize: 10),
            ),
          ),
        Expanded(
          child: _detailTab == 'pool'
              ? BuildsArmorPoolPanel(
                  controller: _optimize,
                  guardianClass: GuardianClass.warlock,
                )
              : ListView(
                  padding: const EdgeInsets.all(kPanelPadSm),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.tonal(
                          key: Key('builds_mock_fill_in_${build.id}'),
                          onPressed: _optimize.running || _optimize.applying
                              ? null
                              : () => _runFillInOptimize(context, build),
                          child: const Text('Fill In'),
                        ),
                        OutlinedButton(
                          key: Key('builds_mock_optimize_${build.id}'),
                          onPressed: !optimizeEnabled ||
                                  _optimize.running ||
                                  _optimize.applying
                              ? null
                              : () => _runOptimizePanel(context, build),
                          child: _optimize.running
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Optimize'),
                        ),
                        FilledButton(
                          key: Key('builds_mock_apply_character_${build.id}'),
                          onPressed: !_isApplyButtonEnabled
                              ? null
                              : () => _applyToCharacter(build),
                          child: Text(
                            _applyingBuildId == build.id
                                ? 'Applying…'
                                : 'Apply to character',
                          ),
                        ),
                        if (_applyTargetLabel != null)
                          Text(
                            'Applies to: $_applyTargetLabel',
                            key: Key('builds_mock_apply_target_${build.id}'),
                            style: neonMono(color: palette.muted, fontSize: 11),
                          )
                        else if (_applyDisabledReason != null)
                          Text(
                            _applyDisabledReason!,
                            key: Key(
                              'builds_mock_apply_disabled_reason_${build.id}',
                            ),
                            style: neonMono(color: palette.muted, fontSize: 11),
                          ),
                      ],
                    ),
                    if (!optimizeEnabled && optimizeDisabledReason != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        optimizeDisabledReason,
                        key: const Key('builds_optimize_disabled_reason'),
                        style: neonMono(color: palette.muted, fontSize: 11),
                      ),
                    ],
                    if (_optimizeStoreError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Optimize store unreadable — fix or remove '
                        'optimize_by_build.json ($_optimizeStoreError). '
                        'The corrupt file was not overwritten.',
                        key: const Key('builds_optimize_store_error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if (_fillInStoreError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Fill In store unreadable — fix or remove '
                        'missing_by_build.json ($_fillInStoreError). '
                        'The corrupt file was not overwritten.',
                        key: const Key('builds_fill_in_store_error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if (_optimize.error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _optimize.error!,
                        key: const Key('builds_optimize_error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if ((build.setBonusUnresolvedNote ?? '')
                        .trim()
                        .isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        build.setBonusUnresolvedNote!.trim(),
                        key: Key('builds_mock_set_unresolved_${build.id}'),
                        style: neonMono(color: palette.muted, fontSize: 11),
                      ),
                    ],
                    if (widget.gapReportsByBuildId?[build.id]
                        case final gapReport?) ...[
                      if (gapReport.hasGaps) ...[
                        const SizedBox(height: 12),
                        BuildsGapReportSection(report: gapReport),
                      ],
                    ],
                    if (_optimize.panelOpen &&
                        _optimize.combinations.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      BuildsOptimizeResultsPanel(
                        controller: _optimize,
                        statTargets: SoftStatTargets({
                          for (final s in build.stats)
                            if (armorStatFromMockStatId(s.id) case final name?)
                              name: s.value,
                        }),
                        onUseResult: (index) =>
                            _useOptimizeResult(context, build, index),
                        onCancel: () => _optimize.closePanel(),
                      ),
                    ],
                    if (_optimize.weaponPanelOpen &&
                        _optimize.weaponCombinations.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      BuildsWeaponOptimizeResultsPanel(
                        controller: _optimize,
                        onUseResult: (index) => _useWeaponOptimizeResult(
                          context,
                          _optimize.armorAppliedBuild ?? build,
                          index,
                        ),
                        onCancel: () => _optimize.closeWeaponPanel(),
                      ),
                    ],
                    if (_optimize.armorAppliedBuild != null &&
                        _optimize.weaponCombinations.isEmpty &&
                        (_optimize.weaponsCsvReason ?? '').isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        _optimize.weaponsCsvReason!,
                        key: const Key('builds_weapon_optimize_empty_reason'),
                        style: neonMono(color: palette.muted, fontSize: 11),
                      ),
                    ],
                    if (plan != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        fillInSavedPlanTitle(plan),
                        key: const Key('fill_in_saved_title'),
                        style: neonMono(color: palette.muted, fontSize: 12),
                      ),
                    ],
                    if (applyProgress != null) ...[
                      const SizedBox(height: 12),
                      _ApplyProgressPanel(
                        buildId: build.id,
                        progress: applyProgress,
                      ),
                    ],
                    if (_applyErrorByBuild[build.id] != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _applyErrorByBuild[build.id]!,
                        key: Key('builds_mock_apply_error_${build.id}'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if (binding.status == DimLoadoutsPanelStatus.ambiguous) ...[
                      const SizedBox(height: 8),
                      Text(
                        'ambiguous (${binding.ambiguousCount} loadouts)',
                        key: const Key('dim_loadout_details_ambiguous'),
                        style: neonMono(color: palette.muted, fontSize: 12),
                      ),
                    ] else if (binding.status ==
                        DimLoadoutsPanelStatus.unreadable) ...[
                      const SizedBox(height: 8),
                      Text(
                        'DIM link details unreadable',
                        key: const Key('dim_loadout_details_unreadable'),
                        style: neonMono(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ] else if (binding.status ==
                        DimLoadoutsPanelStatus.notLoaded) ...[
                      const SizedBox(height: 8),
                      Text(
                        'DIM link details not loaded',
                        key: const Key('dim_loadout_details_not_loaded'),
                        style: neonMono(color: palette.muted, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 8),
                    BuildsMockLoadoutCard(
                      loadout: displayWithStats,
                      derivedName: derived,
                      selected: true,
                      density: BuildsMockCardDensity.detail,
                      priorities: _controller.statPrioritiesFor(build),
                      fillInPlan: plan,
                      superIconPath: icons.superIconPath,
                      exoticArmorIconPath: icons.exoticArmorIconPath,
                      exoticWeaponIconPath: icons.exoticWeaponIconPath,
                      setBonusIconByLowerName: _setIconByLowerName,
                      armorItemsForProposedSets: _optimize.armorItems,
                      setBonusKeyByItemHash: _optimize.setBonusKeyByItemHash,
                      showMods: true,
                      modsBySlot: placed.bySlot,
                      unplacedMods: const [],
                      subclassAbilities: plugs.abilities,
                      subclassAspects: plugs.aspects,
                      subclassFragments: plugs.fragments,
                      artifactPerks: perkNames,
                      notes: loadout?.notes,
                      showDetailExtras: true,
                      statsUnavailableReason:
                          statsResolution.unavailableReason,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      kBuildsMockDetailUndoCaption,
                      style: neonMono(color: palette.muted, fontSize: 11),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  List<NewUiWeaponRecommendation>? _newUiWeaponRecommendations(
    WeaponRecommendResult? result,
  ) {
    if (result == null) return null;
    if (result.bySlot.isEmpty || result.rule == 'none') {
      return const <NewUiWeaponRecommendation>[];
    }
    final inBuildNames = <String>{
      for (final s in _controller.selected?.slots ?? const <MockSlotAssignment>[])
        if (_isWeaponWire(s.slot) && s.pieceName.trim().isNotEmpty)
          s.pieceName.trim().toLowerCase(),
    };
    final out = <NewUiWeaponRecommendation>[];
    for (final slotRec in result.bySlot) {
      final slotLabel = _newUiWeaponSlotLabel(slotRec.slot);
      for (final pick in slotRec.picks) {
        final item = pick.item;
        final name = (item.name ?? '').trim();
        if (name.isEmpty) continue;
        final alreadyInBuild = inBuildNames.contains(name.toLowerCase());
        out.add(
          NewUiWeaponRecommendation(
            slot: slotLabel,
            name: name,
            subtype: [
              if ((item.damageType ?? '').trim().isNotEmpty)
                item.damageType!.trim(),
              if ((item.weaponType ?? '').trim().isNotEmpty)
                item.weaponType!.trim(),
            ].join(' '),
            why: pick.reason,
            inventoryLabel: alreadyInBuild
                ? 'In build'
                : (pick.owned ? 'Owned' : 'Not owned'),
            canAdd: pick.owned && !alreadyInBuild,
          ),
        );
      }
    }
    return out;
  }

  bool _isWeaponWire(String slot) {
    switch (slot.trim().toLowerCase()) {
      case 'primary':
      case 'special':
      case 'heavy':
      case 'kinetic':
      case 'energy':
      case 'power':
        return true;
      default:
        return false;
    }
  }

  Future<void> _saveFillInMissingList(MockBuild build) async {
    final root = widget.storageRoot;
    final plan = _savedFillInPlans[build.id];
    if (root == null || plan == null) return;
    await FillInMissingListStore(root: root).saveBuildPlan(plan);
    if (!mounted) return;
    await _loadFillInPlans(root);
  }

  Future<void> _undoFillInOptimize(MockBuild build) async {
    final restored = await _optimize.undoLastApply();
    if (!mounted || restored == null) return;
    _controller.replaceBuild(restored);
    final root = widget.storageRoot;
    if (root != null) await _loadFillInPlans(root);
  }

  String _newUiWeaponSlotLabel(EquipmentSlot slot) {
    switch (slot) {
      case EquipmentSlot.primary:
        return 'Kinetic';
      case EquipmentSlot.special:
        return 'Energy';
      case EquipmentSlot.heavy:
        return 'Power';
      default:
        return slot.wireName;
    }
  }

  /// Soft targets only — missing keys mean no target (value reads `N / 200`).
  /// Never invent a default of 100 for unset stats.
  Map<MockStatId, int> _newUiStatTargets() {
    final soft = _optimize.statTargets;
    if (soft.values.isEmpty) return const {};
    return {
      for (final e in soft.values.entries)
        if (mockStatIdFromArmorStat(e.key) case final id?) id: e.value,
    };
  }

  Future<void> _runOptimizePanel(BuildContext context, MockBuild build) async {
    await _optimize.runOptimize(
      build: build,
      mode: BuildsOptimizeMode.panel,
      fillInPlan: _savedFillInPlans[build.id],
    );
  }

  Future<void> _runFillInOptimize(BuildContext context, MockBuild build) async {
    if (!buildsOptimizeEnabled(_optimize)) {
      // Fall back to legacy Fill In dialog when no CSV (weapons / missing list).
      await _openLegacyFillIn(context, build);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final root = widget.storageRoot;

    // Read Fill In plan BEFORE any Optimize/Fill In write. Corrupt file →
    // visible error, stop, never overwrite.
    FillInSavedBuildPlan? priorPlan = _savedFillInPlans[build.id];
    if (root != null) {
      try {
        priorPlan =
            await FillInMissingListStore(root: root).loadForBuild(build.id);
        _clearFillInStoreError();
      } on FillInMissingListStoreException catch (e) {
        if (!mounted) return;
        _reportFillInStoreError(e.message);
        messenger.showSnackBar(
          SnackBar(
            key: const Key('builds_fill_in_store_error_toast'),
            content: Text(
              'Fill In store unreadable — fix or remove missing_by_build.json '
              '(${e.message}). Nothing was written.',
            ),
          ),
        );
        return;
      }
    }

    var updated = await _optimize.runOptimize(
      build: build,
      mode: BuildsOptimizeMode.autoApplyFirst,
      fillInPlan: priorPlan,
    );
    if (!mounted || updated == null) return;

    // Same action: after armor #1, rank weapons (CSV) or substitute (no CSV)
    // and auto-apply #1. Merge armor onto the pre-checked plan in memory.
    final appliedCombo = _optimize.combinations.isNotEmpty
        ? _optimize.combinations[
            ((_optimize.appliedResultIndex ?? 1) - 1).clamp(
              0,
              _optimize.combinations.length - 1,
            )]
        : null;
    final planForWeapons = appliedCombo == null
        ? priorPlan
        : fillInPlanFromCombination(
            buildId: build.id,
            combination: appliedCombo,
            existing: priorPlan,
          );

    // Prefer scored weapon optimize; fall back to legacy random path only when
    // the optimizer returns no combinations (no empty slots / no inventory).
    final FillInCacheLoader loader = widget.fillInCacheLoader ??
        (root != null
            ? defaultFillInCacheLoader(root)
            : () async => FillInCacheLoadResult.missing(
                  'DIM Armor/Weapons inventory cache is missing or unreadable.',
                ));
    final cached = await loader();
    final cachedItems = cached.isOk ? cached.items : const <FillInInventoryItem>[];
    await _optimize.prepareWeaponResults(
      build: updated,
      existingPlan: planForWeapons,
      cachedInventory: cachedItems,
      openPanel: false,
    );
    if (!mounted) return;

    var persistOk = true;
    MockBuild? weaponMerged;
    if (_optimize.weaponCombinations.isNotEmpty) {
      final appliedWeapons = await _optimize.applySelectedWeaponResult(
        build: updated,
        index: 0,
        existingPlan: planForWeapons,
      );
      persistOk = appliedWeapons != null;
      weaponMerged = appliedWeapons;
      if (!persistOk && _optimize.error == null) {
        // applySelectedWeaponResult already set error on persist failure.
        persistOk = false;
      }
    } else if ((_optimize.weaponsCsvReason ?? '').isNotEmpty &&
        !_optimize.hasWeaponsCsv) {
      // Empty substitute pool — visible reason on controller; never blank slots.
      persistOk = true;
    } else {
      // No empty slots from optimizer — keep legacy headless path for pins.
      final weaponResult = await applyWeaponFillInAfterOptimize(
        build: updated,
        loadCaches: loader,
        existingPlan: planForWeapons,
        dimLoadout: _controller.dimLoadoutFor(updated),
      );
      if (weaponResult != null) {
        persistOk =
            await _optimize.persistMergedFillInPlan(weaponResult.plan);
        weaponMerged = weaponResult.build;
      }
    }
    // Persist failed → keep armor-only build on screen (matches store).
    updated = buildAfterWeaponMergePersist(
      armorOnly: updated,
      weaponMerged: weaponMerged,
      persistOk: persistOk,
    );

    _controller.replaceBuild(updated);
    if (root != null) await _loadFillInPlans(root);
    if (!mounted) return;
    if (!persistOk) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          key: const Key('builds_fill_in_persist_error_toast'),
          content: Text(
            _optimize.error ??
                'Could not save Fill In plan. Armor apply was kept; '
                'weapon merge was not written.',
          ),
          action: SnackBarAction(
            key: const Key('builds_optimize_toast_undo'),
            label: 'Undo',
            onPressed: () async {
              final restored = await _optimize.undoLastApply();
              if (!mounted || restored == null) return;
              _controller.replaceBuild(restored);
              final r = widget.storageRoot;
              if (r != null) await _loadFillInPlans(r);
            },
          ),
          duration: const Duration(seconds: 8),
        ),
      );
      return;
    }
    final idx = _optimize.appliedResultIndex ?? 1;
    _showOptimizeToast(messenger, idx);
  }

  Future<void> _useOptimizeResult(
    BuildContext context,
    MockBuild build,
    int index,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final updated = await _optimize.applySelectedResult(
      build: build,
      index: index,
    );
    if (!mounted || updated == null) return;
    _controller.replaceBuild(updated);
    final root = widget.storageRoot;
    if (root != null) await _loadFillInPlans(root);
    if (!mounted) return;

    // After armor confirm: show a separate weapons results list.
    final FillInCacheLoader loader = widget.fillInCacheLoader ??
        (root != null
            ? defaultFillInCacheLoader(root)
            : () async => FillInCacheLoadResult.missing(
                  'DIM Armor/Weapons inventory cache is missing or unreadable.',
                ));
    final cached = await loader();
    final cachedItems =
        cached.isOk ? cached.items : const <FillInInventoryItem>[];
    await _optimize.prepareWeaponResults(
      build: updated,
      existingPlan: _savedFillInPlans[updated.id],
      cachedInventory: cachedItems,
      openPanel: true,
    );
    if (!mounted) return;
    if (_optimize.weaponCombinations.isEmpty) {
      final emptyReason = _optimize.weaponsCsvReason?.trim() ?? '';
      if (emptyReason.isNotEmpty) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            key: const Key('builds_weapon_optimize_empty_toast'),
            content: Text(emptyReason),
            duration: const Duration(seconds: 6),
          ),
        );
      }
      _showOptimizeToast(messenger, index + 1);
    }
  }

  Future<void> _useWeaponOptimizeResult(
    BuildContext context,
    MockBuild build,
    int index,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final updated = await _optimize.applySelectedWeaponResult(
      build: build,
      index: index,
      existingPlan: _savedFillInPlans[build.id],
    );
    if (!mounted) return;
    if (updated == null) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          key: const Key('builds_fill_in_persist_error_toast'),
          content: Text(
            _optimize.error ??
                'Could not save weapon Optimize plan. Armor apply was kept.',
          ),
          action: _optimize.canUndo
              ? SnackBarAction(
                  key: const Key('builds_optimize_toast_undo'),
                  label: 'Undo',
                  onPressed: () async {
                    final restored = await _optimize.undoLastApply();
                    if (!mounted || restored == null) return;
                    _controller.replaceBuild(restored);
                    final r = widget.storageRoot;
                    if (r != null) await _loadFillInPlans(r);
                  },
                )
              : null,
          duration: const Duration(seconds: 8),
        ),
      );
      return;
    }
    _controller.replaceBuild(updated);
    final root = widget.storageRoot;
    if (root != null) await _loadFillInPlans(root);
    if (!mounted) return;
    final idx = _optimize.appliedResultIndex ?? 1;
    _showOptimizeToast(messenger, idx);
  }

  void _showOptimizeToast(
    ScaffoldMessengerState messenger,
    int resultIndexOneBased,
  ) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: const Key('builds_optimize_toast'),
        content: Text(optimizeAppliedToastMessage(resultIndexOneBased)),
        action: SnackBarAction(
          key: const Key('builds_optimize_toast_undo'),
          label: 'Undo',
          onPressed: () async {
            final restored = await _optimize.undoLastApply();
            if (!mounted || restored == null) return;
            _controller.replaceBuild(restored);
            final root = widget.storageRoot;
            if (root != null) await _loadFillInPlans(root);
          },
        ),
        duration: const Duration(seconds: 8),
      ),
    );
  }

  Future<void> _openLegacyFillIn(BuildContext context, MockBuild build) async {
    final root = widget.storageRoot;
    final FillInCacheLoader loader = widget.fillInCacheLoader ??
        (root != null
            ? defaultFillInCacheLoader(root)
            : () async => FillInCacheLoadResult.missing(
                  'DIM Armor/Weapons inventory cache is missing or unreadable. '
                  'Import both CSVs in Settings, then try Fill In again.',
                ));
    final store =
        root == null ? null : FillInMissingListStore(root: root);
    final dimLoadout = _controller.dimLoadoutFor(build);
    await showFillInDialog(
      context: context,
      build: build,
      loadCaches: loader,
      saveMissingList:
          store == null ? null : (plan) => store.saveBuildPlan(plan),
      onMissingListSaved: root == null ? null : () => _loadFillInPlans(root),
      existingPlan: _savedFillInPlans[build.id],
      dimLoadout: dimLoadout,
      onBuildUpdated: (updated) {
        _controller.replaceBuild(updated);
      },
    );
  }

  Random _newFillInRandom() => Random(widget.fillInRandomSeed);

  FillInCacheLoader _fillInLoader() {
    final root = widget.storageRoot;
    return widget.fillInCacheLoader ??
        (root != null
            ? defaultFillInCacheLoader(root)
            : () async => FillInCacheLoadResult.missing(
                  'DIM Armor/Weapons inventory cache is missing or unreadable.',
                ));
  }

  /// Same preview as the legacy Fill In dialog — never writes build/plan/inventory.
  Future<List<FillInSlotDiff>?> _computeFillInPreviewDiffs(
    MockBuild build,
  ) async {
    final result = await planFillInForBuild(
      build: build,
      loadCaches: _fillInLoader(),
      existingPlan: _savedFillInPlans[build.id],
      dimLoadout: _controller.dimLoadoutFor(build),
      // Same seed as drawer Apply so preview matches what Apply will save.
      // (Legacy dialog uses Random() unless tests inject one.)
      random: _newFillInRandom(),
    );
    return result?.diffs;
  }

  /// Drawer "Apply to build": same plan as the legacy Fill In dialog Apply
  /// (planFillInForBuild → applyFillInDiffsToBuild → store). Never runs the
  /// Optimize auto-apply path; never writes Bungie inventory.
  Future<void> _applyFillInFromDrawer(MockBuild build) async {
    final root = widget.storageRoot;
    final planned = await planFillInForBuild(
      build: build,
      loadCaches: _fillInLoader(),
      existingPlan: _savedFillInPlans[build.id],
      dimLoadout: _controller.dimLoadoutFor(build),
      random: _newFillInRandom(),
    );
    if (!mounted || planned == null) return;

    final applied = applyFillInDiffsToBuild(
      build: planned.build,
      diffs: planned.diffs,
      missing: planned.missing,
    );

    if (root != null) {
      try {
        await FillInMissingListStore(root: root).saveBuildPlan(applied.plan);
        _clearFillInStoreError();
        await _loadFillInPlans(root);
      } on FillInMissingListStoreException catch (e) {
        if (!mounted) return;
        _reportFillInStoreError(e.message);
        return;
      }
    } else {
      setState(() {
        _savedFillInPlans = {
          ..._savedFillInPlans,
          build.id: applied.plan,
        };
      });
    }
    if (!mounted) return;
    _controller.replaceBuild(applied.build);
  }
}

List<String> artifactPerksFromBuild(MockBuild build) {
  return [
    for (final p in build.artifact.perks)
      if (p.trim().isNotEmpty && p.trim() != '—') p.trim(),
  ];
}

class _ApplyProgressPanel extends StatelessWidget {
  const _ApplyProgressPanel({
    required this.buildId,
    required this.progress,
  });

  final String buildId;
  final ApplyToCharacterProgress progress;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: Key('builds_mock_apply_progress_$buildId'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              progress.running
                  ? progress.applyingLine
                  : (progress.summary ?? ''),
              key: Key('builds_mock_apply_summary_$buildId'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            for (final item in progress.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  key: Key('builds_mock_apply_item_${item.id}'),
                  children: [
                    _ApplyStateIcon(state: item.state),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.reason == null
                            ? item.label
                            : '${item.label} — ${item.reason}',
                        style: Theme.of(context).textTheme.bodySmall,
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

class _ApplyStateIcon extends StatelessWidget {
  const _ApplyStateIcon({required this.state});

  final ApplyItemState state;

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case ApplyItemState.waiting:
        return Icon(
          Icons.circle_outlined,
          size: 16,
          key: const Key('apply_state_waiting'),
          color: Theme.of(context).disabledColor,
        );
      case ApplyItemState.applying:
        return const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case ApplyItemState.done:
        return Icon(
          Icons.check_circle,
          size: 16,
          key: const Key('apply_state_done'),
          color: Theme.of(context).colorScheme.primary,
        );
      case ApplyItemState.failed:
        return Icon(
          Icons.cancel,
          size: 16,
          key: const Key('apply_state_failed'),
          color: Theme.of(context).colorScheme.error,
        );
    }
  }
}
