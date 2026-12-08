import 'package:intl/intl.dart';

/// Safe accessors for loosely typed JSON.
Map<String, dynamic> asMap(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

List<dynamic> asList(dynamic v) {
  if (v is List) return v;
  if (v is Map) {
    // Laravel paginator: {data: [...]}
    final d = v['data'];
    if (d is List) return d;
  }
  return const [];
}

String str(dynamic v, [String fallback = '']) {
  final s = '${v ?? ''}'.trim();
  return s.isEmpty || s == 'null' ? fallback : s;
}

/// First non-empty value among [keys].
String pick(Map m, List<String> keys, [String fallback = '']) {
  for (final k in keys) {
    final s = str(m[k]);
    if (s.isNotEmpty) return s;
  }
  return fallback;
}

num toNum(dynamic v) => v is num ? v : (num.tryParse('${v ?? ''}') ?? 0);

class Fmt {
  static final _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  static String rupiah(dynamic v) => _rupiah.format(toNum(v));

  static DateTime? parse(dynamic v) {
    final s = str(v);
    if (s.isEmpty) return null;
    return DateTime.tryParse(s)?.toLocal();
  }

  static String date(dynamic v, {String pattern = 'd MMM yyyy'}) {
    final d = parse(v);
    return d == null ? '-' : DateFormat(pattern, 'id_ID').format(d);
  }

  static String dateTime(dynamic v) => date(v, pattern: 'd MMM yyyy, HH:mm');

  static String time(dynamic v) {
    final s = str(v);
    if (s.isEmpty) return '';
    final d = DateTime.tryParse(s);
    if (d != null && s.contains('-')) return DateFormat('HH:mm').format(d.toLocal());
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  static String weekday(DateTime d) => DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(d);

  static String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
}
