import 'package:pos_domain/pos_domain.dart';

import 'catalog.dart';

// منيو تجريبي. الأسعار تقريبية بالليرة الجديدة وليست لمطعم معين.
const _size = ModifierGroup('size');
const _garlic = ModifierGroup('garlic');
const _extras = ModifierGroup('extras', maxSelect: 3);

Modifier _double(int pounds) => Modifier('double-$pounds', 'دبل', _size,
    price: Money.pounds(pounds));

const _noGarlic = Modifier('no-garlic', 'بدون ثوم', _garlic, aliases: ['ب ث']);
const _moreGarlic = Modifier('more-garlic', 'زيادة ثوم', _garlic,
    price: Money.pounds(25), aliases: ['ز ث']);
const _cheese = Modifier('cheese', 'جبنة', _extras,
    price: Money.pounds(75), aliases: ['ج']);
const _noPickles = Modifier('no-pickles', 'بدون مخلل', _extras,
    aliases: ['ب م']);

Catalog demoCatalog() {
  List<Modifier> shawarma(int doublePrice) =>
      [_double(doublePrice), _noGarlic, _moreGarlic, _cheese, _noPickles];

  return Catalog([
    Product('sandwich-chicken', 'سندويشة دجاج', const Money.pounds(300),
        aliases: ['ش', 'شاورما', 'سندويشة'], modifiers: shawarma(150), category: 'شاورما'),
    Product('arabi-chicken', 'شاورما عربي', const Money.pounds(600),
        aliases: ['ش ع', 'عربي'], modifiers: shawarma(300), category: 'شاورما'),
    Product('arabi-meat', 'شاورما عربي لحمة', const Money.pounds(800),
        aliases: ['ش ع ل', 'عربي لحمه'], modifiers: shawarma(400), category: 'شاورما'),
    const Product('fries', 'بطاطا', Money.pounds(200), aliases: ['بط'], category: 'جانبي'),
    const Product('cola', 'كولا', Money.pounds(80), aliases: ['ك'], category: 'مشروبات'),
    const Product('ayran', 'عيران', Money.pounds(60), aliases: ['ع'], category: 'مشروبات'),
  ]);
}
