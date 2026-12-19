/// OptimizeRunner fake that records each [ArmorOptimizeRequest] then forwards
/// to [optimizeArmorCore] so characterization tests can assert what Builds
/// Optimize sends (constraints, thresholds, priorities).
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/optimizer/optimizer_controller.dart'
    show OptimizeRunner;

/// Captures every request passed through [runner] and runs the real core.
class OptimizerRequestCapture {
  final List<ArmorOptimizeRequest> requests = <ArmorOptimizeRequest>[];

  /// Last captured request, or null when none yet.
  ArmorOptimizeRequest? get lastRequest =>
      requests.isEmpty ? null : requests.last;

  /// Injectable [OptimizeRunner]: record then [optimizeArmorCore].
  OptimizeRunner get runner => (ArmorOptimizeRequest request) async {
        requests.add(request);
        return optimizeArmorCore(request);
      };

  void clear() => requests.clear();
}
