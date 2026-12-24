import 'dart:ui' as ui;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pos_domain/pos_domain.dart';
import 'package:pos_printing/pos_printing.dart';
import 'package:printing/printing.dart';

import '../sales/sales_controller.dart';
import 'slips.dart';

/// يطبع وصل المطبخ ثم وصل الزبون على الطابعة نفسها.
class PrinterService {
  PrinterService(this.settings);
  final SettingsRepository settings;

  Future<void> printReceipt(Receipt receipt) async {
    final s = settings.loadSettings();
    if (s.mode == PrinterMode.none) return;
    final now = DateTime.now();
    await _print(s, kitchenSlip(receipt, now));
    await _print(s, customerSlip(receipt, s.restaurantName, now));
  }

  Future<void> printTest(PrintSettings s) => _print(s, [
        SlipRow(s.restaurantName, bold: true, center: true, size: 36),
        const SlipRow('طباعة تجريبية', center: true),
        const SlipRow('شاورما عربي دبل', trailing: '900'),
      ]);

  /// أسماء الطابعات المعرفة في Windows.
  Future<List<String>> windowsPrinters() async =>
      [for (final p in await Printing.listPrinters()) p.name];

  Future<void> _print(PrintSettings s, List<SlipRow> rows) async {
    if (s.mode == PrinterMode.none) return;
    final image = await renderSlip(rows, s.widthDots);
    try {
      if (s.mode == PrinterMode.network) {
        final data =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        await sendToNetworkPrinter(
          s.host,
          s.port,
          escPosRaster(data!.buffer.asUint8List(), image.width, image.height),
        );
      } else {
        await _printWindows(s, image);
      }
    } finally {
      image.dispose();
    }
  }

  /// عبر تعريف الطابعة في Windows، فتعمل مع USB.
  Future<void> _printWindows(PrintSettings s, ui.Image image) async {
    final printers = await Printing.listPrinters();
    final printer = printers.where((p) => p.name == s.printerName).firstOrNull;
    if (printer == null) throw StateError('الطابعة غير موجودة');
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    // عرض الطباعة الفعلي: 72مم على ورق 80، و48مم على ورق 58.
    final width = (s.paperMm == 58 ? 48.0 : 72.0) * PdfPageFormat.mm;
    final format =
        PdfPageFormat(width, width * image.height / image.width);
    final document = pw.Document()
      ..addPage(pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) =>
            pw.Image(pw.MemoryImage(png!.buffer.asUint8List())),
      ));
    final sent = await Printing.directPrintPdf(
      printer: printer,
      format: format,
      onLayout: (_) => document.save(),
    );
    if (!sent) throw StateError('رفضت الطابعة المهمة');
  }
}
