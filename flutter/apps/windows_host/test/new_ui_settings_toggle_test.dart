import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/settings/new_ui_enabled_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryNewUiStore implements NewUiEnabledSettingStore {
  bool? value;
  var saveCount = 0;

  @override
  String get settingPath => 'memory://new_ui_enabled.txt';

  @override
  Future<bool> load() async => value ?? false;

  @override
  Future<void> save(bool enabled) async {
    saveCount += 1;
    value = enabled;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('NewUiEnabledController defaults OFF and persists via store',
      (tester) async {
    final store = _MemoryNewUiStore();
    final controller = NewUiEnabledController(
      storageRoot: StorageRoot(basePath: '/tmp/unused-new-ui'),
      store: store,
    );
    addTearDown(controller.dispose);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.loading, isFalse);
    expect(controller.enabled, isFalse);

    await controller.setEnabled(true);
    expect(controller.enabled, isTrue);
    expect(store.value, isTrue);
    expect(store.saveCount, 1);

    await controller.setEnabled(false);
    expect(controller.enabled, isFalse);
    expect(store.value, isFalse);
    expect(store.saveCount, 2);
    expect(controller.enabled, isNot(equals(true)));
  });
}
