/// توحيد النص قبل المطابقة، يطبق على الاختصارات وعلى ما يكتبه الكاشير.
String normalize(String input) {
  var s = input.toLowerCase();
  // الأرقام العربية والفارسية
  for (var d = 0; d < 10; d++) {
    s = s
        .replaceAll(String.fromCharCode(0x0660 + d), '$d')
        .replaceAll(String.fromCharCode(0x06F0 + d), '$d');
  }
  s = s
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '') // تشكيل وتطويل
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp('[\n،,؛;]'), ' + ')
      .replaceAll('+', ' + ');
  // فصل الأرقام الملتصقة بالحروف: "2ش" -> "2 ش"
  s = s
      .replaceAllMapped(RegExp(r'(\d)([^\d\s.])'), (m) => '${m[1]} ${m[2]}')
      .replaceAllMapped(RegExp(r'([^\d\s.])(\d)'), (m) => '${m[1]} ${m[2]}');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}
