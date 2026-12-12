import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';

class SettingsDialog extends StatelessWidget {
  static const String _appVersion = String.fromEnvironment(
    'FLUTTER_BUILD_NAME',
    defaultValue: '1.0.0',
  );

  const SettingsDialog({
    required this.controller,
    required this.onPersonalizedReminderChanged,
    super.key,
  });

  final AppSettingsController controller;
  final Future<void> Function() onPersonalizedReminderChanged;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        return AlertDialog(
          title: const Text('الإعدادات'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (controller.loadError != null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'تعذر تحميل إعدادات سابقة؛ يمكنك تغييرها وحفظها مجددًا.',
                      ),
                    ),
                  DropdownButtonFormField<ThemeMode>(
                    key: ValueKey(settings.themeMode),
                    initialValue: settings.themeMode,
                    decoration: const InputDecoration(
                      labelText: 'مظهر التطبيق',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('حسب الجهاز'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('فاتح'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('داكن'),
                      ),
                    ],
                    onChanged: (mode) {
                      if (mode != null) {
                        _update(context, settings.copyWith(themeMode: mode));
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<AppWeekStart>(
                    key: ValueKey(settings.weekStart),
                    initialValue: settings.weekStart,
                    decoration: const InputDecoration(
                      labelText: 'بداية الأسبوع',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: AppWeekStart.sunday,
                        child: Text('الأحد'),
                      ),
                      DropdownMenuItem(
                        value: AppWeekStart.monday,
                        child: Text('الاثنين'),
                      ),
                    ],
                    onChanged: (weekStart) {
                      if (weekStart != null) {
                        _update(
                          context,
                          settings.copyWith(weekStart: weekStart),
                        );
                      }
                    },
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تفعيل التذكير افتراضيًا'),
                    subtitle: const Text(
                      'يُفعّل تلقائيًا عند اختيار موعد لمهمة جديدة.',
                    ),
                    value: settings.defaultReminderEnabled,
                    onChanged: (enabled) => _update(
                      context,
                      settings.copyWith(defaultReminderEnabled: enabled),
                    ),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إظهار الاسم وتفاصيل المهمة في التذكير'),
                    subtitle: const Text(
                      'مخفية افتراضيًا لحماية خصوصيتك على شاشة القفل.',
                    ),
                    value: settings.showPersonalizedReminder,
                    onChanged: (enabled) => _update(
                      context,
                      settings.copyWith(showPersonalizedReminder: enabled),
                      afterSave: onPersonalizedReminderChanged,
                    ),
                  ),
                  const Divider(height: 32),
                  Text(
                    'عن التطبيق',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  _infoRow(
                    context,
                    icon: Icons.info_outline,
                    label: 'إصدار التطبيق',
                    value: _appVersion,
                  ),
                  _infoRow(
                    context,
                    icon: Icons.business_outlined,
                    label: 'الشركة المطوّرة',
                    value: 'Aura Solutions',
                  ),
                  _infoRow(
                    context,
                    icon: Icons.email_outlined,
                    label: 'البريد الإلكتروني',
                    value: 'mr.mohammad.ksibati@gmail.com',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إغلاق'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _update(
    BuildContext context,
    AppSettings settings, {
    Future<void> Function()? afterSave,
  }) async {
    try {
      await controller.update(settings);
      await afterSave?.call();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ الإعداد. حاول مرة أخرى.')),
        );
      }
    }
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelMedium),
                const SizedBox(height: 2),
                SelectableText(value, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
