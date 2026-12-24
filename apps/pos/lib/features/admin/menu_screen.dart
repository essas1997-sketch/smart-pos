import 'package:flutter/material.dart';
import 'package:pos_domain/pos_domain.dart';

import '../sales/format.dart';
import 'admin.dart';

List<String> _split(String text) => [
      for (final part in text.split(RegExp('[,،]')))
        if (part.trim().isNotEmpty) part.trim(),
    ];

class MenuScreen extends StatefulWidget {
  const MenuScreen(this.menu, {super.key});
  final MenuRepository menu;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  Future<void> _edit(MenuItem? item) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ItemScreen(widget.menu, item)));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.menu.load();
    return Scaffold(
      appBar: AppBar(title: const Text('المنيو')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(null),
        icon: const Icon(Icons.add),
        label: const Text('صنف جديد'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          for (final item in items)
            ListTile(
              title: Text(item.name),
              subtitle: Text('${item.category} · '
                  '${formatMoney(item.price)} ل.س'),
              trailing: const Icon(Icons.edit),
              onTap: () => _edit(item),
            ),
        ],
      ),
    );
  }
}

class _ModifierFields {
  _ModifierFields(this.original)
      : name = TextEditingController(text: original?.name ?? ''),
        price = TextEditingController(
            text: original == null ? '' : '${original.price.minor ~/ 100}'),
        alias =
            TextEditingController(text: original?.aliases.join('، ') ?? '');
  final MenuModifier? original;
  final TextEditingController name, price, alias;

  void dispose() {
    name.dispose();
    price.dispose();
    alias.dispose();
  }
}

class ItemScreen extends StatefulWidget {
  const ItemScreen(this.menu, this.item, {super.key});
  final MenuRepository menu;
  final MenuItem? item;

  @override
  State<ItemScreen> createState() => _ItemScreenState();
}

class _ItemScreenState extends State<ItemScreen> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _category =
      TextEditingController(text: widget.item?.category ?? '');
  late final _price = TextEditingController(
      text: widget.item == null
          ? ''
          : '${widget.item!.price.minor ~/ 100}');
  late final _aliases =
      TextEditingController(text: widget.item?.aliases.join('، ') ?? '');
  late final _modifiers = [
    for (final m in widget.item?.modifiers ?? const <MenuModifier>[])
      _ModifierFields(m),
  ];
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _category, _price, _aliases]) {
      c.dispose();
    }
    for (final m in _modifiers) {
      m.dispose();
    }
    super.dispose();
  }

  void _fail(String message) => setState(() => _error = message);

  void _save() {
    final name = _name.text.trim();
    final price = parsePounds(_price.text);
    if (name.isEmpty || price == null || !(price > Money.zero)) {
      return _fail('اكتب اسم الصنف وسعره');
    }
    final modifiers = <MenuModifier>[];
    for (final fields in _modifiers) {
      final modifierName = fields.name.text.trim();
      final modifierPrice = fields.price.text.trim().isEmpty
          ? Money.zero
          : parsePounds(fields.price.text);
      if (modifierName.isEmpty) continue;
      if (modifierPrice == null) return _fail('سعر إضافة غير صحيح');
      final old = fields.original;
      final id = old?.id ?? uuidV7();
      modifiers.add(MenuModifier(id, modifierName, modifierPrice,
          groupId: old?.groupId ?? id,
          maxSelect: old?.maxSelect ?? 1,
          aliases: _split(fields.alias.text)));
    }
    final category = _category.text.trim();
    final item = MenuItem(
      widget.item?.id ?? uuidV7(),
      name,
      price,
      category: category.isEmpty ? 'أخرى' : category,
      aliases: _split(_aliases.text),
      modifiers: modifiers,
    );
    try {
      // يتأكد أن لا اسم ولا اختصار مكرر قبل الحفظ.
      catalogFrom([
        for (final other in widget.menu.load())
          if (other.id != item.id) other,
        item,
      ]);
    } on ArgumentError {
      return _fail('الاسم أو الاختصار مستخدم لصنف آخر');
    }
    widget.menu.save(item);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف «${widget.item!.name}»؟'),
        content: const Text('الفواتير القديمة لا تتأثر.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('رجوع')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    widget.menu.delete(widget.item!.id);
    Navigator.pop(context);
  }

  Widget _field(TextEditingController c, String label,
          {bool number = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: number ? TextInputType.number : null,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.item == null ? 'صنف جديد' : 'تعديل صنف'),
          actions: [
            if (widget.item != null)
              IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete),
                onPressed: _delete,
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(_name, 'اسم الصنف'),
              _field(_price, 'السعر (ل.س)', number: true),
              _field(_category, 'الفئة'),
              _field(_aliases, 'اختصارات الكاشير (افصل بفاصلة)'),
              const Text('الإضافات'),
              const SizedBox(height: 8),
              for (final m in _modifiers) ...[
                _field(m.name, 'اسم الإضافة (فارغ = حذف)'),
                _field(m.price, 'سعر الإضافة', number: true),
                _field(m.alias, 'اختصارها'),
                const Divider(),
              ],
              OutlinedButton.icon(
                onPressed: () =>
                    setState(() => _modifiers.add(_ModifierFields(null))),
                icon: const Icon(Icons.add),
                label: const Text('إضافة للصنف'),
              ),
              if (_error != null)
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 8),
              FilledButton(onPressed: _save, child: const Text('حفظ')),
            ],
          ),
        ),
      );
}
