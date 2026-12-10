/// Nama bulan singkat Bahasa Indonesia (indeks 0 = Jan .. 11 = Des).
const List<String> kShortMonthsId = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Memformat angka menjadi string mata uang Rupiah (contoh: `Rp20.000` atau `Rp 20.000`).
String formatRupiah(dynamic rawValue, {bool withSpace = false}) {
  final numeric = rawValue is num
      ? rawValue.round()
      : (double.tryParse(rawValue?.toString() ?? '0')?.round() ?? 0);
  final str = numeric.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    if (i > 0 && (str.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(str[i]);
  }
  final prefix = withSpace ? 'Rp ' : 'Rp';
  return '${numeric < 0 ? '-' : ''}$prefix$buffer';
}
