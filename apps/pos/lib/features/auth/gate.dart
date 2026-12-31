import 'package:flutter/material.dart';
import 'package:pos_domain/pos_domain.dart';

import '../admin/admin.dart';
import '../admin/backup_screen.dart';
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
          if (admin.backups case final backups?)
            FilledButton.tonalIcon(
              icon: const Icon(Icons.save),
              label: const Text('النسخ الاحتياطي'),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => BackupScreen(backups))),
            ),
        ],
      ]),
    ));
    // أغلقت الوردية: نسخة احتياطية.
    if (shifts.currentShift() == null) {
      try {
        admin?.backups?.backup();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('تعذر النسخ الاحتياطي: $error')));
        }
      }
    }
    _refresh();
  }

  String _status() {
    final opened = shifts.currentShift()!.openedAt;
    final printer = widget.admin?.settings.loadSettings().mode;
    return [
      shifts.role == UserRole.manager ? 'المدير' : 'الكاشير',
      'الوردية من ${opened.hour}:${opened.minute.toString().padLeft(2, '0')}',
      if (printer != null)
        printer == PrinterMode.none ? 'بدون طابعة' : 'الطابعة مضبوطة',
    ].join(' · ');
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
      status: _status(),
      onToggleTheme: widget.onToggleTheme,
      onShift: _openShiftScreen,
      onPrint: widget.admin?.printer.printReceipt,
      onLogout: _logout,
    );
  }
}
