import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_db/destiny2_db.dart' hide Build, SetItem, Synergy, SynergyLink;
import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:flutter/foundation.dart';

import '../synergy/synergy_ranking_host.dart';
import 'optimizer_candidate_map.dart';
import 'optimizer_format.dart';

/// Kind of pending confirm action after a suggestion is chosen.
enum OptimizerConfirmKind {
  applyInPlace,
  materializeNew,
}

/// Pending confirm payload (never executed until [OptimizerController.confirmPending]).
class OptimizerPendingConfirm {
  const OptimizerPendingConfirm({
    required this.kind,
    required this.combination,
    required this.combinationIndex,
    this.materializeName,
  });

  final OptimizerConfirmKind kind;
  final ArmorCombination combination;
  final int combinationIndex;
  final String? materializeName;
}

/// Injectable optimize runner (isolate or local).
typedef OptimizeRunner = Future<ArmorOptimizeResponse> Function(
  ArmorOptimizeRequest request,
);

/// In-process orchestration for Armor optimizer workspace (DART-036).
///
/// **Confirm-only**: [findKits] never writes. Materialize/apply run only via
/// [confirmPending] after [requestApplyInPlace] / [requestMaterialize].
class OptimizerController extends ChangeNotifier {
  OptimizerController({
    required this.db,
    required this.resolveUserId,
    this.optimizeRunner,
    this.listInventory,
    SynergyRankingHost? synergyRankingHost,
    List<CandidatePiece>? initialCandidates,
    bool? initialHasInventory,
  })  : _injectedCandidates = initialCandidates,
        _injectedHasInventory = initialHasInventory,
        _synergyHost = synergyRankingHost ?? SynergyRankingHost();

  final AppDatabase db;
  final Future<int> Function() resolveUserId;

  /// Defaults to [optimizeArmorInIsolate].
  final OptimizeRunner? optimizeRunner;

  final SynergyRankingHost _synergyHost;

  /// Optional inventory loader for default candidate board.
  final Future<List<InventoryItemRecord>> Function(int userId)? listInventory;

  List<CandidatePiece>? _injectedCandidates;
  bool? _injectedHasInventory;

  String? _targetSetId;
  String? _targetSetName;

  // Goals draft
  String _lockedExoticText = '';
  bool _preferReuse = false;
  bool _requireThresholds = false;
  /// Session-only Rank by synergy toggle (DBD-42). Default OFF; not persisted.
  bool _rankBySynergy = false;
  String? _synergyUnavailableNote;
  /// Optional keyword/verb for partial-spec set derivation (session-only).
  String _synergyKeyword = '';
  /// Optional subclass key for partial-spec set derivation (session-only).
  String _synergySubclass = '';
  String? _synergySetReason;
  List<SetBonusCoverageGoal> _setBonusGoals = const [];
  List<ArmorStatName> _statPriorities = const [];
  final Map<ArmorStatName, String> _thresholdFields = {
    for (final s in ArmorStatName.all) s: '',
  };
  int _maxResults = kOptimizerDefaultMaxResults; // 50 — full Sets matrix pool

  bool _running = false;
  bool _disposed = false;
  bool _confirming = false;
  String? _error;
  String? _status;
  ArmorOptimizeResponse? _lastResponse;
  bool _showAllSuggestions = false;
  OptimizerPendingConfirm? _pending;

  // --- Goals getters ---

  String get lockedExoticText => _lockedExoticText;
  bool get preferReuse => _preferReuse;
  bool get requireThresholds => _requireThresholds;
  bool get rankBySynergy => _rankBySynergy;
  String? get synergyUnavailableNote => _synergyUnavailableNote;
  String get synergyKeyword => _synergyKeyword;
  String get synergySubclass => _synergySubclass;
  String? get synergySetReason => _synergySetReason;
  List<SetBonusCoverageGoal> get setBonusGoals =>
      List<SetBonusCoverageGoal>.unmodifiable(_setBonusGoals);
  Map<ArmorStatName, String> get thresholdFields =>
      Map<ArmorStatName, String>.unmodifiable(_thresholdFields);
  int get maxResults => _maxResults;

