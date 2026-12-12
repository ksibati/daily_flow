import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/settings/app_settings.dart';
import 'features/tasks/data/task_reminder_service.dart';
import 'features/tasks/data/task_store.dart';

class DailyFlowApp extends StatefulWidget {
  const DailyFlowApp({
    super.key,
    this.taskStore,
    this.reminderService,
    this.settingsController,
  });

  final TaskStore? taskStore;
  final TaskReminderService? reminderService;
  final AppSettingsController? settingsController;

  @override
  State<DailyFlowApp> createState() => _DailyFlowAppState();
}

class _DailyFlowAppState extends State<DailyFlowApp> {
  late final AppSettingsController _settingsController;
  late final bool _ownsSettingsController;

  @override
  void initState() {
    super.initState();
    _ownsSettingsController = widget.settingsController == null;
    _settingsController =
        widget.settingsController ??
        AppSettingsController(store: SharedPreferencesAppSettingsStore());
    _settingsController.load();
  }

  @override
  void dispose() {
    if (_ownsSettingsController) _settingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settingsController,
      builder: (context, _) => MaterialApp(
        title: 'مساري اليومي',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: _settingsController.settings.themeMode,
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: _settingsController.isLoading
            ? const _SettingsLoadingScreen()
            : _settingsController.loadError != null
            ? _SettingsLoadErrorScreen(
                onRetry: _settingsController.load,
                onContinue: _settingsController.continueWithDefaults,
              )
            : HomeScreen(
                taskStore: widget.taskStore ?? SharedPreferencesTaskStore(),
                reminderService:
                    widget.reminderService ?? LocalTaskReminderService(),
                settingsController: _settingsController,
              ),
      ),
    );
  }
}

class _SettingsLoadingScreen extends StatelessWidget {
  const _SettingsLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('جارٍ تحميل الإعدادات...'),
          ],
        ),
      ),
    );
  }
}

class _SettingsLoadErrorScreen extends StatelessWidget {
  const _SettingsLoadErrorScreen({
    required this.onRetry,
    required this.onContinue,
  });

  final Future<void> Function() onRetry;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.settings_outlined, size: 40),
                const SizedBox(height: 16),
                Text(
                  'تعذر تحميل الإعدادات المحفوظة.',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'يمكنك المحاولة مجددًا أو المتابعة باستخدام الإعدادات '
                  'الافتراضية.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => onRetry(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة المحاولة'),
                ),
                TextButton(
                  onPressed: onContinue,
                  child: const Text('المتابعة بالإعدادات الافتراضية'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
