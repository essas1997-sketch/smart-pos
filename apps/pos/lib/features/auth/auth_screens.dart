import 'package:flutter/material.dart';
import 'package:pos_application/pos_application.dart';
import 'package:pos_domain/pos_domain.dart';

/// بطاقة في وسط خلفية بلون العلامة.
class CenteredPage extends StatelessWidget {
  const CenteredPage({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Image.asset('assets/branding/logo.png',
                                height: 140),
                          ),
                          const SizedBox(height: 24),
                          ...children,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class PinField extends StatelessWidget {
  const PinField(this.controller, this.label, {this.onSubmitted, super.key});
  final TextEditingController controller;
  final String label;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
          onSubmitted: (_) => onSubmitted?.call(),
        ),
      );
}

class SetupPinsScreen extends StatefulWidget {
  const SetupPinsScreen(this.shifts, {required this.onDone, super.key});
  final ShiftRepository shifts;
  final VoidCallback onDone;

  @override
  State<SetupPinsScreen> createState() => _SetupPinsScreenState();
}

class _SetupPinsScreenState extends State<SetupPinsScreen> {
  final _manager = TextEditingController();
  final _cashier = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _manager.dispose();
    _cashier.dispose();
    super.dispose();
  }

  void _save() {
    try {
      widget.shifts.setPins(
          manager: normalize(_manager.text), cashier: normalize(_cashier.text));
      widget.onDone();
    } on ArgumentError {
      setState(() =>
          _error = 'كل رقم من 4 إلى 8 خانات، ويجب أن يختلف الرقمان');
    }
  }

  @override
  Widget build(BuildContext context) => CenteredPage(children: [
        const Text('أول تشغيل: حدد الأرقام السرية. احفظ رقم المدير جيداً.'),
        const SizedBox(height: 12),
        PinField(_manager, 'رقم المدير'),
        PinField(_cashier, 'رقم الكاشير', onSubmitted: _save),
        if (_error != null) Text(_error!),
        FilledButton(onPressed: _save, child: const Text('حفظ')),
      ]);
}

class LoginScreen extends StatefulWidget {
  const LoginScreen(this.shifts, {required this.onDone, super.key});
  final ShiftRepository shifts;
  final VoidCallback onDone;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _pin = TextEditingController();
  UserRole _role = UserRole.cashier;
  String? _error;
  int _failures = 0;
  DateTime? _lockedUntil;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _login() {
    final locked = _lockedUntil;
    if (locked != null && DateTime.now().isBefore(locked)) {
      setState(() => _error = 'محاولات كثيرة، انتظر نصف دقيقة');
      return;
    }
    if (widget.shifts.signIn(_role, normalize(_pin.text))) {
      widget.onDone();
      return;
    }
    _pin.clear();
    if (++_failures >= 5) {
      _failures = 0;
      _lockedUntil = DateTime.now().add(const Duration(seconds: 30));
    }
    setState(() => _error = 'الرقم السري غير صحيح');
  }

  @override
  Widget build(BuildContext context) => CenteredPage(children: [
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          for (final (role, label) in const [
            (UserRole.cashier, 'كاشير'),
            (UserRole.manager, 'مدير'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _role == role,
              onSelected: (_) => setState(() => _role = role),
            ),
        ]),
        const SizedBox(height: 12),
        PinField(_pin, 'الرقم السري', onSubmitted: _login),
        if (_error != null) Text(_error!),
        FilledButton(onPressed: _login, child: const Text('دخول')),
      ]);
}
