import 'money.dart';

final class MenuModifier {
  const MenuModifier(this.id, this.name, this.price,
      {required this.groupId, this.maxSelect = 1, this.aliases = const []});
  final String id;
  final String name;
  final Money price;
  final String groupId;
  final int maxSelect;
  final List<String> aliases;
}

final class MenuItem {
  const MenuItem(this.id, this.name, this.price,
      {required this.category,
      this.aliases = const [],
      this.modifiers = const []});
  final String id;
  final String name;
  final String category;
  final Money price;
  final List<String> aliases;
  final List<MenuModifier> modifiers;
}

abstract interface class MenuRepository {
  List<MenuItem> load();
  void save(MenuItem item);
  void delete(String id);
}

enum PrinterMode { none, network, windows }

final class PrintSettings {
  const PrintSettings({
    this.restaurantName = 'مطعمي',
    this.mode = PrinterMode.none,
    this.host = '',
    this.port = 9100,
    this.printerName = '',
    this.paperMm = 80,
  });
  final String restaurantName;
  final PrinterMode mode;
  final String host;
  final int port;
  final String printerName;
  final int paperMm;

  /// عرض الطباعة بالنقاط على طابعة 203dpi.
  int get widthDots => paperMm == 58 ? 384 : 576;
}

abstract interface class SettingsRepository {
  PrintSettings loadSettings();
  void saveSettings(PrintSettings settings);
}
