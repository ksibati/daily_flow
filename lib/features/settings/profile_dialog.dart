import 'package:material_ui/material_ui.dart';

class ProfileDialog extends StatefulWidget {
  const ProfileDialog({
    required this.initialName,
    required this.isFirstRun,
    required this.onSave,
    super.key,
  });

  final String initialName;
  final bool isFirstRun;
  final Future<void> Function(String name) onSave;

  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> {
  late final TextEditingController _nameController;
  bool _isSaving = false;
  bool _allowPop = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop || (!widget.isFirstRun && !_isSaving),
      child: AlertDialog(
        title: Text(widget.isFirstRun ? 'مرحبًا بك' : 'الملف الشخصي'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.isFirstRun
                    ? 'ما الاسم الذي تفضّل أن نناديك به؟'
                    : 'يمكنك تعديل الاسم الذي يظهر في ملفك وتذكيراتك.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                autofocus: true,
                maxLength: 40,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'الاسم',
                  hintText: 'اكتب اسمك',
                ),
                onSubmitted: (_) => _save(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 4),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (!widget.isFirstRun)
            TextButton(
              onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.isFirstRun ? 'متابعة' : 'حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'اكتب اسمًا للمتابعة.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.onSave(name);
      if (mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = 'تعذر حفظ الاسم. حاول مرة أخرى.';
        });
      }
    }
  }
}
