import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/sales/sales_controller.dart';
import 'features/sales/sales_screen.dart';

class PosApp extends StatelessWidget {
  const PosApp(this.controller, {super.key});
  final SalesController controller;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'الكاشير الذكي',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(colorSchemeSeed: const Color(0xFFB8501B)),
        home: SalesScreen(controller),
      );
}