  bool get running => _running;
  bool get confirming => _confirming;
  String? get error => _error;
  String? get status => _status;
  ArmorOptimizeResponse? get lastResponse => _lastResponse;
  bool get showAllSuggestions => _showAllSuggestions;
  OptimizerPendingConfirm? get pending => _pending;
  String? get targetSetId => _targetSetId;
  String? get targetSetName => _targetSetName;

  List<ArmorCombination> get combinations =>
      _lastResponse?.combinations ?? const [];

  List<ArmorCombination> get visibleCombinations {
    final all = combinations;
    if (_showAllSuggestions) return all;
    return topCompareWindow(all);
  }

  /// Bind workspace to a selected armor set (apply-in-place target).
  void bindTargetSet({required String setId, required String setName}) {
    if (_targetSetId == setId && _targetSetName == setName) return;
    _targetSetId = setId;
    _targetSetName = setName;
    // Clear pending confirm when target changes; keep last suggestions.
    _pending = null;
    notifyListeners();
  }

  void clearTargetSet() {
    _targetSetId = null;
    _targetSetName = null;
    _pending = null;
    notifyListeners();
  }

  /// Inject candidates (tests / host precompute). Null clears injection.
  void setInjectedCandidates(
    List<CandidatePiece>? candidates, {
    bool? hasInventory,
  }) {
    _injectedCandidates = candidates;
    _injectedHasInventory = hasInventory;
  }

  void setLockedExoticText(String value) {
    if (_lockedExoticText == value) return;
    _lockedExoticText = value;
    notifyListeners();
  }

  /// Hard set-bonus goals for the next [findKits] run (G-SET-013).
  void setSetBonusGoals(List<SetBonusCoverageGoal> goals) {
    if (_goalsEqual(_setBonusGoals, goals)) return;
    _setBonusGoals = List<SetBonusCoverageGoal>.unmodifiable(goals);
    notifyListeners();
  }

