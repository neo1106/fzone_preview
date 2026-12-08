import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// What the trainer chose in the template sheet.
class TemplateChoice {
  const TemplateChoice.apply(this.id) : save = false;
  const TemplateChoice.save() : id = null, save = true;
  final int? id;
  final bool save;
}

/// Bottom sheet with the gym's workout templates. Picking one returns [TemplateChoice.apply]; the button at the
/// bottom returns [TemplateChoice.save] ("save this plan as a template").
class WorkoutTemplateSheet extends StatefulWidget {
  const WorkoutTemplateSheet({super.key, required this.canSave});
  final bool canSave;

  @override
  State<WorkoutTemplateSheet> createState() => _WorkoutTemplateSheetState();
}

class _WorkoutTemplateSheetState extends State<WorkoutTemplateSheet> {
  List<Map<String, dynamic>>? _items;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final res = await Session.instance.api.get('/trainer/workout-templates');
      if (mounted) setState(() => _items = asList(res['data']).map(asMap).toList());
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    if (!await confirm(context, 'Hapus template', 'Hapus template "${str(t['name'])}"? Plan yang sudah memakainya tidak terpengaruh.', action: 'Hapus')) return;
    if (!mounted) return;
    final ok = await runAction(context, () => Session.instance.api.delete('/trainer/workout-templates/${t['id']}'), success: 'Template dihapus.');
    if (ok != null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text('Template workout', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text('Pilih template untuk mengisi hari-hari plan. Isinya masih bisa Anda ubah sebelum menyimpan.', style: TextStyle(fontSize: 12.5, color: hint)),
          ),
          Flexible(child: _list(hint)),
          if (widget.canSave)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, const TemplateChoice.save()),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Simpan plan ini sebagai template'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _list(Color hint) {
    if (_error != null) {
      return Padding(padding: const EdgeInsets.all(20), child: ErrorBox('$_error', onRetry: _load));
    }
    final items = _items;
    if (items == null) {
      return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    }
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: brand.withValues(alpha: .10), shape: BoxShape.circle),
            child: const Icon(Icons.bookmarks_outlined, size: 28, color: brand),
          ),
          const SizedBox(height: 10),
          const Text('Belum ada template', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 3),
          Text('Susun plan lalu simpan sebagai template, atau minta admin membuatnya di panel gym.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: hint)),
        ]),
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final t = items[i];
        return Panel(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          onTap: () => Navigator.pop(context, TemplateChoice.apply(toNum(t['id']).toInt())),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(str(t['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text('${toNum(t['days']).toInt()} hari • ${toNum(t['exercises']).toInt()} latihan', style: TextStyle(fontSize: 12.5, color: hint)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (str(t['goal_label']).isNotEmpty) _chip(str(t['goal_label']), brand),
                  if (str(t['level_label']).isNotEmpty) _chip(str(t['level_label']), emerald),
                  if (str(t['style_label']).isNotEmpty) _chip(str(t['style_label']), violet),
                ]),
                if (str(t['description']).isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(str(t['description']), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: hint)),
                ],
              ]),
            ),
            if (t['mine'] == true)
              IconButton(tooltip: 'Hapus template', onPressed: () => _delete(t), icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Color(0xFFDC2626)))
            else
              Icon(Icons.chevron_right_rounded, color: hint),
          ]),
        );
      },
    );
  }

  Widget _chip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
  );
}
