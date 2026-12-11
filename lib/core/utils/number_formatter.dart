import 'package:intl/intl.dart';

class AppNum {
  static final NumberFormat _fmt = NumberFormat('#,##0.00', 'en_US');

  /// Formats any number as `1,234.33` (thousand separators + 2 decimal places).
  static String fmt(dynamic value) {
    if (value == null) return _fmt.format(0);
    if (value is num) return _fmt.format(value);
    final parsed = num.tryParse(value.toString()) ?? 0;
    return _fmt.format(parsed);
  }
}
