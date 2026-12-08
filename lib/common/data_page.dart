import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Reads any API endpoint and renders the result: a list becomes cards, an object
/// becomes labelled rows. Used for secondary screens whose shape varies.
class DataPage extends StatelessWidget {
  const DataPage({super.key, required this.title, required this.path, this.query, this.emptyText = 'Belum ada data.'});
  final String title;
  final String path;
  final Map<String, dynamic>? query;
  final String emptyText;

  @override
  Widget build(BuildContext context) => SubPage(
    title: title,
    body: AsyncBody<dynamic>(
      load: () async {
        final res = await Session.instance.api.get(path, query: query);
        return res['data'] ?? res;
      },
      builder: (context, data, reload) => DataView(data: data, emptyText: emptyText),
    ),
  );
}

class DataView extends StatelessWidget {
  const DataView({super.key, required this.data, this.emptyText = 'Belum ada data.', this.onTapItem});
  final dynamic data;
  final String emptyText;
  final void Function(Map<String, dynamic> item)? onTapItem;

  @override
  Widget build(BuildContext context) {
    final list = _findList(data);
    if (list != null) {
      if (list.isEmpty) return pageList([EmptyBox(emptyText)]);
      return pageList([
        for (final item in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: item is Map
                ? ItemCard(item: asMap(item), onTap: onTapItem == null ? null : () => onTapItem!(asMap(item)))
                : Panel(child: Text('$item')),
          ),
      ]);
    }
    final map = asMap(data);
    if (map.isEmpty) return pageList([EmptyBox(emptyText)]);
    return pageList([Panel(child: KeyValueRows(map))]);
  }

  /// A list directly, a paginator {data: []}, or an object holding exactly one list.
  static List<dynamic>? _findList(dynamic v) {
    if (v is List) return v;
    if (v is Map) {
      if (v['data'] is List) return v['data'] as List;
      final lists = v.values.whereType<List>().toList();
      final scalars = v.values.where((x) => x is! List && x is! Map).length;
      if (lists.length == 1 && scalars <= 2) return lists.first;
    }
    return null;
  }
}

const _titleKeys = ['title', 'name', 'program_name', 'package_name', 'membership_name', 'class_name', 'client_name', 'member_name', 'label', 'type', 'description'];
const _hiddenKeys = {'id', 'tenant_id', 'created_at', 'updated_at', 'deleted_at', 'photo', 'avatar', 'image', 'photo_url'};

/// Generic card: best-guess title, then labelled details.
class ItemCard extends StatelessWidget {
  const ItemCard({super.key, required this.item, this.onTap});
  final Map<String, dynamic> item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = pick(item, _titleKeys, 'Item #${str(item['id'], '-')}');
    final status = str(item['status']);
    final rest = Map<String, dynamic>.from(item)
      ..removeWhere((k, v) => _hiddenKeys.contains(k) || k == 'status' || str(item[k]) == title && _titleKeys.contains(k));
    return Panel(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
          if (status.isNotEmpty) StatusChip(status),
        ]),
        if (rest.isNotEmpty) ...[const SizedBox(height: 10), KeyValueRows(rest, limit: 6)],
      ]),
    );
  }
}

String humanize(String key) {
  final words = key.replaceAll('_', ' ').trim();
  return words.isEmpty ? key : words[0].toUpperCase() + words.substring(1);
}

/// Compact display of a JSON value. Nested objects/lists are summarised.
String _display(String key, dynamic v) {
  if (v == null) return '';
  if (v is bool) return v ? 'Ya' : 'Tidak';
  if (v is num) {
    final k = key.toLowerCase();
    if (k.contains('price') || k.contains('amount') || k.contains('fee') || k.contains('commission') || k.contains('revenue') || k.contains('total_paid')) {
      return Fmt.rupiah(v);
    }
    return '$v';
  }
  if (v is String) {
    if (RegExp(r'^\d{4}-\d{2}-\d{2}([T ]\d{2}:\d{2})?').hasMatch(v)) {
      return v.length > 10 ? Fmt.dateTime(v) : Fmt.date(v);
    }
    return v;
  }
  if (v is List) return v.isEmpty ? '' : '${v.length} item';
  if (v is Map) return '';
  return '$v';
}

class KeyValueRows extends StatelessWidget {
  const KeyValueRows(this.map, {super.key, this.limit});
  final Map<String, dynamic> map;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    var entries = map.entries.where((e) => !_hiddenKeys.contains(e.key)).toList();
    if (limit != null && entries.length > limit!) entries = entries.take(limit!).toList();
    final rows = <Widget>[];
    for (final e in entries) {
      final v = e.value;
      if (v is Map && v.isNotEmpty) {
        rows.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text(humanize(e.key), style: const TextStyle(fontWeight: FontWeight.w800)),
        ));
        rows.add(Padding(padding: const EdgeInsets.only(left: 10), child: KeyValueRows(asMap(v), limit: limit)));
        continue;
      }
      final text = _display(e.key, v);
      if (text.isEmpty) continue;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 128, child: Text(humanize(e.key), style: TextStyle(fontSize: 12.5, color: hint))),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
        ]),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }
}
