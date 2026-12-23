import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_application/pos_application.dart';

import 'format.dart';
import 'sales_controller.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen(this.controller, {super.key});
  final SalesController controller;

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  int? _lastNumber;

  SalesController get sales => widget.controller;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final error = sales.addText(_input.text);
    setState(() => _error = error);
    if (error == null) _input.clear();
    _focus.requestFocus();
  }

  void _send() {
    try {
      final number = sales.send();
      if (number == null) return;
      setState(() {
        _lastNumber = number;
        _error = null;
      });
    } catch (error) {
      setState(() => _error = 'لم يحفظ الطلب: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.f12): _send},
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الكاشير الذكي'),
          actions: [
            if (_lastNumber != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Chip(label: Text('آخر دور: $_lastNumber')),
              ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 700;
            final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
            final entry = Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                controller: _input,
                focusNode: _focus,
                autofocus: wide,
                textInputAction: TextInputAction.done,
                onEditingComplete: _submit,
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: 'مثال: 2 ش ع دبل + 1 ك',
                  errorText: _error,
                  errorMaxLines: 4,
                ),
              ),
            );
            final menu = _Menu(sales, query: _input.text, large: !wide);
            final cart = ListenableBuilder(
              listenable: sales,
              builder: (context, _) => _Cart(sales, onSend: _send),
            );
            if (wide) {
              return Row(children: [
                Expanded(
                  flex: 3,
                  child: Column(children: [entry, Expanded(child: menu)]),
                ),
                const VerticalDivider(width: 1),
                Expanded(flex: 2, child: cart),
              ]);
            }
            return Column(children: [
              entry,
              if (!typing) Expanded(flex: 2, child: menu),
              Expanded(flex: 3, child: cart),
            ]);
          }),
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu(this.sales, {required this.query, required this.large});
  final SalesController sales;
  final String query;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final matches = sales.catalog.suggest(query);
    final products = matches.isEmpty ? sales.catalog.products : matches;
    return GridView.extent(
      maxCrossAxisExtent: 180,
      childAspectRatio: large ? 1.0 : 1.6,
      padding: const EdgeInsets.all(8),
      children: [
        for (final Product p in products)
          Card(
            child: InkWell(
              onTap: () => sales.add(p),
              child: Center(
                child: Text(
                  '${p.name}\n${formatMoney(p.price)}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Cart extends StatelessWidget {
  const _Cart(this.sales, {required this.onSend});
  final SalesController sales;
  final VoidCallback onSend;

  void _edit(BuildContext context, CartLine line) {
    if (line.product.modifiers.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: sales,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in line.product.modifiers)
              FilterChip(
                label: Text(m.name),
                selected: line.modifiers.any((s) => s.id == m.id),
                onSelected: (_) => sales.toggle(line, m),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: sales.lines.isEmpty
            ? const Center(
                child: Text('الفاتورة فاضية\nاضغط على صنف أو اكتب الطلب',
                    textAlign: TextAlign.center),
              )
            : ListView(children: [
          for (final line in sales.lines)
            ListTile(
              dense: true,
              title: Text('${line.quantity} × ${line.product.name}'),
              subtitle: Text([
                ...line.modifiers.map((m) => m.name),
                formatMoney(line.total),
              ].join(' · ')),
              onTap: () => _edit(context, line),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (line.product.modifiers.isNotEmpty)
                  IconButton(
                    tooltip: 'الإضافات',
                    icon: const Icon(Icons.tune),
                    onPressed: () => _edit(context, line),
                  ),
                IconButton(
                  icon: const Icon(Icons.remove),
                  onPressed: () => sales.changeQuantity(line, -1),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => sales.changeQuantity(line, 1),
                ),
              ]),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(8),
        child: Row(children: [
          Expanded(
            child: Text(
              'المجموع: ${formatMoney(sales.total)} ل.س',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          FilledButton(
            onPressed: sales.lines.isEmpty ? null : onSend,
            child: const Text('إرسال الطلب'),
          ),
        ]),
      ),
    ]);
  }
}
