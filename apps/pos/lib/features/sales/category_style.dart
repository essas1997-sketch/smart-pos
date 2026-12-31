import 'package:flutter/material.dart';

/// أيقونة القسم من اسمه، لأن المالك يسمي أقسامه بنفسه.
IconData categoryIcon(String name) {
  bool has(List<String> words) => words.any(name.contains);
  if (has(['مشروب', 'عصير', 'بارد'])) return Icons.local_drink;
  if (has(['قهوة', 'شاي', 'ساخن'])) return Icons.coffee;
  if (has(['حلو', 'بوظة'])) return Icons.icecream;
  if (has(['ساندو', 'سندو', 'شاورما', 'برغر', 'برجر'])) return Icons.lunch_dining;
  if (has(['عربي', 'وجب', 'صحن', 'مشاوي'])) return Icons.dinner_dining;
  if (has(['بطاطا', 'مقبلات', 'جانب', 'سلط'])) return Icons.fastfood;
  if (has(['بيتزا', 'معجنات', 'مناقيش'])) return Icons.local_pizza;
  return Icons.restaurant;
}

const _seeds = [
  Color(0xFF6D28D9),
  Color(0xFFD97706),
  Color(0xFF0F766E),
  Color(0xFFBE185D),
  Color(0xFF1D4ED8),
  Color(0xFF4D7C0F),
];

final _cache = <(int, Brightness), ColorScheme>{};

/// لون ثابت لكل قسم حسب ترتيبه.
ColorScheme categoryColors(int index, Brightness brightness) {
  final at = index % _seeds.length;
  return _cache.putIfAbsent((at, brightness),
      () => ColorScheme.fromSeed(seedColor: _seeds[at], brightness: brightness));
}
