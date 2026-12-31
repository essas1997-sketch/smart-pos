import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pos_data/pos_data.dart';

/// للمدير: نسخ الآن، مجلد إضافي، واسترجاع.
class BackupScreen extends StatefulWidget {
  const BackupScreen(this.backups, {super.key});
  final BackupService backups;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  late final _folder =
      TextEditingController(text: widget.backups.extraFolder);
  String? _message;

  @override
  void dispose() {
    _folder.dispose();
    super.dispose();
  }

  void _backup() {
    String message;
    try {
      widget.backups.extraFolder = _folder.text;
      message = widget.backups.backup().warning ?? 'تم النسخ';
    } catch (error) {
      message = 'تعذر النسخ: $error';
    }
    setState(() => _message = message);
  }

  Future<void> _restore(File file, String label) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('استرجاع هذه النسخة؟'),
        content: Text('كل ما سجل بعد $label لن يظهر بعد الاسترجاع.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('رجوع')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('استرجاع')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    String message;
    try {
      widget.backups.stageRestore(file);
      message = 'أغلق البرنامج وافتحه من جديد ليتم الاسترجاع';
    } catch (error) {
      message = 'تعذر الاسترجاع: $error';
    }
    setState(() => _message = message);
  }

  /// smart_pos-20270101-093000123.db تعرض 2027-01-01 09:30
  String _label(File file) {
    final name = file.uri.pathSegments.last;
    return '${name.substring(10, 14)}-${name.substring(14, 16)}-'
        '${name.substring(16, 18)} ${name.substring(19, 21)}:'
        '${name.substring(21, 23)}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('النسخ الاحتياطي')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('تؤخذ نسخة عند فتح البرنامج وعند إغلاق الوردية.'),
            const SizedBox(height: 12),
            TextField(
              controller: _folder,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                  labelText: 'مجلد إضافي على فلاشة (اختياري)',
                  hintText: r'E:\SmartPOS'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _backup,
              icon: const Icon(Icons.save),
              label: const Text('حفظ ونسخ الآن'),
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message!),
              ),
            const Divider(height: 32),
            for (final file in widget.backups.list())
              ListTile(
                leading: const Icon(Icons.history),
                title: Text(_label(file)),
                trailing: TextButton(
                  onPressed: () => _restore(file, _label(file)),
                  child: const Text('استرجاع'),
                ),
              ),
          ],
        ),
      );
}
