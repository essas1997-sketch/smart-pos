import 'package:flutter/material.dart';
import 'package:pos_domain/pos_domain.dart';

import '../auth/auth_screens.dart';
import '../sales/format.dart';

String _time(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} '
      '${two(t.hour)}:${two(t.minute)}';
}

class MoneyField extends StatelessWidget {
  const MoneyField(this.controller, this.label, {super.key});
  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder()),
      );
}

class OpenShiftScreen extends StatefulWidget {
  const OpenShiftScreen(this.shifts,
      {required this.onDone, required this.onLogout, super.key});
  final ShiftRepository shifts;
  final VoidCallback onDone, onLogout;

  @override
  State<OpenShiftScreen> createState() => _OpenShiftScreenState();
}

class _OpenShiftScreenState extends State<OpenShiftScreen> {
  final _float = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  void _open() {
    final amount = parsePounds(_float.text);
    if (amount == null) {
      setState(() => _error = 'اكتب المبلغ الموجود بالصندوق (أو 0)');
      return;
    }
    widget.shifts.openShift(amount);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => CenteredPage(children: [
        MoneyField(_float, 'المبلغ بالصندوق'),
        const SizedBox(height: 12),
        if (_error != null) Text(_error!),
        FilledButton(onPressed: _open, child: const Text('فتح الوردية')),
        TextButton(
            onPressed: widget.onLogout, child: const Text('تسجيل خروج')),
      ]);
}

class ZReportView extends StatelessWidget {
  const ZReportView(this.report, {super.key});
  final ZReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    Widget row(String label, String value) => Row(children: [
          Expanded(child: Text(label)),
          Text(value),
        ]);
    String money(Money m) => formatMoney(m);
    final difference = r.difference;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('تقرير Z رقم ${r.sequence}',
            style: Theme.of(context).textTheme.titleLarge),
        row('من', _time(r.openedAt)),
        row('إلى', _time(r.closedAt)),
        const Divider(),
        row('عدد الطلبات', '${r.orderCount}'),
        row('مبيعات نقدي', money(r.cashSales)),
        row('مبيعات شام كاش', money(r.shamCashSales)),
        row('مجموع المبيعات', money(r.totalSales)),
        const Divider(),
        row('رصيد الافتتاح', money(r.openingFloat)),
        row('إيداعات', money(r.payIn)),
        row('مصاريف', money(r.payOut)),
        row('المتوقع بالصندوق', money(r.expected)),
        row('الموجود فعلاً', money(r.counted)),
        row(
          difference.isNegative ? 'نقص' : 'زيادة',
          money(difference.isNegative ? -difference : difference),
        ),
      ],
    );
  }
}

class ShiftScreen extends StatefulWidget {
  const ShiftScreen(this.shifts, {this.tools = const [], super.key});
  final ShiftRepository shifts;

  /// أزرار يراها المدير فقط.
  final List<Widget> tools;

  @override
  State<ShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends State<ShiftScreen> {
  final _counted = TextEditingController();
  String? _error;

  ShiftRepository get shifts => widget.shifts;
  bool get _manager => shifts.role == UserRole.manager;

  @override
  void dispose() {
    _counted.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    final counted = parsePounds(_counted.text);
    if (counted == null) {
      setState(() => _error = 'عد الصندوق واكتب المبلغ');
      return;
    }
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إغلاق الوردية؟'),
        content: Text('الموجود بالصندوق: ${formatMoney(counted)} ل.س'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('رجوع')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إغلاق')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final report = shifts.closeShift(counted);
    // الكاشير يجرد دون أن يرى المتوقع.
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        scrollable: true,
        content: SizedBox(
          width: 340,
          child: _manager
              ? ZReportView(report)
              : Text('أغلقت الوردية. تقرير Z رقم ${report.sequence} '
                  'محفوظ للمدير.'),
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('تم')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _move({required bool isOut}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CashMovementDialog(shifts, isOut: isOut),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم التسجيل')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final shift = shifts.currentShift();
    final reports = _manager ? shifts.reports() : const <ZReport>[];
    return Scaffold(
      appBar: AppBar(title: const Text('الوردية')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_manager && widget.tools.isNotEmpty) ...[
            Wrap(spacing: 8, runSpacing: 8, children: widget.tools),
            const Divider(height: 32),
          ],
          if (shift != null) ...[
            Text('مفتوحة منذ ${_time(shift.openedAt)}'),
            const SizedBox(height: 12),
            if (_manager)
              Wrap(spacing: 8, children: [
                OutlinedButton(
                    onPressed: () => _move(isOut: true),
                    child: const Text('تسجيل مصروف')),
                OutlinedButton(
                    onPressed: () => _move(isOut: false),
                    child: const Text('إيداع بالصندوق')),
              ]),
            const SizedBox(height: 16),
            MoneyField(_counted, 'النقد الموجود بالصندوق'),
            if (_error != null) Text(_error!),
            const SizedBox(height: 8),
            FilledButton(
                onPressed: _close, child: const Text('إغلاق الوردية')),
          ],
          if (reports.isNotEmpty) const Divider(height: 32),
          for (final report in reports)
            ExpansionTile(
              title: Text('تقرير Z رقم ${report.sequence}'),
              subtitle: Text('${_time(report.closedAt)} · '
                  '${formatMoney(report.totalSales)} ل.س'),
              childrenPadding: const EdgeInsets.all(16),
              children: [ZReportView(report)],
            ),
        ],
      ),
    );
  }
}

class _CashMovementDialog extends StatefulWidget {
  const _CashMovementDialog(this.shifts, {required this.isOut});
  final ShiftRepository shifts;
  final bool isOut;

  @override
  State<_CashMovementDialog> createState() => _CashMovementDialogState();
}

class _CashMovementDialogState extends State<_CashMovementDialog> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final amount = parsePounds(_amount.text);
    if (amount == null ||
        !(amount > Money.zero) ||
        _reason.text.trim().isEmpty) {
      setState(() => _error = 'اكتب المبلغ والسبب');
      return;
    }
    widget.shifts
        .addCashMovement(amount, _reason.text, isOut: widget.isOut);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.isOut ? 'مصروف' : 'إيداع'),
        content: Column(children: [
          MoneyField(_amount, 'المبلغ'),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            decoration: const InputDecoration(
                labelText: 'السبب', border: OutlineInputBorder()),
          ),
          if (_error != null) Text(_error!),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('رجوع')),
          FilledButton(onPressed: _save, child: const Text('حفظ')),
        ],
      );
}
