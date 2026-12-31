import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:pos_domain/pos_domain.dart';

import 'features/admin/admin.dart';
import 'features/auth/gate.dart';
import 'features/sales/sales_controller.dart';

class PosApp extends StatefulWidget {
  const PosApp(this.controller, this.shifts, {this.admin, super.key});
  final Admin? admin;
  final SalesController controller;
  final ShiftRepository shifts;

  @override
  State<PosApp> createState() => _PosAppState();
}

class _PosAppState extends State<PosApp> {
  ThemeMode _mode = ThemeMode.light;

  ThemeData _theme(Brightness brightness) {
    // ألوان اللوغو: بنفسجي غامق إلى بنفسجي فاتح.
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6D28D9),
      brightness: brightness,
      primary: brightness == Brightness.light ? const Color(0xFF5B21B6) : null,
    );
    final rounded =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    // أزرار كبيرة تناسب اللمس.
    final button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
      shape: WidgetStatePropertyAll(rounded),
    );
    return ThemeData(
      colorScheme: colors,
      fontFamily: 'Cairo',
      scaffoldBackgroundColor: colors.surfaceContainerLow,
      appBarTheme: AppBarTheme(backgroundColor: colors.surface),
      cardTheme: CardThemeData(color: colors.surface, shape: rounded),
      filledButtonTheme: FilledButtonThemeData(style: button),
      outlinedButtonTheme: OutlinedButtonThemeData(style: button),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'الكاشير الذكي',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: _mode,
        home: Gate(
          widget.controller,
          widget.shifts,
          admin: widget.admin,
          onToggleTheme: () => setState(() => _mode =
              _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark),
        ),
      );
}
