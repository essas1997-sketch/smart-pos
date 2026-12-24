import 'package:flutter/material.dart';
import 'package:pos_domain/pos_domain.dart';

import '../admin/admin.dart';
import '../admin/menu_screen.dart';
import '../admin/printer_screen.dart';
import '../sales/sales_controller.dart';
import '../sales/sales_screen.dart';
import '../shifts/shift_screens.dart';
import 'auth_screens.dart';

/// أرقام سرية ثم دخول ثم وردية ثم بيع.
class Gate extends StatefulWidget {
  const Gate(this.sales, this.shifts,
      {required this.onToggleTheme, this.admin, super.key});
  final Admin? admin;
  final SalesController sales;
  final ShiftRepository shifts;
  final VoidCallback onToggleTheme;

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  ShiftRepository get shifts => widget.shifts;

  void _refresh() => setState(() {});

  void _logout() {
    shifts.signOut();
    _refresh();
  }

  Future<void> _openShiftScreen() async {
    final admin = widget.admin;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ShiftScreen(shifts, tools: [
        if (admin != null) ...[
          FilledButton.tonalIcon(
            icon: const Icon(Icons.restaurant_menu),
            label: const Text('المنيو'),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => MenuScreen(admin.menu)));
              widget.sales.useCatalog(catalogFrom(admin.menu.load()));
            },
          ),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.print),
            label: const Text('المحل والطابعة'),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => PrinterScreen(admin))),
          ),
        ],
      ]),
    ));
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (shifts.needsSetup) return SetupPinsScreen(shifts, onDone: _refresh);
    if (shifts.role == null) return LoginScreen(shifts, onDone: _refresh);
    if (shifts.currentShift() == null) {
      return OpenShiftScreen(shifts, onDone: _refresh, onLogout: _logout);
    }
    return SalesScreen(
      widget.sales,
      onToggleTheme: widget.onToggleTheme,
      onShift: _openShiftScreen,
      onPrint: widget.admin?.printer.printReceipt,
      onLogout: _logout,
    );
  }
}
