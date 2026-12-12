import 'package:daily_flow/features/settings/app_settings.dart';
import 'package:daily_flow/features/tasks/data/task_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('يحفظ ويستعيد إعدادات المظهر والأسبوع والتذكير', () async {
    final preferences = _MemoryTaskPreferences();
    final store = SharedPreferencesAppSettingsStore(preferences: preferences);
    const settings = AppSettings(
      themeMode: ThemeMode.light,
      weekStart: AppWeekStart.monday,
      defaultReminderEnabled: true,
      userName: 'سارة',
      showPersonalizedReminder: true,
    );

    await store.save(settings);

    final restored = await store.load();
    expect(restored.themeMode, settings.themeMode);
    expect(restored.weekStart, settings.weekStart);
    expect(restored.defaultReminderEnabled, settings.defaultReminderEnabled);
    expect(restored.userName, settings.userName);
    expect(
      restored.showPersonalizedReminder,
      settings.showPersonalizedReminder,
    );
  });

  test('يغيّر أول يوم في تقويم اختيار التاريخ حسب الإعداد', () {
    const sundayFirst = AppCalendarDelegate(AppWeekStart.sunday);
    const mondayFirst = AppCalendarDelegate(AppWeekStart.monday);
    final localizations = _TestMaterialLocalizations();

    expect(sundayFirst.firstDayOffset(2026, 1, localizations), 4);
    expect(mondayFirst.firstDayOffset(2026, 1, localizations), 3);
  });
}

class _MemoryTaskPreferences implements TaskPreferences {
  final Map<String, String> values = {};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<bool> setString(String key, String value) async {
    values[key] = value;
    return true;
  }
}

class _TestMaterialLocalizations implements MaterialLocalizations {
  @override
  int get firstDayOfWeekIndex => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
