import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'pay_sheet.dart';

/// Class schedule (book) and the member's own bookings.
class ClassesPage extends StatelessWidget {
  const ClassesPage({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: TabBar(tabs: [Tab(text: 'Jadwal'), Tab(text: 'Booking saya')]),
      ),
      const Expanded(child: TabBarView(children: [_SchedulePane(), _BookingsPane()])),
    ]),
  );
}

class _SchedulePane extends StatefulWidget {
  const _SchedulePane();

  @override
  State<_SchedulePane> createState() => _SchedulePaneState();
}

class _SchedulePaneState extends State<_SchedulePane> with AutomaticKeepAliveClientMixin {
  DateTime _day = DateTime.now();
  int _version = 0;
  int? _busyId;

  @override
  bool get wantKeepAlive => true;

  Future<List<Map<String, dynamic>>> _load() async {
    final d = Fmt.ymd(_day);
    final res = await Session.instance.api.get('/member/classes/schedule', query: {'start_date': d, 'end_date': d});
    return asList(res['data']).map(asMap).toList();
  }

  Future<void> _book(Map<String, dynamic> s) async {
    final klass = asMap(s['gym_class']);
    final name = pick(klass, ['name'], 'kelas ini');
    final price = toNum(s['price'] ?? klass['price']);
    final free = s['is_free_for_member'] == true || price <= 0;

    if (!free) {
      // Paid class: choose class credit, Duitku or the cashier.
      final booked = await showPaySheet(
        context,
        Product(kind: ProductKind.classBooking, id: toNum(s['id']).toInt(), name: '$name • ${Fmt.time(s['start_time'])}', price: price, raw: {'class_id': s['class_id'] ?? klass['id']}),
      );
      if (booked == true && mounted) setState(() => _version++);
      return;
    }

    if (!await confirm(context, 'Booking kelas', 'Booking $name pukul ${Fmt.time(s['start_time'])}?', action: 'Booking')) return;
    setState(() => _busyId = s['id'] as int?);
    try {
      final res = await Session.instance.api.post('/member/classes/${s['id']}/book');
      if (mounted) toast(context, str(res['message'], 'Booking berhasil.'));
      if (mounted) setState(() => _version++);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final days = List.generate(14, (i) => DateTime.now().add(Duration(days: i)));
    return Column(children: [
      SizedBox(
        height: 86,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          itemCount: days.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final d = days[i];
            final selected = Fmt.ymd(d) == Fmt.ymd(_day);
            return InkWell(
              onTap: () => setState(() {
                _day = d;
                _version++;
              }),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 54,
                decoration: BoxDecoration(
                  color: selected ? brand : Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: selected ? brand : Theme.of(context).dividerColor),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(Fmt.date(d.toIso8601String(), pattern: 'EEE'), style: TextStyle(fontSize: 11, color: selected ? Colors.white70 : null)),
                  Text('${d.day}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: selected ? Colors.white : null)),
                ]),
              ),
            );
          },
        ),
      ),
      Expanded(
        child: AsyncBody<List<Map<String, dynamic>>>(
          key: ValueKey('$_version${Fmt.ymd(_day)}'),
          load: _load,
          builder: (context, items, reload) {
            if (items.isEmpty) return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), const [EmptyBox('Tidak ada kelas pada tanggal ini.', icon: Icons.event_busy_outlined)]);
            return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), [
              ResponsiveGrid(gap: 10, children: [
                for (final s in items) _ScheduleTile(schedule: s, busy: _busyId == s['id'], onBook: () => _book(s)),
              ]),
            ]);
          },
        ),
      ),
    ]);
  }
}

class _ScheduleTile extends StatelessWidget {
  const _ScheduleTile({required this.schedule, required this.busy, required this.onBook});
  final Map<String, dynamic> schedule;
  final bool busy;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final klass = asMap(schedule['gym_class']);
    final booked = schedule['is_booked'] == true;
    final canBook = schedule['can_book'] != false && !booked;
    final slots = schedule['available_slots'];
    final price = toNum(schedule['price'] ?? klass['price']);
    final hint = Theme.of(context).hintColor;
    return Panel(
      child: Row(children: [
        Column(children: [
          Text(Fmt.time(schedule['start_time']), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          Text(Fmt.time(schedule['end_time']), style: TextStyle(fontSize: 12, color: hint)),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(pick(klass, ['name'], 'Kelas'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              [pick(schedule, ['trainer_name']), pick(schedule, ['location']), if (slots != null) 'Sisa $slots slot'].where((e) => e.isNotEmpty).join(' • '),
              style: TextStyle(fontSize: 12.5, color: hint),
            ),
            if (schedule['is_free_for_member'] == true)
              const Text('Gratis untuk level Anda', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: emerald))
            else if (price > 0)
              Text(Fmt.rupiah(price), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]),
        ),
        const SizedBox(width: 8),
        booked
            ? const StatusChip('booked')
            : FilledButton(
                onPressed: canBook && !busy ? onBook : null,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
                child: busy ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Text(canBook ? 'Booking' : 'Penuh'),
              ),
      ]),
    );
  }
}

class _BookingsPane extends StatefulWidget {
  const _BookingsPane();

  @override
  State<_BookingsPane> createState() => _BookingsPaneState();
}

class _BookingsPaneState extends State<_BookingsPane> with AutomaticKeepAliveClientMixin {
  int _version = 0;

  @override
  bool get wantKeepAlive => true;

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await Session.instance.api.get('/member/classes/my-bookings');
    return asList(res['data']).map(asMap).toList();
  }

  Future<void> _cancel(Map<String, dynamic> b) async {
    if (!await confirm(context, 'Batalkan booking', 'Batalkan booking kelas ini?', action: 'Batalkan')) return;
    if (!mounted) return;
    final ok = await runAction(context, () => Session.instance.api.delete('/member/classes/bookings/${b['id']}'), success: 'Booking dibatalkan.');
    if (ok != null && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AsyncBody<List<Map<String, dynamic>>>(
      key: ValueKey(_version),
      load: _load,
      builder: (context, items, reload) {
        if (items.isEmpty) return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), const [EmptyBox('Belum ada booking kelas.', icon: Icons.event_busy_outlined)]);
        return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), [
          for (final b in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(pick(asMap(asMap(b['class_schedule'])['gym_class']), ['name'], pick(b, ['class_name'], 'Kelas')),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(
                        '${Fmt.date(asMap(b['class_schedule'])['date'], pattern: 'EEE, d MMM yyyy')} • ${Fmt.time(asMap(b['class_schedule'])['start_time'])}',
                        style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor),
                      ),
                      if (pick(b, ['trainer_name']).isNotEmpty)
                        Text(pick(b, ['trainer_name']), style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    StatusChip(str(b['status'])),
                    if (str(b['status']) == 'booked')
                      TextButton(onPressed: () => _cancel(b), child: const Text('Batalkan')),
                  ]),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}
