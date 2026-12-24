import 'package:flutter/material.dart';
import 'package:pos_domain/pos_domain.dart';

import '../sales/format.dart';
import '../sales/sales_controller.dart';

/// معاينة الوصل. الطباعة تضاف عند توفر الطابعة.
class ReceiptDialog extends StatelessWidget {
  const ReceiptDialog(this.receipt, {this.onReprint, super.key});
  final Receipt receipt;
  final VoidCallback? onReprint;

  Widget _row(String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Text(value),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final cash = receipt.payment.method == PayMethod.cash;
    return AlertDialog(
      scrollable: true,
      content: SizedBox(
        width: 320,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // خلفية بيضاء ليظهر اللوغو في الوضع الليلي.
            ColoredBox(
              color: Colors.white,
              child: Image.asset('assets/branding/logo.png', height: 110),
            ),
            const SizedBox(height: 8),
            Text('دور رقم ${receipt.queueNumber}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium),
            const Divider(),
            for (final line in receipt.lines) ...[
              _row('${line.quantity} × ${line.product.name}',
                  formatMoney(line.total)),
              if (line.modifiers.isNotEmpty)
                Text(line.modifiers.map((m) => m.name).join('، '),
                    style: Theme.of(context).textTheme.bodySmall),
            ],
            const Divider(),
            _row('الإجمالي', '${formatMoney(receipt.total)} ل.س'),
            _row('طريقة الدفع', cash ? 'نقدي' : 'شام كاش'),
            if (cash) ...[
              _row('المستلم', formatMoney(receipt.payment.received)),
              _row('الباقي', formatMoney(receipt.change)),
            ],
          ],
        ),
      ),
      actions: [
        if (onReprint != null)
          TextButton(
              onPressed: onReprint, child: const Text('إعادة الطباعة')),
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('طلب جديد'),
        ),
      ],
    );
  }
}
