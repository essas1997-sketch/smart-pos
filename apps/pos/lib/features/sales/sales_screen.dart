import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_application/pos_application.dart';

import '../payment/payment_dialog.dart';
import '../payment/receipt_dialog.dart';
import 'category_style.dart';
import 'format.dart';
import 'sales_controller.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen(this.controller,
      {required this.onToggleTheme,
      required this.onShift,
      required this.onLogout,
      this.onPrint,
      this.status,
      super.key});

  /// سطر حالة أعلى الشاشة: المستخدم والوردية والطابعة.
  final String? status;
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

  void _clearInput() {
    _input.clear();
    setState(() => _error = null);
    _focus.requestFocus();
  }

  List<(IconData, String, VoidCallback)> get _actions => [
        (Icons.brightness_6, 'الوضع الليلي', widget.onToggleTheme),
        (Icons.point_of_sale, 'الوردية', widget.onShift),
        (Icons.logout, 'تسجيل خروج', widget.onLogout),
      ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final colors = Theme.of(context).colorScheme;
    final status = widget.status;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f12): _pay,
        const SingleActivator(LogicalKeyboardKey.f2): _focus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.escape): _clearInput,
      },
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/branding/icon.png', height: 36),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('الكاشير الذكي',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (status != null && wide)
                    Text(status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ]),
          actions: [
            if (_lastNumber != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Chip(label: Text('آخر دور: $_lastNumber')),
              ),
            if (!wide)
              for (final (icon, label, onTap) in _actions)
                IconButton(
                    tooltip: label, icon: Icon(icon), onPressed: onTap),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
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
                  helperText: wide ? 'F2 البحث · F12 الدفع · Esc مسح' : null,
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
                _SideBar(_actions),
                VerticalDivider(width: 1, color: colors.outlineVariant),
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

/// قائمة جانبية ثابتة للشاشات العريضة.
class _SideBar extends StatelessWidget {
  const _SideBar(this.actions);
  final List<(IconData, String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) => Container(
        width: 92,
        color: Theme.of(context).colorScheme.surface,
        child: SingleChildScrollView(
          child: Column(children: [
            for (final (icon, label, onTap) in actions)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(children: [
                  IconButton.filledTonal(
                      iconSize: 28,
                      tooltip: label,
                      icon: Icon(icon),
                      onPressed: onTap),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall),
                ]),
              ),
          ]),
        ),
      );
}

class _Categories extends StatelessWidget {
  const _Categories(
      {required this.names, required this.selected, required this.onSelected});
  final List<String> names;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            for (final name in [null, ...names])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  avatar: Icon(name == null ? Icons.apps : categoryIcon(name)),
                  showCheckmark: false,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 6),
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
    final brightness = Theme.of(context).brightness;
    final text = Theme.of(context).textTheme;
    return GridView.extent(
      maxCrossAxisExtent: large ? 180 : 220,
      childAspectRatio: 1.0,
      padding: const EdgeInsets.all(8),
      children: [
        for (final Product p in products)
          _ProductCard(
            p,
            colors: categoryColors(categories.indexOf(p.category), brightness),
            priceStyle: text.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold),
            onTap: () => sales.add(p),
          ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard(this.product,
      {required this.colors, required this.priceStyle, required this.onTap});
  final Product product;
  final ColorScheme colors;
  final TextStyle? priceStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ColoredBox(
                  color: colors.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    // يصغر المحتوى في البطاقات الصغيرة بدل أن يفيض.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(categoryIcon(product.category),
                              size: 32, color: colors.onPrimaryContainer),
                          Text(
                            product.name,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                    color: colors.onPrimaryContainer,
                                    fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text('${formatMoney(product.price)} ل.س',
                    textAlign: TextAlign.center, style: priceStyle),
              ),
            ],
          ),
        ),
      );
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

  Widget _line(BuildContext context, CartLine line) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: () => _edit(context, line),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${line.quantity} × ${line.product.name}',
                  style: text.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              Text([
                ...line.modifiers.map((m) => m.name),
                formatMoney(line.total),
              ].join(' · ')),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (line.product.modifiers.isNotEmpty)
                  IconButton(
                    tooltip: 'الإضافات',
                    icon: const Icon(Icons.tune),
                    onPressed: () => _edit(context, line),
                  ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.remove),
                  onPressed: () => sales.changeQuantity(line, -1),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  icon: const Icon(Icons.add),
                  onPressed: () => sales.changeQuantity(line, 1),
                ),
              ]),
            ],
          ),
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
            : ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  for (final line in sales.lines) _line(context, line),
                ],
              ),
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
