import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'document_widgets.dart';

/// The employee's work shifts for the next two weeks and the coming holidays.
class WorkSchedulePage extends StatelessWidget {
  const WorkSchedulePage({super.key});

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Jadwal Kerja',
    body: AsyncBody<Map<String, dynamic>>(
      interval: const Duration(minutes: 5),
      load: () async => asMap((await Session.instance.api.get('/staff/schedule'))['data']),
      builder: (context, d, reload) {
        final days = asList(d['days']).map(asMap).toList();
        final holidays = asList(d['holidays']).map(asMap).toList();
        final hint = Theme.of(context).hintColor;
        return pageList([
          const SectionTitle('14 hari ke depan'),
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
            child: Column(children: [
              for (var i = 0; i < days.length; i++) ...[
                if (i > 0) Divider(height: 1, color: Theme.of(context).dividerColor.withValues(alpha: .6)),
                _day(context, days[i], today: i == 0),
              ],
            ]),
          ),
          const SectionTitle('Hari libur mendatang'),
          if (holidays.isEmpty)
            Panel(child: Text('Belum ada hari libur terdaftar dalam 90 hari ke depan.', style: TextStyle(color: hint, fontSize: 13)))
          else
            Panel(
              child: Column(children: [
                for (final h in holidays)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(child: Text(str(h['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5))),
                      Text(Fmt.date(h['date'], pattern: 'EEE, d MMM'), style: TextStyle(color: hint, fontSize: 12.5)),
                    ]),
                  ),
              ]),
            ),
        ]);
      },
    ),
  );

  Widget _day(BuildContext context, Map<String, dynamic> day, {required bool today}) {
    final shift = asMap(day['shift']);
    final holiday = str(day['holiday']);
    final (label, color) = shift.isNotEmpty
        ? ('${str(shift['start'])} – ${str(shift['end'])}', brand)
        : holiday.isNotEmpty
            ? ('Libur', rose)
            : day['off'] == true
                ? ('Libur mingguan', Colors.blueGrey)
                : ('Belum dijadwalkan', Colors.blueGrey);
    final sub = [if (shift.isNotEmpty) str(shift['name']), holiday].where((e) => e.isNotEmpty).join(' • ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${today ? 'Hari ini, ' : ''}${Fmt.date(day['date'], pattern: today ? 'd MMM' : 'EEEE, d MMM')}', style: TextStyle(fontWeight: today ? FontWeight.w900 : FontWeight.w700, fontSize: 13.5)),
            if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
          ]),
        ),
        Tag(label, color),
      ]),
    );
  }
}
