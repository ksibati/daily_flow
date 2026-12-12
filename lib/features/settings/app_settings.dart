import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../tasks/data/task_store.dart';

enum AppWeekStart { sunday, monday }

class AppCalendarDelegate extends GregorianCalendarDelegate {
  const AppCalendarDelegate(this.weekStart);

  final AppWeekStart weekStart;

  @override
  int firstDayOffset(int year, int month, MaterialLocalizations localizations) {
    final firstWeekday = weekStart == AppWeekStart.sunday
        ? DateTime.sunday
        : DateTime.monday;
    return (DateTime(year, month).weekday - firstWeekday) %
        DateTime.daysPerWeek;
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.weekStart = AppWeekStart.sunday,
    this.defaultReminderEnabled = false,
    this.userName,
    this.showPersonalizedReminder = false,
  });

  final ThemeMode themeMode;
  final AppWeekStart weekStart;
  final bool defaultReminderEnabled;
  final String? userName;
  final bool showPersonalizedReminder;

  AppSettings copyWith({
    ThemeMode? themeMode,
    AppWeekStart? weekStart,
    bool? defaultReminderEnabled,
    String? userName,
    bool? showPersonalizedReminder,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      weekStart: weekStart ?? this.weekStart,
      defaultReminderEnabled:
          defaultReminderEnabled ?? this.defaultReminderEnabled,
      userName: userName ?? this.userName,
      showPersonalizedReminder:
          showPersonalizedReminder ?? this.showPersonalizedReminder,
    );
  }

  Map<String, Object?> toJson() => {
    'themeMode': themeMode.name,
    'weekStart': weekStart.name,
    'defaultReminderEnabled': defaultReminderEnabled,
    'userName': userName,
    'showPersonalizedReminder': showPersonalizedReminder,
  };

  factory AppSettings.fromJson(Map<String, Object?> json) {
    return AppSettings(
      themeMode: ThemeMode.values.byName(
        json['themeMode'] as String? ?? ThemeMode.dark.name,
      ),
      weekStart: AppWeekStart.values.byName(
        json['weekStart'] as String? ?? AppWeekStart.sunday.name,
      ),
      defaultReminderEnabled: json['defaultReminderEnabled'] as bool? ?? false,
      userName: json['userName'] as String?,
      showPersonalizedReminder:
          json['showPersonalizedReminder'] as bool? ?? false,
    );
  }
}

abstract interface class AppSettingsStore {
  Future<AppSettings> load();

  Future<void> save(AppSettings settings);
}

class SharedPreferencesAppSettingsStore implements AppSettingsStore {
  SharedPreferencesAppSettingsStore({TaskPreferences? preferences})
    : _preferences = preferences ?? SecureTaskPreferences();

  static const _key = 'daily_flow.settings.v1';
  final TaskPreferences _preferences;

  @override
  Future<AppSettings> load() async {
    final encoded = await _preferences.getString(_key);
    if (encoded == null) return const AppSettings();
    final json = jsonDecode(encoded);
    if (json is! Map<String, Object?>) {
      throw const FormatException('إعدادات التطبيق المخزنة غير صالحة.');
    }
    return AppSettings.fromJson(json);
  }

  @override
  Future<void> save(AppSettings settings) async {
    final saved = await _preferences.setString(
      _key,
      jsonEncode(settings.toJson()),
    );
    if (!saved) throw StateError('تعذر حفظ إعدادات التطبيق.');
  }
}

class AppSettingsController extends ChangeNotifier {
  AppSettingsController({required this._store});

  final AppSettingsStore _store;
  AppSettings _settings = const AppSettings();
  Object? _loadError;
  bool _isLoading = false;

  AppSettings get settings => _settings;
  Object? get loadError => _loadError;
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      _settings = await _store.load();
    } catch (error) {
      _loadError = error;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void continueWithDefaults() {
    _settings = const AppSettings();
    _loadError = null;
    notifyListeners();
  }

  Future<void> update(AppSettings settings) async {
    await _store.save(settings);
    _settings = settings;
    _loadError = null;
    notifyListeners();
  }
}
