/// Shared out-path guard for private benchmark writers (DBD-45).
///
/// Refuses: Windows dest drives (D:/E:/Z:), symlink / dangling-symlink outs,
/// and in-repo paths when inventory mode is on.
library;

import 'dart:io';

final _destDriveRe = RegExp(r'(?<![A-Za-z])[DdEeZz]:[\\/]');

/// Thrown when [assertSafeBenchmarkOutPath] refuses an out path.
class BenchmarkOutGuardException implements Exception {
  BenchmarkOutGuardException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Fail closed before creating/writing [outPath].
///
/// When [inventorySet] is true, also refuses paths that resolve inside the
/// monorepo that contains [packageRoot] (cwd = flutter/packages/domain).
void assertSafeBenchmarkOutPath({
  required String outPath,
  required Directory packageRoot,
  required bool inventorySet,
  String envName = 'CREATOR_BENCHMARK_OUT',
}) {
  final trimmed = outPath.trim();
  if (trimmed.isEmpty) {
    throw BenchmarkOutGuardException('Refusing empty $envName');
  }
  if (_destDriveRe.hasMatch(trimmed)) {
    throw BenchmarkOutGuardException(
      'Refusing $envName on dest drive (D:/E:/Z:): $trimmed',
    );
  }

  final abs = File(trimmed).absolute.path;
  final type = FileSystemEntity.typeSync(abs, followLinks: false);
  if (type == FileSystemEntityType.link) {
    try {
      Link(abs).resolveSymbolicLinksSync();
    } catch (_) {
      throw BenchmarkOutGuardException(
        'Refusing $envName via dangling symlink: $trimmed',
      );
    }
    throw BenchmarkOutGuardException(
      'Refusing $envName via symlink: $trimmed',
    );
  }

  // Parent symlink escape (path may not exist yet).
  final parent = Directory(abs).parent;
  if (parent.existsSync()) {
    final parentType =
        FileSystemEntity.typeSync(parent.path, followLinks: false);
    if (parentType == FileSystemEntityType.link) {
      throw BenchmarkOutGuardException(
        'Refusing $envName via parent symlink: $trimmed',
      );
    }
  }

  if (inventorySet && isPathInsideRepo(abs, packageRoot)) {
    throw BenchmarkOutGuardException(
      'Refusing in-repo $envName while inventory is set: $trimmed',
    );
  }
}

/// True when [path] resolves inside the monorepo that contains [packageRoot].
///
/// When [path] does not exist yet, realpath the parent and append the basename.
bool isPathInsideRepo(String path, Directory packageRoot) {
  final repoRoot = packageRoot.uri.resolve('../../..').toFilePath();
  final repo = Directory(repoRoot).resolveSymbolicLinksSync();
  final resolved = _resolveExistingOrParent(path);
  final sep = Platform.pathSeparator;
  final normRepo = repo.endsWith(sep) ? repo : '$repo$sep';
  final normOut = resolved.endsWith(sep) ? resolved : '$resolved$sep';
  return normOut == normRepo || normOut.startsWith(normRepo);
}

String _resolveExistingOrParent(String path) {
  try {
    return Directory(path).resolveSymbolicLinksSync();
  } catch (_) {
    // Path may not exist yet — realpath parent + basename.
  }
  final entity = File(path);
  final abs = entity.absolute.path;
  final parent = Directory(abs).parent;
  final name = abs.split(Platform.pathSeparator).last;
  try {
    final realParent = parent.resolveSymbolicLinksSync();
    return '$realParent${Platform.pathSeparator}$name';
  } catch (_) {
    return abs;
  }
}
