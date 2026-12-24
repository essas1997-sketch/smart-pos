import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_application/pos_application.dart';

import '../payment/payment_dialog.dart';
import '../payment/receipt_dialog.dart';
import 'format.dart';
import 'sales_controller.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen(this.controller,
      {required this.onToggleTheme,
      required this.onShift,
      required this.onLogout,
      this.onPrint,
      super.key});
  final Future<void> Function(Receipt receipt)? onPrint;
  final SalesController controller;
  final VoidCallback onToggleTheme, onShift, onLogout;

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  int? _lastNumber;
  String? _category;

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

  bool _paying = false;

  Future<void> _pay() async {
    if (_paying || sales.lines.isEmpty) return;
    _paying = true;
    final receipt = await showDialog<Receipt>(
      context: context,
      builder: (_) => PaymentDialog(sales),
    );
    if (receipt != null && mounted) {
      setState(() {
        _lastNumber = receipt.queueNumber;
        _error = null;
      });
      // الدفع محفوظ؛ فشل الطباعة لا يلغيه ويمكن إعادتها من الوصل.
      final print = widget.onPrint;
      final messenger = ScaffoldMessenger.of(context);
      Future<void> send() async {
        try {
          await print?.call(receipt);
        } catch (error) {
          messenger.showSnackBar(
              SnackBar(content: Text('تعذرت الطباعة: $error')));
        }
      }

      unawaited(send());
      await showDialog<void>(
        context: context,
        builder: (_) =>
            ReceiptDialog(receipt, onReprint: print == null ? null : send),
      );
    }
    _paying = false;
    if (mounted) _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.f12): _pay},
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/branding/icon.png', height: 36),
            ),
            const SizedBox(width: 8),
            const Flexible(child: Text('الكاشير الذكي')),
          ]),
          actions: [
            if (_lastNumber != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Chip(label: Text('آخر دور: $_lastNumber')),
              ),
            IconButton(
              tooltip: 'الوضع الليلي',
              icon: const Icon(Icons.brightness_6),
              onPressed: widget.onToggleTheme,
            ),
            IconButton(
              tooltip: 'الوردية',
              icon: const Icon(Icons.point_of_sale),
              onPressed: widget.onShift,
            ),
            IconButton(
              tooltip: 'تسجيل خروج',
              icon: const Icon(Icons.logout),
              onPressed: widget.onLogout,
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
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(14))),
                  hintText: 'مثال: 2 ش ع دبل + 1 ك',
                  errorText: _error,
                  errorMaxLines: 4,
                ),
              ),
            );
            final menu = Column(children: [
              _Categories(
                names: {for (final p in sales.catalog.products) p.category}
                    .toList(),
                selected: _category,
                onSelected: (name) => setState(() => _category = name),
              ),
              Expanded(
                child: _Menu(sales,
                    query: _input.text, category: _category, large: !wide),
              ),
            ]);
            final cart = ListenableBuilder(
              listenable: sales,
              builder: (context, _) => _Cart(sales, onSend: _pay),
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

class _Categories extends StatelessWidget {
  const _Categories(
      {required this.names, required this.selected, required this.onSelected});
  final List<String> names;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            for (final name in [null, ...names])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(name ?? 'الكل'),
                  selected: selected == name,
                  onSelected: (_) => onSelected(name),
                ),
              ),
          ]),
        ),
      );
}

class _Menu extends StatelessWidget {
  const _Menu(this.sales,
      {required this.query, required this.category, required this.large});
  final SalesController sales;
  final String query;
  final String? category;
  final bool large;

  @override
  Widget build(BuildContext context) {
    // البحث بالكتابة يتجاوز فلتر الفئة.
    final matches = sales.catalog.suggest(query);
    final products = matches.isNotEmpty
        ? matches
        : [
            for (final p in sales.catalog.products)
              if (category == null || p.category == category) p,
          ];
    final categories =
        {for (final p in sales.catalog.products) p.category}.toList();
    final colors = Theme.of(context).colorScheme;
    // ألوان صريحة للفئتين الثانية والثالثة كي تتميز عن البنفسجي.
    final sides = ColorScheme.fromSeed(
        seedColor: const Color(0xFFD97706),
        brightness: Theme.of(context).brightness);
    final drinks = ColorScheme.fromSeed(
        seedColor: const Color(0xFF0F766E),
        brightness: Theme.of(context).brightness);
    final bands = [
      (colors.primaryContainer, colors.onPrimaryContainer),
      (sides.primaryContainer, sides.onPrimaryContainer),
      (drinks.primaryContainer, drinks.onPrimaryContainer),
    ];
    final text = Theme.of(context).textTheme;
    return GridView.extent(
      maxCrossAxisExtent: large ? 180 : 240,
      childAspectRatio: 1.0,
      padding: const EdgeInsets.all(8),
      children: [
        for (final Product p in products)
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => sales.add(p),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ColoredBox(
                      color: bands[categories.indexOf(p.category) % 3].$1,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            p.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: text.titleMedium?.copyWith(
                                color:
                                    bands[categories.indexOf(p.category) % 3]
                                        .$2),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      '${formatMoney(p.price)} ل.س',
                      textAlign: TextAlign.center,
                      style: text.titleSmall?.copyWith(color: colors.primary),
                    ),
                  ),
                ],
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
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.shopping_cart_outlined, size: 40),
                    Text('الفاتورة فاضية\nاضغط على صنف أو اكتب الطلب',
                        textAlign: TextAlign.center),
                  ]),
                ),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              margin: EdgeInsets.zero,
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الإجمالي'),
                    const SizedBox(width: 8),
                    // يصغر الرقم بدل أن يخرج عن الشاشة.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${formatMoney(sales.total)} ل.س',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
              onPressed: sales.lines.isEmpty ? null : onSend,
              icon: const Icon(Icons.payments),
              label: const Text('الدفع'),
            ),
          ],
        ),
      ),
    ]);
  }
}
