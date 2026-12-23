import 'package:flutter/material.dart';
import 'package:pos_domain/pos_domain.dart';

import '../sales/sales_controller.dart';
import '../sales/sales_screen.dart';
import '../shifts/shift_screens.dart';
import 'auth_screens.dart';

/// أرقام سرية ثم دخول ثم وردية ثم بيع.
class Gate extends StatefulWidget {
  const Gate(this.sales, this.shifts,
      {required this.onToggleTheme, super.key});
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
    await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ShiftScreen(shifts)));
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
      onLogout: _logout,
    );
  }
}
