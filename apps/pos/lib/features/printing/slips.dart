import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:pos_domain/pos_domain.dart';

import '../sales/format.dart';
import '../sales/sales_controller.dart';

/// سطر في الوصل. [trailing] يطبع على اليسار (عادة السعر).
class SlipRow {
  const SlipRow(this.text,
      {this.trailing, this.size = 26, this.bold = false, this.center = false});
  const SlipRow.rule()
      : text = '--------------------------------',
        trailing = null,
        size = 22,
        bold = false,
        center = true;
  final String text;
  final String? trailing;
  final double size;
  final bool bold, center;
}

String _time(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)}  '
      '${two(t.hour)}:${two(t.minute)}';
}

/// وصل المطبخ: الدور والأصناف والإضافات، دون أسعار.
List<SlipRow> kitchenSlip(Receipt r, DateTime now) => [
      const SlipRow('المطبخ', bold: true, center: true, size: 32),
      SlipRow('دور ${r.queueNumber}', bold: true, center: true, size: 64),
      SlipRow(_time(now), center: true, size: 22),
      const SlipRow.rule(),
      for (final line in r.lines) ...[
        SlipRow('${line.quantity} × ${line.product.name}',
            bold: true, size: 34),
        if (line.modifiers.isNotEmpty)
          SlipRow('  ${line.modifiers.map((m) => m.name).join('، ')}',
              size: 30),
      ],
    ];

List<SlipRow> customerSlip(Receipt r, String restaurant, DateTime now) {
  final cash = r.payment.method == PayMethod.cash;
  String money(Money m) => formatMoney(m);
  return [
    SlipRow(restaurant, bold: true, center: true, size: 36),
    SlipRow('دور ${r.queueNumber}', bold: true, center: true, size: 48),
    SlipRow(_time(now), center: true, size: 22),
    const SlipRow.rule(),
    for (final line in r.lines) ...[
      SlipRow('${line.quantity} × ${line.product.name}',
          trailing: money(line.total)),
      if (line.modifiers.isNotEmpty)
        SlipRow('  ${line.modifiers.map((m) => m.name).join('، ')}', size: 22),
    ],
    const SlipRow.rule(),
    SlipRow('الإجمالي', trailing: '${money(r.total)} ل.س', bold: true, size: 32),
    SlipRow('الدفع', trailing: cash ? 'نقدي' : 'شام كاش'),
    if (cash) ...[
      SlipRow('المستلم', trailing: money(r.payment.received)),
      SlipRow('الباقي', trailing: money(r.change)),
    ],
    const SlipRow('شكراً لزيارتكم', center: true),
  ];
}

/// يرسم الوصل بعرض الطابعة بالنقاط. يعمل دون إنترنت.
Future<ui.Image> renderSlip(List<SlipRow> rows, int width) async {
  const padding = 8.0;
  final inner = width - padding * 2;
  TextPainter painter(String text, SlipRow row, double maxWidth,
          TextAlign align) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: const Color(0xFF000000),
            fontSize: row.size,
            fontWeight: row.bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        textAlign: align,
        textDirection: TextDirection.rtl,
      )..layout(minWidth: maxWidth, maxWidth: maxWidth);

  final laid = <(TextPainter, TextPainter?)>[];
  for (final row in rows) {
    TextPainter? side;
    var sideWidth = 0.0;
    if (row.trailing != null) {
      final measure = painter(row.trailing!, row, inner, TextAlign.left);
      sideWidth = measure.maxIntrinsicWidth.ceilToDouble() + 4;
      measure.dispose();
      side = painter(row.trailing!, row, sideWidth, TextAlign.left);
    }
    laid.add((
      painter(row.text, row, inner - sideWidth,
          row.center ? TextAlign.center : TextAlign.right),
      side,
    ));
  }
  final height = laid.fold(padding * 2 + 24,
      (sum, l) => sum + l.$1.height + 4);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height),
      Paint()..color = const Color(0xFFFFFFFF));
  var y = padding;
  for (final (main, side) in laid) {
    final sideWidth = side?.width ?? 0;
    main.paint(canvas, Offset(padding + sideWidth, y));
    side?.paint(canvas, Offset(padding, y));
    y += main.height + 4;
    main.dispose();
    side?.dispose();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height.ceil());
  picture.dispose();
  return image;
}
