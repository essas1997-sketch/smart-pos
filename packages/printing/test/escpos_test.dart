import 'dart:io';
import 'dart:typed_data';

import 'package:pos_printing/pos_printing.dart';
import 'package:test/test.dart';

void main() {
  test('black pixels become bits, white and transparent do not', () {
    // 8×1: أسود، أبيض، شفاف، ثم خمسة سوداء.
    final rgba = Uint8List.fromList([
      0, 0, 0, 255, //
      255, 255, 255, 255,
      0, 0, 0, 0,
      for (var i = 0; i < 5; i++) ...[0, 0, 0, 255],
    ]);
    final bytes = escPosRaster(rgba, 8, 1);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
    expect(bytes.sublist(2, 10), [0x1D, 0x76, 0x30, 0, 1, 0, 1, 0]);
    expect(bytes[10], 0x9F);
    expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 66, 0]);
  });

  test('tall images are sent in bands', () {
    final bytes = escPosRaster(Uint8List(8 * 450 * 4), 8, 450);
    expect(bytes.length, 2 + 3 * 8 + 450 + 7);
  });

  test('sends bytes over TCP', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final received = server.first
        .then((s) => s.fold<List<int>>([], (all, chunk) => all..addAll(chunk)));
    await sendToNetworkPrinter(
        '127.0.0.1', server.port, Uint8List.fromList([1, 2, 3]));
    expect(await received, [1, 2, 3]);
    await server.close();
  });
}
