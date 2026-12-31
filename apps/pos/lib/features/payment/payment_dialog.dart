import 'package:flutter/material.dart';
import 'package:pos_domain/pos_domain.dart';

import '../sales/format.dart';
import '../sales/sales_controller.dart';

class PaymentDialog extends StatefulWidget {
  const PaymentDialog(this.sales, {super.key});
  final SalesController sales;

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  late final Money _total = widget.sales.total;
  late final _received =
      TextEditingController(text: '${(_total.minor + 99) ~/ 100}');
  final _reference = TextEditingController();
  PayMethod _method = PayMethod.cash;

  /// أول ضغطة على لوحة الأرقام تستبدل المبلغ المقترح.
  bool _fresh = true;
  String? _error;

  @override
  void dispose() {
    _received.dispose();
    _reference.dispose();
    super.dispose();
  }

  Money? get _cash => parsePounds(_received.text);

  bool get _valid {
    if (_method == PayMethod.shamCash) return true;
    final cash = _cash;
    return cash != null && !(cash < _total);
  }

  /// المبلغ بالضبط ثم أقرب مضاعفات 500 و1000.
  List<int> get _quick {
    final exact = (_total.minor + 99) ~/ 100;
    int up(int step) => (exact + step - 1) ~/ step * step;
    return {exact, up(500), up(1000), up(1000) + 1000}.toList();
  }

  void _press(String key) => setState(() {
        final old = _received.text;
        if (key == '⌫') {
          _received.text = old.isEmpty ? '' : old.substring(0, old.length - 1);
        } else if (key == 'C') {
          _received.text = '';
        } else {
          final next = (_fresh ? '' : old) + key;
          if (next.length <= 12) _received.text = next;
        }
        _fresh = false;
      });

  Widget _keypad() => Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
            ['C', '0', '⌫'],
            ['00', '000'],
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                for (final key in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: OutlinedButton(
                          onPressed: () => _press(key), child: Text(key)),
                    ),
                  ),
              ]),
            ),
        ]),
      );

  void _confirm() {
    if (!_valid) return;
    final reference = _reference.text.trim();
    try {
      final receipt = widget.sales.pay(_method == PayMethod.cash
          ? PaymentInput(_method, received: _cash!)
          : PaymentInput(_method,
              received: _total,
              reference: reference.isEmpty ? null : reference));
      Navigator.of(context).pop(receipt);
    } catch (error) {
      setState(() => _error = 'لم يحفظ الطلب: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cash = _cash;
    return AlertDialog(
      scrollable: true,
      title: Text('المطلوب: ${formatMoney(_total)} ل.س'),
      content: SizedBox(
        width: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (method, label) in const [
                (PayMethod.cash, 'نقدي'),
                (PayMethod.shamCash, 'شام كاش'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _method == method,
                  onSelected: (_) => setState(() => _method = method),
                ),
            ]),
            const SizedBox(height: 16),
            if (_method == PayMethod.cash) ...[
              TextField(
                controller: _received,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'المبلغ المستلم', border: OutlineInputBorder()),
                onChanged: (_) => setState(() => _fresh = false),
                onSubmitted: (_) => _confirm(),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final amount in _quick)
                  ActionChip(
                    label: Text(formatMoney(Money.pounds(amount))),
                    onPressed: () => setState(() {
                      _received.text = '$amount';
                      _fresh = true;
                    }),
                  ),
              ]),
              const SizedBox(height: 12),
              Text(
                cash == null || cash < _total
                    ? 'المبلغ ناقص'
                    : 'الباقي: ${formatMoney(cash - _total)} ل.س',
                style: text.titleLarge,
              ),
              const SizedBox(height: 8),
              _keypad(),
            ] else ...[
              const Text('تأكد من وصول المبلغ في تطبيق شام كاش قبل التأكيد.'),
              const SizedBox(height: 8),
              TextField(
                controller: _reference,
                decoration: const InputDecoration(
                    labelText: 'رقم العملية (اختياري)',
                    border: OutlineInputBorder()),
              ),
            ],
            if (_error != null)
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('رجوع'),
        ),
        FilledButton(
          onPressed: _valid ? _confirm : null,
          child: const Text('تأكيد الدفع'),
        ),
      ],
    );
  }
}
