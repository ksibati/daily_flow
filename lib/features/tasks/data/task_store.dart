import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/task.dart';

abstract interface class TaskStore {
  Future<List<Task>> loadTasks();

  Future<void> saveTasks(List<Task> tasks);
}

abstract interface class TaskPreferences {
  Future<String?> getString(String key);

  Future<bool> setString(String key, String value);
}

abstract interface class SecureValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

abstract interface class LegacyTaskPreferences {
  Future<String?> getString(String key);

  Future<bool> remove(String key);
}

class FlutterSecureValueStore implements SecureValueStore {
  FlutterSecureValueStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
            ),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

class SharedPreferencesLegacyTaskPreferences implements LegacyTaskPreferences {
  @override
  Future<String?> getString(String key) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(key);
  }

  @override
  Future<bool> remove(String key) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.remove(key);
  }
}

class SecureTaskPreferences implements TaskPreferences {
  SecureTaskPreferences({
    SecureValueStore? secureStore,
    LegacyTaskPreferences? legacyPreferences,
  }) : _secureStore = secureStore ?? FlutterSecureValueStore(),
       _legacyPreferences =
           legacyPreferences ?? SharedPreferencesLegacyTaskPreferences();

  final SecureValueStore _secureStore;
  final LegacyTaskPreferences _legacyPreferences;

  @override
  Future<String?> getString(String key) async {
    final secureValue = await _secureStore.read(key);
    final legacyValue = await _legacyPreferences.getString(key);
    if (legacyValue == null) return secureValue;

    if (secureValue == null) {
      await _secureStore.write(key, legacyValue);
    }
    final removed = await _legacyPreferences.remove(key);
    if (!removed) {
      throw StateError('تعذر حذف البيانات القديمة غير المشفرة.');
    }
    return secureValue ?? legacyValue;
  }

  @override
  Future<bool> setString(String key, String value) async {
    await _secureStore.write(key, value);
    final legacyValue = await _legacyPreferences.getString(key);
    if (legacyValue != null && !await _legacyPreferences.remove(key)) {
      throw StateError('تعذر حذف البيانات القديمة غير المشفرة.');
    }
    return true;
  }
}

class SharedPreferencesTaskStore implements TaskStore {
  SharedPreferencesTaskStore({TaskPreferences? preferences})
    : _preferences = preferences ?? SecureTaskPreferences();

  static const _storageKey = 'daily_flow.tasks.v1';
  final TaskPreferences _preferences;

  @override
  Future<List<Task>> loadTasks() async {
    final encodedTasks = await _preferences.getString(_storageKey);
    if (encodedTasks == null) return [];

    final decodedTasks = jsonDecode(encodedTasks) as List<Object?>;
    return decodedTasks
        .map((item) => Task.fromJson(item as Map<String, Object?>))
        .toList();
  }

  @override
  Future<void> saveTasks(List<Task> tasks) async {
    final encodedTasks = jsonEncode(
      tasks.map((task) => task.toJson()).toList(),
    );
    final saved = await _preferences.setString(_storageKey, encodedTasks);
    if (!saved) {
      throw StateError('تعذر حفظ المهام في مساحة التخزين المحلية.');
    }
  }
}
