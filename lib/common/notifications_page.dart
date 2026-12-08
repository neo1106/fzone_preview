import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/notifications_hub.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _key = GlobalKey();
  int _version = 0;

  @override
  void initState() {
    super.initState();
    NotificationsHub.instance.arrivals.addListener(_onArrival);
  }

  @override
  void dispose() {
    NotificationsHub.instance.arrivals.removeListener(_onArrival);
    super.dispose();
  }

  /// A notification arrived while this page is open: reload the list.
  void _onArrival() {
    if (mounted) setState(() => _version++);
  }

  String get _base => '${Session.instance.prefix}/notifications';

  Future<List<dynamic>> _load() async {
    final res = await Session.instance.api.get(_base, query: {'per_page': 50});
    return asList(res['data']);
  }

  Future<void> _read(Map n) async {
    if (n['is_read'] == true || n['id'] == null) return;
    await runAction(context, () => Session.instance.api.put('$_base/${n['id']}/read'));
    NotificationsHub.instance.refresh();
    if (mounted) setState(() => _version++);
  }

  Future<void> _readAll() async {
    await runAction(context, () => Session.instance.api.post('$_base/mark-all-read'), success: 'Semua ditandai terbaca.');
    NotificationsHub.instance.refresh();
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Notifikasi',
    actions: [Padding(padding: const EdgeInsets.only(right: 12), child: PillLink('Tandai semua', onTap: _readAll, onDark: true, icon: Icons.done_all_rounded))],
    body: AsyncBody<List<dynamic>>(
      key: ValueKey('$_key$_version'),
      load: _load,
      builder: (context, items, reload) {
        if (items.isEmpty) return pageList(const [EmptyBox('Belum ada notifikasi.', icon: Icons.notifications_none)]);
        return pageList([
          for (final raw in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: () => _read(asMap(raw)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.circle, size: 10, color: asMap(raw)['is_read'] == true ? Colors.transparent : brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(pick(asMap(raw), ['title'], 'Notifikasi'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      if (str(asMap(raw)['message']).isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(str(asMap(raw)['message']), style: const TextStyle(fontSize: 13)),
                      ],
                      const SizedBox(height: 6),
                      Text(Fmt.dateTime(asMap(raw)['created_at']), style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor)),
                    ]),
                  ),
                ]),
              ),
            ),
        ]);
      },
    ),
  );
}