  static bool _goalsEqual(
    List<SetBonusCoverageGoal> a,
    List<SetBonusCoverageGoal> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void setPreferReuse(bool value) {
    if (_preferReuse == value) return;
    _preferReuse = value;
    notifyListeners();
  }

  void setRequireThresholds(bool value) {
    if (_requireThresholds == value) return;
    _requireThresholds = value;
    notifyListeners();
  }

  /// Session-only Rank by synergy (default OFF). Does not persist.
  void setRankBySynergy(bool value) {
    if (_rankBySynergy == value) return;
    _rankBySynergy = value;
    if (!_rankBySynergy) {
      _synergyUnavailableNote = null;
      _synergySetReason = null;
    }
    notifyListeners();
  }

  /// Session-only keyword/verb for set derivation when Rank by synergy is ON.
  void setSynergyKeyword(String value) {
    if (_synergyKeyword == value) return;
    _synergyKeyword = value;
    notifyListeners();
  }

  /// Session-only subclass key (`strand`, `solar`, …) for set derivation.
  void setSynergySubclass(String value) {
    if (_synergySubclass == value) return;
    _synergySubclass = value;
    notifyListeners();
  }

  void setThresholdField(ArmorStatName stat, String value) {
    if (_thresholdFields[stat] == value) return;
    _thresholdFields[stat] = value;
    notifyListeners();
  }

  /// Apply kit-total stat floors for the next [findKits] (Sets dual-range mins).
  ///
  /// [minsByWire] keys are EoF labels (`Health`, `Melee`, …). Values ≤0 clear.
  /// Non-empty mins enable [requireThresholds] and rank/prune priorities for
  /// those stats so dual spikes are not buried under total-Σ top-K.
  void applyStatMins(Map<String, int> minsByWire) {
    final nextFields = <ArmorStatName, String>{
      for (final s in ArmorStatName.all) s: '',
    };
    final priorities = <ArmorStatName>[];
    for (final s in ArmorStatName.all) {
      final v = minsByWire[s.wireName] ?? 0;
      if (v > 0) {
        nextFields[s] = '$v';
        priorities.add(s);
      }
    }
    var changed = _requireThresholds != priorities.isNotEmpty;
    if (!changed) {
      for (final s in ArmorStatName.all) {
        if (_thresholdFields[s] != nextFields[s]) {
          changed = true;
          break;
        }
      }
    }
    if (!changed &&
        _statPriorities.length == priorities.length &&
        () {
          for (var i = 0; i < priorities.length; i++) {
            if (_statPriorities[i] != priorities[i]) return false;
          }
          return true;
        }()) {
      return;
    }
    for (final s in ArmorStatName.all) {
      _thresholdFields[s] = nextFields[s]!;
    }
    _statPriorities = List<ArmorStatName>.unmodifiable(priorities);
    _requireThresholds = priorities.isNotEmpty;
    notifyListeners();
  }

  void setMaxResults(int value) {
    final clamped = value.clamp(1, 50);
    if (_maxResults == clamped) return;
    _maxResults = clamped;
    notifyListeners();
  }

  void setShowAllSuggestions(bool value) {
    if (_showAllSuggestions == value) return;
    _showAllSuggestions = value;
    notifyListeners();
  }

  ArmorOptimizeRequest? _buildRequest(List<CandidatePiece> candidates, bool hasInventory) {
    int? lockedHash;
    final exoticRaw = _lockedExoticText.trim();
    if (exoticRaw.isNotEmpty) {
      lockedHash = int.tryParse(exoticRaw);
      if (lockedHash == null) {
        _error = 'Locked exotic item hash must be an integer';
        return null;
      }
    }

    final thresholds = <ArmorStatName, int>{};
    for (final s in ArmorStatName.all) {
      final raw = _thresholdFields[s]?.trim() ?? '';
      if (raw.isEmpty) continue;
      final n = int.tryParse(raw);
      if (n == null) {
        _error = '${s.wireName} threshold must be an integer';
        return null;
      }
      thresholds[s] = n;
    }

    return ArmorOptimizeRequest(
      candidates: candidates,
      constraints: KitConstraints(
        lockedExoticItemHash: lockedHash,
        setBonusGoals:
            _setBonusGoals.isEmpty ? null : List.of(_setBonusGoals),
      ),
      statPriorities: List<ArmorStatName>.from(_statPriorities),
      statThresholds: thresholds.isEmpty ? null : thresholds,
      requireThresholds: _requireThresholds && thresholds.isNotEmpty,
      preferReuse: _preferReuse,
      rankingMode: _rankBySynergy
          ? ArmorOptimizeRankingMode.synergy
          : ArmorOptimizeRankingMode.standard,
      maxResults: _maxResults,
      hasInventory: hasInventory,
    );
  }

  Future<ArmorOptimizeRequest?> _buildRequestWithSynergy(
    List<CandidatePiece> candidates,
    bool hasInventory,
  ) async {
    final base = _buildRequest(candidates, hasInventory);
    if (base == null) return null;
    if (!_rankBySynergy) {
      _synergyUnavailableNote = null;
      return base;
    }
    final loaded = await _synergyHost.ensureLoaded();
    if (!loaded) {
      _synergyUnavailableNote = kSynergyDataUnavailableNote;
      return base; // fail-closed: synergy mode with empty weights
    }
    final ctx = _synergyHost.contextForKitFields(
      exoticArmorName: _lockedExoticText.trim().isEmpty
          ? null
          : _lockedExoticText.trim(),
      itemHashes: candidates.map((c) => c.itemHash),
      itemNamesByHash: {
        for (final c in candidates)
          if (c.itemName != null) c.itemHash: c.itemName,
      },
    );
    if (ctx == null || ctx.isEmpty) {
      _synergyUnavailableNote = kSynergyDataUnavailableNote;
      return base;
    }
    _synergyUnavailableNote = null;

    var preferred = const <SetBonusCoverageGoal>[];
    var preferredAlt = const <SetBonusCoverageGoal>[];
    _synergySetReason = null;
    if (_setBonusGoals.isNotEmpty) {
      preferred = List<SetBonusCoverageGoal>.from(_setBonusGoals);
      _synergySetReason = 'Using current set goals';
    } else {
      var exotic = _lockedExoticText.trim();
      final lockedHash = int.tryParse(exotic);
      if (lockedHash != null) {
        for (final c in candidates) {
          if (c.itemHash == lockedHash &&
              c.itemName != null &&
              c.itemName!.trim().isNotEmpty) {
            exotic = c.itemName!.trim();
            break;
          }
        }
      }
      final subclass = _synergySubclass.trim();
      final keyword = _synergyKeyword.trim();
      if (exotic.isNotEmpty && subclass.isNotEmpty && keyword.isNotEmpty) {
        final derived = _synergyHost.deriveSetTarget(
          exoticName: exotic,
          subclassKey: subclass,
          keyword: keyword,
        );
        preferred = [
          for (final p in derived.primaryGoals)
            SetBonusCoverageGoal(
              setBonusKey: p.familyName,
              minPieces: p.pieces,
            ),
        ];
        preferredAlt = [
          for (final p in derived.altGoals)
            SetBonusCoverageGoal(
              setBonusKey: p.familyName,
              minPieces: p.pieces,
            ),
        ];
        _synergySetReason = derived.reason;
      }
    }

    return ArmorOptimizeRequest(
      candidates: base.candidates,
      constraints: base.constraints,
      statPriorities: base.statPriorities,
      statThresholds: base.statThresholds,
      requireThresholds: base.requireThresholds,
      preferReuse: base.preferReuse,
      rankingMode: ArmorOptimizeRankingMode.synergy,
      synergyTagWeights: ctx.tagWeights,
      synergyItemTagsByHash: ctx.itemTagsByHash,
      synergyPreferredSetGoals: preferred,
      synergyPreferredAltSetGoals: preferredAlt,
      synergySetReason: _synergySetReason,
      maxResults: base.maxResults,
      maxCombinations: base.maxCombinations,
      classType: base.classType,
      hasInventory: base.hasInventory,
    );
  }

  Future<({List<CandidatePiece> candidates, bool hasInventory})>
      _resolveCandidates(int userId) async {
    if (_injectedCandidates != null) {
      return (
        candidates: List<CandidatePiece>.from(_injectedCandidates!),
        hasInventory: _injectedHasInventory ?? _injectedCandidates!.isNotEmpty,
      );
    }
    final loader = listInventory ??
        ((uid) => listInventoryItems(db, uid));
    final items = await loader(userId);
    final candidates = candidatesFromInventory(items: items);
    final hasArmor = inventoryHasArmorCandidates(items);
    return (candidates: candidates, hasInventory: hasArmor || items.isNotEmpty);
  }

  /// Run optimize. **Never writes** sets/attachments.
  Future<void> findKits() async {
    if (_running) return;
    _running = true;
    _error = null;
    _status = 'Finding kits…';
    _pending = null;
    notifyListeners();

    try {
      final userId = await resolveUserId();
      final board = await _resolveCandidates(userId);
      final request =
          await _buildRequestWithSynergy(board.candidates, board.hasInventory);
      if (request == null) {
        _running = false;
        _status = null;
        notifyListeners();
        return;
      }

      final runner = optimizeRunner ?? optimizeArmorInIsolate;
      final response = await runner(request);
      _lastResponse = response;
      _running = false;

      if (response.combinations.isEmpty) {
        final er = response.emptyReason;
        _status = er != null
            ? formatOptimizerEmptyReason(er)
            : 'No kits found';
        if (er?.code == ArmorOptimizeEmptyReasonCode.noInventory) {
          _status = '${_status!} — ${inventoryEmptyGuidance()}';
        }
      } else {
        final n = response.combinations.length;
        final trunc = response.truncated ? ' (truncated)' : '';
        final synergyNote = _synergyUnavailableNote == null
            ? ''
            : ' ($_synergyUnavailableNote)';
        _status =
            'Found $n kit${n == 1 ? '' : 's'}$trunc$synergyNote. Confirm a kit to apply — nothing written yet.';
      }
      notifyListeners();
    } catch (e) {
      _running = false;
      _error = e.toString();
      _status = null;
      notifyListeners();
    }
  }

  /// Stage apply-in-place for confirm (no write yet).
  String? requestApplyInPlace(int combinationIndex) {
    if (_targetSetId == null) {
      _error = 'Select an armor set to apply in place';
      notifyListeners();
      return _error;
    }
    final combos = combinations;
    if (combinationIndex < 0 || combinationIndex >= combos.length) {
      _error = 'Invalid suggestion index';
      notifyListeners();
      return _error;
    }
    _pending = OptimizerPendingConfirm(
      kind: OptimizerConfirmKind.applyInPlace,
      combination: combos[combinationIndex],
      combinationIndex: combinationIndex,
    );
    _error = null;
    notifyListeners();
    return null;
  }

  /// Stage materialize for confirm (no write yet).
  String? requestMaterialize(int combinationIndex, String newSetName) {
    final combos = combinations;
    if (combinationIndex < 0 || combinationIndex >= combos.length) {
      _error = 'Invalid suggestion index';
      notifyListeners();
      return _error;
    }
    final name = newSetName.trim();
    if (name.isEmpty) {
      _error = 'New set name is required to materialize';
      notifyListeners();
      return _error;
    }
    _pending = OptimizerPendingConfirm(
      kind: OptimizerConfirmKind.materializeNew,
      combination: combos[combinationIndex],
      combinationIndex: combinationIndex,
      materializeName: name,
    );
    _error = null;
    notifyListeners();
    return null;
  }

  /// Cancel pending confirm — no write.
  void cancelPending() {
    if (_pending == null) return;
    _pending = null;
    _status = 'Apply cancelled — set unchanged';
    notifyListeners();
  }

  List<MaterializePiece> _piecesFromCombo(ArmorCombination combo) {
    return [
      for (final p in combo.pieces)
        MaterializePiece(
          slot: p.slot,
          itemHash: p.itemHash,
          instanceId: p.instanceId,
          itemName: p.itemName,
        ),
    ];
  }

  /// Execute pending confirm (only write path).
  Future<String?> confirmPending() async {
    final pending = _pending;
    if (pending == null) return 'Nothing to confirm';
    if (_confirming) return 'Already confirming';

    _confirming = true;
    _error = null;
    _status = 'Applying…';
    notifyListeners();

    try {
      final userId = await resolveUserId();
      final pieces = _piecesFromCombo(pending.combination);

      if (pending.kind == OptimizerConfirmKind.applyInPlace) {
        final setId = _targetSetId;
        if (setId == null) {
          _confirming = false;
          _error = 'No target armor set';
          notifyListeners();
          return _error;
        }
        await applyArmorCombinationInPlace(
          db,
          userId,
          ApplyArmorCombinationCommand(setId: setId, pieces: pieces),
        );
        _pending = null;
        _confirming = false;
        _status = 'Applied kit to ${_targetSetName ?? setId}';
        notifyListeners();
        return null;
      }

      final name = pending.materializeName ?? 'Optimized kit';
      final result = await materializeArmorCombination(
        db,
        userId,
        MaterializeArmorCommand(
          pieces: pieces,
          armorSetName: name,
        ),
      );
      _pending = null;
      _confirming = false;
      _status = 'Created armor set ${result.armorSet.set.name}';
      notifyListeners();
      return null;
    } on UseCaseException catch (e) {
      _confirming = false;
      _error = e.message;
      _status = null;
      notifyListeners();
      return e.message;
    } catch (e) {
      _confirming = false;
      _error = e.toString();
      _status = null;
      notifyListeners();
      return _error;
    }
  }

  void _safeNotify() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void notifyListeners() => _safeNotify();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
