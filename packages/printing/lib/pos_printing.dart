import 'dart:io';
import 'dart:typed_data';

/// يحول صورة RGBA إلى أوامر ESC/POS (GS v 0) ثم يقص الورق.
/// العربية ترسم كصورة لأن كثيراً من الطابعات لا يعرضها كنص.
Uint8List escPosRaster(Uint8List rgba, int width, int height) {
  if (width % 8 != 0 || rgba.length != width * height * 4) {
    throw ArgumentError('bad image size');
  }
  const band = 200;
  final rowBytes = width ~/ 8;
  final out = BytesBuilder()..add([0x1B, 0x40]);
  for (var top = 0; top < height; top += band) {
    final rows = height - top < band ? height - top : band;
    out.add([0x1D, 0x76, 0x30, 0, rowBytes & 0xff, rowBytes >> 8]);
    out.add([rows & 0xff, rows >> 8]);
    final data = Uint8List(rowBytes * rows);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < width; x++) {
        final i = ((top + y) * width + x) * 4;
        final light =
            (rgba[i] * 299 + rgba[i + 1] * 587 + rgba[i + 2] * 114) ~/ 1000;
        if (rgba[i + 3] > 127 && light < 160) {
          data[y * rowBytes + x ~/ 8] |= 0x80 >> (x % 8);
        }
      }
    }
    out.add(data);
  }
  out.add([0x1B, 0x64, 3, 0x1D, 0x56, 66, 0]);
  return out.takeBytes();
}

/// طابعة شبكة (المنفذ المعتاد 9100).
Future<void> sendToNetworkPrinter(String host, int port, Uint8List bytes) async {
  final socket =
      await Socket.connect(host, port, timeout: const Duration(seconds: 4));
  try {
    socket.add(bytes);
    await socket.flush();
  } finally {
    await socket.close();
    socket.destroy();
  }
}
