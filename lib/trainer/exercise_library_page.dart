import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';

const _levels = {'beginner': 'Pemula', 'intermediate': 'Menengah', 'advanced': 'Lanjutan'};

String _level(dynamic v) => _levels[str(v).toLowerCase()] ?? _humanize(v);

String _humanize(dynamic v) {
  final t = str(v).replaceAll('_', ' ').trim();
  return t.isEmpty ? '' : t[0].toUpperCase() + t.substring(1);
}

Color _hex(dynamic v, [Color fallback = brand]) {
  final h = str(v).replaceAll('#', '');
  final n = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return n == null ? fallback : Color(n);
}

const _equipmentLabels = {
  'bodyweight': 'Berat badan', 'dumbbell': 'Dumbbell', 'barbell': 'Barbell', 'cable': 'Kabel', 'machine': 'Mesin',
  'resistance_band': 'Resistance band', 'kettlebell': 'Kettlebell', 'medicine_ball': 'Medicine ball',
  'cardio_equipment': 'Alat kardio', 'other': 'Lainnya',
};

const _equipmentIcons = {
  'bodyweight': Icons.accessibility_new_rounded, 'dumbbell': Icons.fitness_center_rounded, 'barbell': Icons.view_week_rounded,
  'cable': Icons.cable_rounded, 'machine': Icons.precision_manufacturing_rounded, 'resistance_band': Icons.all_inclusive_rounded,
  'kettlebell': Icons.sports_gymnastics_rounded, 'medicine_ball': Icons.sports_basketball_rounded,
  'cardio_equipment': Icons.directions_run_rounded, 'other': Icons.category_rounded,
};

const _equipmentColors = {
  'bodyweight': Color(0xFF059669), 'dumbbell': Color(0xFF4F46E5), 'barbell': Color(0xFFDC2626), 'cable': Color(0xFF0891B2),
  'machine': Color(0xFF7C3AED), 'resistance_band': Color(0xFFD97706), 'kettlebell': Color(0xFFDB2777),
  'medicine_ball': Color(0xFFEA580C), 'cardio_equipment': Color(0xFF0D9488), 'other': Color(0xFF64748B),
};

String _equipmentLabel(dynamic v) => _equipmentLabels[str(v)] ?? _humanize(v);

int _id(Map<String, dynamic> e) => toNum(asMap(e['muscle_group'])['id']).toInt();

/// Rows of two cards of equal height (a plain two-column grid that can live inside a ListView).
Widget _twoColumns(List<Widget> cards) => Column(children: [
  for (var i = 0; i < cards.length; i += 2)
    Padding(
      padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: cards[i]),
          const SizedBox(width: 10),
          Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox.shrink()),
        ]),
      ),
    ),
]);

/// "Pustaka Latihan": the exercise catalogue (read-only). Browse by muscle group or by equipment, or search by name;
/// a card opens that category's exercises.
class ExerciseLibraryPage extends StatefulWidget {
  const ExerciseLibraryPage({super.key});

  @override
  State<ExerciseLibraryPage> createState() => _ExerciseLibraryPageState();
}

class _ExerciseLibraryPageState extends State<ExerciseLibraryPage> {
  String _query = '';

  Future<Map<String, dynamic>> _load() async => asMap((await Session.instance.api.get('/trainer/exercise-library'))['data']);

