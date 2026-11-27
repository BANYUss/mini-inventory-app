import 'package:intl/intl.dart';

final NumberFormat _rupiahFormatter = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

/// Memformat angka menjadi string mata uang Rupiah tanpa desimal.
///
/// Contoh: `formatRupiah(650000)` -> `"Rp 650.000"`.
String formatRupiah(double amount) {
  final normalized = amount == 0 ? 0.0 : amount;
  return _rupiahFormatter.format(normalized).replaceAll('\u00A0', ' ');
}
