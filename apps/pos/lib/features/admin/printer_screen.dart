import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pos_application/pos_application.dart';
import 'package:pos_domain/pos_domain.dart';

import 'admin.dart';

class PrinterScreen extends StatefulWidget {
  const PrinterScreen(this.admin, {super.key});
  final Admin admin;

  @override
  State<PrinterScreen> createState() => _PrinterScreenState();
}

class _PrinterScreenState extends State<PrinterScreen> {
  late final PrintSettings _saved = widget.admin.settings.loadSettings();
  late final _name = TextEditingController(text: _saved.restaurantName);
  late final _host = TextEditingController(text: _saved.host);
  late PrinterMode _mode = _saved.mode;
  late String _printer = _saved.printerName;
  late int _paper = _saved.paperMm;
  List<String> _printers = const [];
  String? _message;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) _loadPrinters();
  }

  Future<void> _loadPrinters() async {
    try {
      final found = await widget.admin.printer.windowsPrinters();
      if (mounted) setState(() => _printers = found);
    } catch (error) {
      if (mounted) setState(() => _message = 'تعذر قراءة الطابعات: $error');
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _host.dispose();
    super.dispose();
  }

  PrintSettings get _current => PrintSettings(
        restaurantName:
            _name.text.trim().isEmpty ? 'مطعمي' : _name.text.trim(),
        mode: _mode,
        host: normalize(_host.text),
        printerName: _printer,
        paperMm: _paper,
      );

  void _save() {
    widget.admin.settings.saveSettings(_current);
    setState(() => _message = 'تم الحفظ');
  }

  Future<void> _test() async {
    _save();
    setState(() => _message = 'جاري الإرسال...');
    try {
      await widget.admin.printer.printTest(_current);
      if (mounted) setState(() => _message = 'أرسلت إلى الطابعة');
    } catch (error) {
      if (mounted) setState(() => _message = 'فشلت الطباعة: $error');
    }
  }

  Widget _chips<T>(Map<T, String> options, T selected, ValueChanged<T> pick) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final option in options.entries)
          ChoiceChip(
            label: Text(option.value),
            selected: selected == option.key,
            onSelected: (_) => setState(() => pick(option.key)),
          ),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المحل والطابعة')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                  labelText: 'اسم المطعم على الوصل',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            const Text('توصيل الطابعة'),
            _chips<PrinterMode>({
              PrinterMode.none: 'بدون طباعة',
              if (Platform.isWindows) PrinterMode.windows: 'USB (طابعة Windows)',
              PrinterMode.network: 'شبكة (IP)',
            }, _mode, (v) => _mode = v),
            const SizedBox(height: 16),
            if (_mode == PrinterMode.windows) ...[
              if (_printers.isEmpty)
                const Text('لا توجد طابعات معرفة في Windows'),
              _chips<String>(
                  {for (final p in _printers) p: p}, _printer,
                  (v) => _printer = v),
            ],
            if (_mode == PrinterMode.network)
              TextField(
                controller: _host,
                decoration: const InputDecoration(
                    labelText: 'عنوان IP للطابعة',
                    hintText: '192.168.1.50',
                    border: OutlineInputBorder()),
              ),
            const SizedBox(height: 16),
            const Text('عرض الورق'),
            _chips<int>({80: '80 مم', 58: '58 مم'}, _paper, (v) => _paper = v),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('حفظ')),
            if (_mode != PrinterMode.none)
              OutlinedButton(
                  onPressed: _test, child: const Text('طباعة تجريبية')),
            if (_message != null) Text(_message!),
          ],
        ),
      );
}