  void _open(String title, List<Map<String, dynamic>> exercises, List<Map<String, dynamic>> groups, {int? muscle, String? equipment}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SubPage(title: title, body: _ExerciseListPage(exercises: exercises, groups: groups, muscle: muscle, equipment: equipment)),
    ));
  }

  @override
  Widget build(BuildContext context) => AsyncBody<Map<String, dynamic>>(
    load: _load,
    builder: (context, data, reload) {
      final groups = asList(data['muscle_groups']).map(asMap).toList();
      final all = asList(data['exercises']).map(asMap).toList();
      final q = _query.trim().toLowerCase();
      int level(String k) => all.where((e) => str(e['difficulty_level']).toLowerCase() == k).length;

      Widget search = TextField(
        onChanged: (v) => setState(() => _query = v),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Cari latihan…',
          prefixIcon: const Icon(Icons.search_rounded),
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
        ),
      );

      if (q.isNotEmpty) {
        final found = all.where((e) => str(e['name']).toLowerCase().contains(q)).toList();
        final shown = found.take(60).toList();
        return pageList([
          search,
          const SizedBox(height: 12),
          if (found.isEmpty)
            const Panel(child: EmptyBox('Tidak ada latihan yang cocok.', icon: Icons.search_off_rounded))
          else ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 2),
              child: Text(found.length > shown.length ? 'Menampilkan ${shown.length} dari ${found.length} latihan, persempit pencarian' : '${found.length} latihan', style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
            ),
            ResponsiveGrid(gap: 8, children: [for (final e in shown) _ExerciseTile(e)]),
          ],
        ]);
      }

      // equipment present in the catalogue, most used first
      final equipmentCounts = <String, int>{};
      for (final e in all) {
        final k = str(e['equipment_type']);
        if (k.isNotEmpty) equipmentCounts[k] = (equipmentCounts[k] ?? 0) + 1;
      }
      final equipment = equipmentCounts.keys.toList()..sort((a, b) => equipmentCounts[b]!.compareTo(equipmentCounts[a]!));

      return pageList([
        _Hero(total: all.length, groups: groups.length, beginner: level('beginner'), intermediate: level('intermediate'), advanced: level('advanced')),
        const SizedBox(height: 14),
        search,
        const SizedBox(height: 18),
        const SectionTitle('Berdasarkan otot'),
        _twoColumns([
          for (final g in groups.where((g) => toNum(g['count']).toInt() > 0))
            () {
              final inGroup = all.where((e) => _id(e) == toNum(g['id']).toInt()).toList();
              final cover = inGroup.firstWhere((e) => asList(e['images']).isNotEmpty || str(e['animation_gif']).isNotEmpty, orElse: () => <String, dynamic>{});
              return _CategoryCard(
                title: str(g['name']),
                count: inGroup.length,
                samples: inGroup.take(3).map((e) => str(e['name'])).toList(),
                color: _hex(g['color']),
                cover: cover.isEmpty ? null : cover,
                icon: Icons.fitness_center_rounded,
                onTap: () => _open(str(g['name']), all, groups, muscle: toNum(g['id']).toInt()),
              );
            }(),
        ]),
        const SizedBox(height: 22),
        const SectionTitle('Berdasarkan peralatan'),
        _twoColumns([
          for (final k in equipment)
            _CategoryCard(
              title: _equipmentLabel(k),
              count: equipmentCounts[k]!,
              samples: all.where((e) => str(e['equipment_type']) == k).take(3).map((e) => str(e['name'])).toList(),
              color: _equipmentColors[k] ?? const Color(0xFF64748B),
              icon: _equipmentIcons[k] ?? Icons.category_rounded,
              onTap: () => _open(_equipmentLabel(k), all, groups, equipment: k),
            ),
        ]),
      ]);
    },
  );
}

/// A browse card: image (or icon tile), name, how many exercises, and three sample names.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.title, required this.count, required this.samples, required this.color, required this.icon, required this.onTap, this.cover});
  final String title;
  final int count;
  final List<String> samples;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final Map<String, dynamic>? cover;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final imgs = cover == null ? const [] : asList(cover!['images']);
    final url = cover == null ? null : resolveImage(imgs.isNotEmpty ? imgs.first : cover!['animation_gif']);
    Widget tile() => Container(
      color: color.withValues(alpha: .14),
      child: Center(child: Icon(icon, size: 34, color: color)),
    );
    return Panel(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          // the dataset images are square, so a square frame shows them whole
          child: AspectRatio(
            aspectRatio: 1,
            child: url == null ? tile() : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => tile(), loadingBuilder: (_, child, p) => p == null ? child : tile()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
              const SizedBox(width: 6),
              _badge('$count', color),
            ]),
            const SizedBox(height: 6),
            for (final n in samples)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: hint)),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Exercises of one category (a muscle group or an equipment type), narrowed further by the other dimension and by name.
class _ExerciseListPage extends StatefulWidget {
  const _ExerciseListPage({required this.exercises, required this.groups, this.muscle, this.equipment});
  final List<Map<String, dynamic>> exercises;
  final List<Map<String, dynamic>> groups;
  final int? muscle;
  final String? equipment;

  @override
  State<_ExerciseListPage> createState() => _ExerciseListPageState();
}

class _ExerciseListPageState extends State<_ExerciseListPage> {
  String _query = '';
  late int? _muscle = widget.muscle;
  late String? _equipment = widget.equipment;

