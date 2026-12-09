import 'dart:async';

import 'package:destiny2_windows_host/new_ui/apply/shared_retryable_load.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'a second caller waiting on an in-flight manifest bucket load receives '
      'the loaded map, not an empty map', () async {
    final load = SharedRetryableLoad<Map<int, int>>(
      isSuccess: (m) => m.isNotEmpty,
    );
    var started = 0;
    final gate = Completer<void>();

    Future<Map<int, int>> slowLoad() async {
      started += 1;
      await gate.future;
      return const {201: 1498876634};
    }

    final first = load.ensure(slowLoad);
    // Second caller while first is in flight — must share, not early-empty.
    final second = load.ensure(slowLoad);
    expect(load.isLoading, isTrue);
    expect(started, 1);

    gate.complete();
    final a = await first;
    final b = await second;
    expect(a, {201: 1498876634});
    expect(b, {201: 1498876634});
    expect(load.value, {201: 1498876634});
    expect(started, 1);
  });

  test(
      'a failed manifest bucket load can be retried by a later call',
      () async {
    final load = SharedRetryableLoad<Map<int, int>>(
      isSuccess: (m) => m.isNotEmpty,
    );
    var attempts = 0;

    final first = await load.ensure(() async {
      attempts += 1;
      throw StateError('manifest missing');
    });
    expect(first, isNull);
    expect(load.value, isNull);
    expect(attempts, 1);

    final second = await load.ensure(() async {
      attempts += 1;
      return const {880001: 1498876634};
    });
    expect(second, {880001: 1498876634});
    expect(load.value, {880001: 1498876634});
    expect(attempts, 2);

    // Empty map also leaves room for a later retry.
    final emptyLoad = SharedRetryableLoad<Map<int, int>>(
      isSuccess: (m) => m.isNotEmpty,
    );
    expect(await emptyLoad.ensure(() async => const {}), isNull);
    expect(
      await emptyLoad.ensure(() async => const {1: 3448274439}),
      {1: 3448274439},
    );
  });
}
