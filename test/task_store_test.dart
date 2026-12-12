import 'package:daily_flow/features/tasks/data/task_store.dart';
import 'package:daily_flow/features/tasks/domain/task.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('يحفظ ويستعيد بيانات المهمة وتصنيفها وموعدها', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final store = SharedPreferencesTaskStore();
    final dueAt = DateTime(2026, 12, 12, 14, 30);
    const task = Task(
      id: 'persistent-task',
      title: 'موعد مهم',
      category: TaskCategory.work,
      reminderEnabled: true,
    );

    await store.saveTasks([task.copyWith(dueAt: dueAt)]);

    final restored = await store.loadTasks();
    expect(restored, hasLength(1));
    expect(restored.single.id, task.id);
    expect(restored.single.title, task.title);
    expect(restored.single.category, task.category);
    expect(restored.single.dueAt, dueAt);
    expect(restored.single.reminderEnabled, isTrue);
  });

  test('يرفض قراءة بيانات JSON التالفة بدل اعتبارها قائمة فارغة', () async {
    final preferences = _MemoryTaskPreferences()
      ..values['daily_flow.tasks.v1'] = '{bad json';
    final store = SharedPreferencesTaskStore(preferences: preferences);

    expect(store.loadTasks(), throwsFormatException);
  });

  test('يبلّغ عن فشل حفظ المهام', () async {
    final store = SharedPreferencesTaskStore(
      preferences: _MemoryTaskPreferences()..shouldFailWrite = true,
    );

    await expectLater(store.saveTasks(const []), throwsA(isA<StateError>()));
  });

  test(
    'ينقل البيانات القديمة إلى التخزين المشفر ويحذف النسخة النصية',
    () async {
      final secureStore = _MemorySecureValueStore();
      final legacyPreferences = _MemoryLegacyTaskPreferences()
        ..values['daily_flow.tasks.v1'] = '[{"id":"old"}]';
      final preferences = SecureTaskPreferences(
        secureStore: secureStore,
        legacyPreferences: legacyPreferences,
      );

      expect(
        await preferences.getString('daily_flow.tasks.v1'),
        '[{"id":"old"}]',
      );
      expect(secureStore.values['daily_flow.tasks.v1'], '[{"id":"old"}]');
      expect(legacyPreferences.values, isEmpty);
    },
  );

  test('يبقي البيانات القديمة إذا فشل تشفيرها أثناء الترحيل', () async {
    final secureStore = _MemorySecureValueStore()..shouldFailWrite = true;
    final legacyPreferences = _MemoryLegacyTaskPreferences()
      ..values['daily_flow.tasks.v1'] = 'legacy tasks';
    final preferences = SecureTaskPreferences(
      secureStore: secureStore,
      legacyPreferences: legacyPreferences,
    );

    await expectLater(
      preferences.getString('daily_flow.tasks.v1'),
      throwsA(isA<StateError>()),
    );
    expect(legacyPreferences.values['daily_flow.tasks.v1'], 'legacy tasks');
  });
}

class _MemoryTaskPreferences implements TaskPreferences {
  final Map<String, String> values = {};
  bool shouldFailWrite = false;

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<bool> setString(String key, String value) async {
    if (shouldFailWrite) return false;
    values[key] = value;
    return true;
  }
}

class _MemorySecureValueStore implements SecureValueStore {
  final Map<String, String> values = {};
  bool shouldFailWrite = false;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    if (shouldFailWrite) throw StateError('secure write failed');
    values[key] = value;
  }
}

class _MemoryLegacyTaskPreferences implements LegacyTaskPreferences {
  final Map<String, String> values = {};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<bool> remove(String key) async => values.remove(key) != null;
}