  @override
  Widget build(BuildContext context) {
    final byMuscle = widget.muscle != null; // opened from a muscle card: offer equipment chips; otherwise muscle chips
    final scope = widget.exercises.where((e) => byMuscle ? _id(e) == widget.muscle : str(e['equipment_type']) == widget.equipment).toList();
    final q = _query.trim().toLowerCase();
    final shown = scope.where((e) {
      if (byMuscle && _equipment != null && str(e['equipment_type']) != _equipment) return false;
      if (!byMuscle && _muscle != null && _id(e) != _muscle) return false;
      return q.isEmpty || str(e['name']).toLowerCase().contains(q);
    }).toList();

    // the other dimension's chips, with how many exercises each has inside this category
    final chips = <MapEntry<Object, String>>[];
    if (byMuscle) {
      final c = <String, int>{};
      for (final e in scope) {
        final k = str(e['equipment_type']);
        if (k.isNotEmpty) c[k] = (c[k] ?? 0) + 1;
      }
      for (final k in (c.keys.toList()..sort((a, b) => c[b]!.compareTo(c[a]!)))) {
        chips.add(MapEntry(k, '${_equipmentLabel(k)} (${c[k]})'));
      }
    } else {
      for (final g in widget.groups) {
        final n = scope.where((e) => _id(e) == toNum(g['id']).toInt()).length;
        if (n > 0) chips.add(MapEntry(toNum(g['id']).toInt(), '${str(g['name'])} ($n)'));
      }
    }
    final selected = byMuscle ? _equipment : _muscle;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      itemCount: shown.isEmpty ? 2 : shown.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari di kategori ini…',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
            if (chips.length > 1) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(label: Text('Semua (${scope.length})'), selected: selected == null, onSelected: (_) => setState(() => byMuscle ? _equipment = null : _muscle = null)),
                  ),
                  for (final c in chips)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c.value),
                        selected: selected == c.key,
                        onSelected: (_) => setState(() => byMuscle ? _equipment = c.key as String : _muscle = c.key as int),
                      ),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 10),
          ]);
        }
        if (shown.isEmpty) return const Panel(child: EmptyBox('Tidak ada latihan yang cocok.', icon: Icons.search_off_rounded));
        return Padding(padding: const EdgeInsets.only(bottom: 8), child: _ExerciseTile(shown[i - 1]));
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.total, required this.groups, required this.beginner, required this.intermediate, required this.advanced});
  final int total;
  final int groups;
  final int beginner;
  final int intermediate;
  final int advanced;

  @override
  Widget build(BuildContext context) => HeroCard(
    colors: const [Color(0xFF1E1B4B), Color(0xFF4338CA), Color(0xFF8B5CF6)],
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const GlassPill('Pustaka latihan', icon: Icons.fitness_center_rounded),
            const SizedBox(height: 12),
            Text('$total', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
            const SizedBox(height: 4),
            const Text('Total latihan', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$groups', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, height: 1)),
          const SizedBox(height: 3),
          const Text('Kelompok otot', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      ]),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _Mini(Icons.sentiment_satisfied_alt_rounded, 'Pemula', beginner)),
        const SizedBox(width: 8),
        Expanded(child: _Mini(Icons.trending_up_rounded, 'Menengah', intermediate)),
        const SizedBox(width: 8),
        Expanded(child: _Mini(Icons.local_fire_department_rounded, 'Lanjutan', advanced)),
      ]),
    ]),
  );
}

class _Mini extends StatelessWidget {
  const _Mini(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: Colors.white, size: 18),
      const SizedBox(height: 8),
      Text('$value', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
    ]),
  );
}

/// Square thumbnail: the exercise photo, or a tinted tile with a dumbbell in the muscle group's colour.
Widget _thumb(Map<String, dynamic> e, double size) {
  final color = _hex(asMap(e['muscle_group'])['color']);
  final imgs = asList(e['images']);
  final url = resolveImage(imgs.isNotEmpty ? imgs.first : e['animation_gif']);
  Widget fallback() => Container(
    color: color.withValues(alpha: .16),
    child: Center(child: Icon(Icons.fitness_center_rounded, size: size * .38, color: color)),
  );
  return ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: SizedBox(
      width: size,
      height: size,
      child: url == null ? fallback() : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback(), loadingBuilder: (_, child, p) => p == null ? child : fallback()),
    ),
  );
}

Widget _badge(String text, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
  child: Text(text, maxLines: 1, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
);

Color _levelColor(String level) => switch (level.toLowerCase()) {
  'beginner' => const Color(0xFF059669),
  'intermediate' => const Color(0xFFD97706),
  'advanced' => const Color(0xFFDC2626),
  _ => const Color(0xFF64748B),
};

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile(this.e);
  final Map<String, dynamic> e;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final group = asMap(e['muscle_group']);
    final gColor = _hex(group['color']);
    final level = str(e['difficulty_level']);
    final equipment = _humanize(e['equipment_type']);
    return Panel(
      padding: const EdgeInsets.all(10),
      onTap: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _ExerciseSheet(e)),
      child: Row(children: [
        _thumb(e, 72),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 72,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(str(e['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              if (str(group['name']).isNotEmpty) _badge(str(group['name']), gColor),
              Row(children: [
                if (level.isNotEmpty) ...[_badge(_level(level), _levelColor(level)), const SizedBox(width: 6)],
                if (equipment.isNotEmpty) Flexible(child: Text(equipment, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: hint))),
              ]),
            ]),
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: hint),
      ]),
    );
  }
}

class _ExerciseSheet extends StatelessWidget {
  const _ExerciseSheet(this.e);
  final Map<String, dynamic> e;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final group = asMap(e['muscle_group']);
    final level = str(e['difficulty_level']);
    final sets = asMap(e['sets']);
    final primary = asList(e['primary_muscles']).map(str).toList();
    final secondary = asList(e['secondary_muscles']).map(str).toList();
    final video = str(e['video_url']);
    final imgs = asList(e['images']).map(resolveImage).whereType<String>().toList();
    final gifUrl = resolveImage(e['animation_gif']);
    final attribution = str(e['attribution']);

    Widget section(String title, String? body) => (body == null || body.trim().isEmpty)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
              const SizedBox(height: 4),
              Text(body, style: TextStyle(height: 1.45, color: hint)),
            ]),
          );

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), shrinkWrap: true, children: [
          Row(children: [
            _thumb(e, 76),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(str(e['name']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (str(group['name']).isNotEmpty) _badge(str(group['name']), _hex(group['color'])),
                  if (level.isNotEmpty) _badge(_level(level), _levelColor(level)),
                  if (_humanize(e['equipment_type']).isNotEmpty) _badge(_humanize(e['equipment_type']), const Color(0xFF64748B)),
                  if (_humanize(e['exercise_type']).isNotEmpty) _badge(_humanize(e['exercise_type']), brand),
                ]),
              ]),
            ),
          ]),
          if (sets['sets'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Panel(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Icon(Icons.repeat_rounded, color: brand),
                  const SizedBox(width: 10),
                  Text('Saran: ${toNum(sets['sets']).toInt()} set${str(sets['reps']).isEmpty ? '' : ' × ${str(sets['reps'])} repetisi'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          if (gifUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Center(
                // the animation is the demonstration; the dataset only provides 180×180, so it is shown at its own size
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(gifUrl, width: 180, height: 180, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                ),
              ),
            ),
          if (imgs.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: imgs.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(imgs[i], height: 110, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())),
                ),
              ),
            ),
          section('Deskripsi', str(e['description'])),
          section('Cara melakukan', str(e['instructions'])),
          if (primary.isNotEmpty) section('Otot utama', primary.map(_humanize).join(', ')),
          if (secondary.isNotEmpty) section('Otot pendukung', secondary.map(_humanize).join(', ')),
          section('Tips keamanan', str(e['safety_tips'])),
          section('Kesalahan umum', str(e['common_mistakes'])),
          if (video.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: OutlinedButton.icon(
                onPressed: () async {
                  final uri = Uri.tryParse(video);
                  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                icon: const Icon(Icons.play_circle_outline_rounded),
                label: const Text('Lihat video demonstrasi'),
              ),
            ),
          if (attribution.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Center(child: Text('Media: $attribution', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: hint))),
            ),
          if (str(e['description']).isEmpty && str(e['instructions']).isEmpty && video.isEmpty && imgs.isEmpty && gifUrl == null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Center(child: Text('Detail latihan ini belum dilengkapi.', style: TextStyle(color: hint))),
            ),
        ]),
      ),
    );
  }
}
