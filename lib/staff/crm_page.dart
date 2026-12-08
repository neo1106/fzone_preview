import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../trainer/document_widgets.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';

const _green = Color(0xFF059669);

Future<void> openWhatsapp(BuildContext context, String url) async {
  final ok = url.isNotEmpty && await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'WhatsApp tidak bisa dibuka. Periksa nomor member.', error: true);
}

Map<String, String> _options(dynamic v) => {for (final e in asMap(v).entries) e.key: str(e.value)};

/// CRM. Marketing accounts get their own clients first; managers see everyone, with who brought each client.
class CrmPage extends StatelessWidget {
  const CrmPage({super.key, this.tab = 0, this.filter = 'expiring'});

  /// 0 = clients, 2 = prospects (on the marketing layout).
  final int tab;

  /// Starting filter of the own-clients tab.
  final String filter;

  @override
  Widget build(BuildContext context) {
    final user = Session.instance.user;
    final own = user['layout'] == 'marketing' || ((user['roles'] as List?) ?? const []).contains('marketing');
    return DefaultTabController(
      length: own ? 3 : 2,
      initialIndex: own ? tab : (tab == 2 ? 1 : 0),
      child: SubPage(
        title: 'CRM',
        body: Column(children: [
          _Segments([if (own) 'Klien saya', own ? 'Semua' : 'Semua klien', own ? 'Lead' : 'Calon member']),
          Expanded(child: TabBarView(children: [if (own) _MyClients(filter), const _Renewals(), const _Leads()])),
        ]),
      ),
    );
  }
}

/// Segmented control that drives the tabs.
class _Segments extends StatelessWidget {
  const _Segments(this.labels);
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: brand.withValues(alpha: dark ? .18 : .08), borderRadius: BorderRadius.circular(16)),
      child: TabBar(
        tabs: [for (final l in labels) Tab(height: 38, text: l)],
        indicator: BoxDecoration(
          color: dark ? const Color(0xFF1E2A44) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: dark ? null : [BoxShadow(color: ink.withValues(alpha: .08), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(12),
        labelColor: dark ? Colors.white : brand,
        unselectedLabelColor: Theme.of(context).hintColor,
        labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
  }
}

/// Search field with an optional filter button showing how many filters are on.
class _SearchBar extends StatefulWidget {
  const _SearchBar({required this.onSearch, this.onFilter, this.filters = 0});
  final ValueChanged<String> onSearch;
  final VoidCallback? onFilter;
  final int filters;

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final _text = TextEditingController();
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 500), () => widget.onSearch(v.trim()));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = dark ? const Color(0xFF111A2E) : Colors.white;
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: brand.withValues(alpha: .12)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _text,
            onChanged: _changed,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari nama, telepon, kode',
              hintStyle: TextStyle(color: Theme.of(context).hintColor, fontSize: 13.5),
              isDense: true,
              filled: true,
              fillColor: surface,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _text.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _text.clear();
                        _changed('');
                      },
                    ),
              border: border,
              enabledBorder: border,
            ),
          ),
        ),
        if (widget.onFilter != null) ...[
          const SizedBox(width: 10),
          Badge(
            isLabelVisible: widget.filters > 0,
            label: Text('${widget.filters}'),
            child: Material(
              color: widget.filters > 0 ? brand : surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: widget.onFilter,
                borderRadius: BorderRadius.circular(14),
                child: Tooltip(message: 'Saringan', child: SizedBox(height: 46, width: 46, child: Icon(Icons.tune_rounded, size: 21, color: widget.filters > 0 ? Colors.white : brand))),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// One scrolling row of choices.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.options, required this.value, required this.onPick});
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
    child: Row(children: [
      for (final o in options) ...[PickChip(o.$2, selected: value == o.$1, onTap: () => onPick(o.$1)), const SizedBox(width: 8)],
    ]),
  );
}

/// Sheet to record a contact with one of the account's clients.
Future<void> logClientContact(BuildContext context, Map<String, dynamic> client, dynamic results, dynamic channels, VoidCallback onLogged, {String? product}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ContactForm(name: str(client['name']), path: '/staff/crm/renewals/${client['member_id']}/contact', product: product ?? str(client['product'], 'membership'), results: _options(results), channels: _options(channels)),
  );
  if (saved == true && context.mounted) {
    toast(context, 'Kontak dicatat.');
    onLogged();
  }
}

/// Compact tinted button used at the foot of a card.
class _Action extends StatelessWidget {
  const _Action(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: color.withValues(alpha: .11),
    borderRadius: BorderRadius.circular(11),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      ),
    ),
  );
}

/// How soon the package ends, as a small dated block.
class _DaysBadge extends StatelessWidget {
  const _DaysBadge(this.days);
  final int? days;

  @override
  Widget build(BuildContext context) {
    final d = days;
    final color = d == null ? Colors.blueGrey : (d < 0 ? amber : (d <= 7 ? rose : brand));
    final big = d == null ? '-' : (d == 0 ? '0' : '${d.abs()}');
    final small = d == null ? '' : (d < 0 ? 'hari lalu' : (d == 0 ? 'hari ini' : 'hari lagi'));
    return Container(
      width: 62,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(color: color.withValues(alpha: .11), borderRadius: BorderRadius.circular(13)),
      child: Column(children: [
        Text(big, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w900, height: 1.1)),
        Text(small, style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

int? _daysUntil(dynamic date) {
  final end = Fmt.parse(date);
  if (end == null) return null;
  final now = DateTime.now();
  return DateTime.utc(end.year, end.month, end.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}

/// A client: who, which package, how soon it ends, and what to do. [footer] says who brought them or when they were contacted.
class ClientCard extends StatelessWidget {
  const ClientCard({super.key, required this.client, this.footer, required this.onWhatsapp, this.onLog});
  final Map<String, dynamic> client;
  final Widget? footer;
  final VoidCallback onWhatsapp;

  /// Null for accounts that may only look.
  final VoidCallback? onLog;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final days = client['days_left'] == null ? _daysUntil(client['end_date']) : toNum(client['days_left']).toInt();
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Avatar(name: str(client['name'], '?'), photo: client['photo'], size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(str(client['name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
              const SizedBox(height: 2),
              Text(str(client['package'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12)),
              Text('Berakhir ${Fmt.date(client['end_date'])}', style: TextStyle(color: hint, fontSize: 12)),
            ]),
          ),
          const SizedBox(width: 10),
          _DaysBadge(days),
        ]),
        if (footer != null) Padding(padding: const EdgeInsets.only(top: 10), child: footer),
        const SizedBox(height: 10),
        Divider(height: 1, color: hint.withValues(alpha: .18)),
        const SizedBox(height: 10),
        Row(children: [
          if (onLog != null) ...[Expanded(child: _Action('Catat kontak', Icons.edit_note_rounded, brand, onLog!)), const SizedBox(width: 8)],
          Expanded(child: _Action('WhatsApp', Icons.chat_rounded, _green, onWhatsapp)),
        ]),
      ]),
    );
  }
}

/// One line of context on a card: who brought the client, or when they were contacted.
class _Foot extends StatelessWidget {
  const _Foot(this.icon, this.title, this.subtitle, {this.color});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 16, color: color ?? hint),
      const SizedBox(width: 7),
      Expanded(
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: title, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
            if (subtitle.isNotEmpty) TextSpan(text: '  •  $subtitle', style: TextStyle(color: hint)),
          ]),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
      ),
    ]);
  }
}

/// List that fetches the next page as the end comes into view, with no upper limit.
class _PagedList extends StatefulWidget {
  const _PagedList({super.key, required this.path, required this.query, required this.item, required this.empty, this.caption = '', this.onData});
  final String path;
  final Map<String, dynamic> query;
  final Widget Function(Map<String, dynamic> row, Map<String, dynamic> data, VoidCallback reload) item;
  final String empty;

  /// Shown after the total, e.g. the filters in use.
  final String caption;
  final ValueChanged<Map<String, dynamic>>? onData;

  @override
  State<_PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<_PagedList> {
  final List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic>? _data;
  int _page = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> _next() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = asMap((await Session.instance.api.get(widget.path, query: {...widget.query, 'page': _page + 1}))['data']);
      if (!mounted) return;
      widget.onData?.call(data);
      setState(() {
        _data = data;
        _page++;
        _rows.addAll(asList(data['rows']).map(asMap));
        _busy = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _reload() async {
    setState(() {
      _rows.clear();
      _page = 0;
    });
    await _next();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final more = data?['has_more'] == true;
    final total = toNum(data?['total']).toInt();
    return RefreshIndicator(
      onRefresh: _reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600 && more && _error == null) _next();
          return false;
        },
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
          itemCount: _rows.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              if (data == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                child: Text(
                  ['$total klien', widget.caption].where((e) => e.isNotEmpty).join('  •  '),
                  style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              );
            }
            if (i == _rows.length + 1) {
              if (_error != null) return Column(children: [Text(_error!), TextButton(onPressed: _next, child: const Text('Coba lagi'))]);
              if (_busy) return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
              if (_rows.isEmpty) return Panel(child: EmptyBox(widget.empty, icon: Icons.people_outline_rounded));
              return more ? TextButton(onPressed: _next, child: const Text('Muat lebih banyak')) : const SizedBox.shrink();
            }
            return Padding(padding: const EdgeInsets.only(bottom: 10), child: widget.item(_rows[i - 1], data!, _reload));
          },
        ),
      ),
    );
  }
}

class _MyClients extends StatefulWidget {
  const _MyClients(this.filter);
  final String filter;

  @override
  State<_MyClients> createState() => _MyClientsState();
}

class _MyClientsState extends State<_MyClients> {
  late String _filter = widget.filter;
  String _search = '';

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _SearchBar(onSearch: (v) => setState(() => _search = v)),
    _ChoiceRow(options: const [('expiring', 'Akan habis'), ('expired', 'Baru habis'), ('active', 'Aktif'), ('all', 'Semua')], value: _filter, onPick: (v) => setState(() => _filter = v)),
    Expanded(
      child: _PagedList(
        key: ValueKey('$_filter$_search'),
        path: '/staff/crm/clients',
        query: {'filter': _filter, 'search': _search},
        empty: 'Tidak ada klien pada saringan ini.',
        item: (r, d, reload) {
          final contacted = str(r['last_contact']);
          return ClientCard(
            client: r,
            footer: contacted.isEmpty
                ? const _Foot(Icons.schedule_rounded, 'Belum dihubungi', '')
                : _Foot(Icons.check_circle_rounded, 'Dihubungi ${Fmt.date(contacted, pattern: 'd MMM')}', str(r['last_result']), color: _green),
            onWhatsapp: () => openWhatsapp(context, str(r['whatsapp'])),
            onLog: d['can_create'] == false ? null : () => logClientContact(context, r, d['results'], d['channels'], reload),
          );
        },
      ),
    ),
  ]);
}

class _Renewals extends StatefulWidget {
  const _Renewals();

  @override
  State<_Renewals> createState() => _RenewalsState();
}

/// Filters picked in the sheet; the time window stays as chips on the page.
class _Filters {
  const _Filters({this.product = 'membership', this.who, this.mine = false});
  final String product;

  /// null = everyone, 'none' = not brought by anyone, otherwise a staff user id.
  final String? who;
  final bool mine;

  int get active => (product == 'membership' ? 0 : 1) + (who == null ? 0 : 1) + (mine ? 1 : 0);
}

class _RenewalsState extends State<_Renewals> {
  _Filters _filters = const _Filters();
  String _window = 'soon30';
  String _search = '';

  /// Staff who brought the listed clients, from the last response.
  List<Map<String, dynamic>> _marketers = const [];
  int _none = 0;

  Future<void> _openFilters() async {
    final picked = await showModalBottomSheet<_Filters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _FilterSheet(_filters, _marketers, _none),
    );
    if (picked != null && mounted) setState(() => _filters = picked);
  }

  String get _caption {
    final name = _marketers.where((m) => str(m['id']) == _filters.who).map((m) => str(m['name'])).firstOrNull;
    return [
      _filters.product == 'pt' ? 'PT' : 'Membership',
      if (_filters.who == 'none') 'Tanpa marketing' else if (name != null) name,
      if (_filters.mine) 'PIC saya',
    ].join('  •  ');
  }

  Widget _card(Map<String, dynamic> r, Map<String, dynamic> d, VoidCallback reload) {
    final by = str(r['marketing']);
    final follow = [str(r['last_result']), if (str(r['next_follow_up']).isNotEmpty) 'hubungi lagi ${Fmt.date(r['next_follow_up'], pattern: 'd MMM')}', if (str(r['pic']).isNotEmpty) 'PIC ${str(r['pic'])}'].where((e) => e.isNotEmpty).join(' • ');
    return ClientCard(
      client: r,
      footer: _Foot(Icons.campaign_rounded, by.isEmpty ? 'Tanpa marketing' : 'Marketing: $by', follow, color: by.isEmpty ? null : violet),
      onWhatsapp: () => openWhatsapp(context, str(r['whatsapp'])),
      // Logging a contact needs crm.create.
      onLog: d['can_create'] == true ? () => logClientContact(context, r, d['results'], d['channels'], reload, product: _filters.product) : null,
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _SearchBar(onSearch: (v) => setState(() => _search = v), onFilter: _openFilters, filters: _filters.active),
    _ChoiceRow(
      options: const [('soon7', '≤ 7 hari'), ('soon30', '≤ 30 hari'), ('past30', 'Baru habis'), ('past90', 'Habis 31–90 hari'), ('old', 'Habis > 90 hari')],
      value: _window,
      onPick: (v) => setState(() => _window = v),
    ),
    Expanded(
      child: _PagedList(
        key: ValueKey('${_filters.product}$_window${_filters.mine}$_search${_filters.who}'),
        path: '/staff/crm/renewals',
        query: {'product': _filters.product, 'window': _window, 'search': _search, 'mine': _filters.mine ? 1 : 0, 'marketing': ?_filters.who},
        empty: 'Tidak ada member pada saringan ini.',
        caption: _caption,
        onData: (d) => setState(() {
          _marketers = asList(d['marketers']).map(asMap).toList();
          _none = toNum(d['none_count']).toInt();
        }),
        item: _card,
      ),
    ),
  ]);
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet(this.initial, this.marketers, this.none);
  final _Filters initial;
  final List<Map<String, dynamic>> marketers;
  final int none;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _product = widget.initial.product;
  late String? _who = widget.initial.who;
  late bool _mine = widget.initial.mine;

  Widget _person(String? id, String name, int? count) {
    final selected = _who == id;
    return InkWell(
      onTap: () => setState(() => _who = id),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(children: [
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 20, color: selected ? brand : Theme.of(context).hintColor),
          const SizedBox(width: 10),
          Expanded(child: Text(name, style: TextStyle(fontWeight: selected ? FontWeight.w900 : FontWeight.w600))),
          if (count != null) Text('$count', style: TextStyle(color: Theme.of(context).hintColor, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Saringan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        const FieldLabel('Produk'),
        Wrap(spacing: 8, children: [
          PickChip('Membership', selected: _product == 'membership', onTap: () => setState(() => _product = 'membership')),
          PickChip('Private Training', selected: _product == 'pt', onTap: () => setState(() => _product = 'pt')),
        ]),
        const FieldLabel('Marketing yang membawa'),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            _person(null, 'Semua marketing', null),
            for (final m in widget.marketers) _person(str(m['id']), str(m['name']), toNum(m['count']).toInt()),
            if (widget.none > 0) _person('none', 'Tanpa marketing', widget.none),
          ]),
        ),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Hanya yang PIC-nya saya', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)), value: _mine, onChanged: (v) => setState(() => _mine = v)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context, const _Filters()), child: const Text('Atur ulang'))),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _Filters(product: _product, who: _who, mine: _mine)),
              style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white),
              child: const Text('Terapkan'),
            ),
          ),
        ]),
      ]),
    ),
  );
}

class _ContactForm extends StatefulWidget {
  const _ContactForm({required this.name, required this.path, required this.product, required this.results, required this.channels});
  final String name;
  final String path;
  final String product;
  final Map<String, String> results;
  final Map<String, String> channels;

  @override
  State<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<_ContactForm> {
  final _note = TextEditingController();
  String _channel = 'wa';
  String? _result;
  DateTime? _next;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.api.post(widget.path, body: {'product': widget.product, 'channel': _channel, 'result': _result, 'note': _note.text.trim(), 'next_follow_up': _next == null ? null : Fmt.ymd(_next!)});
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => RequestSheet(
    icon: Icons.forum_rounded,
    title: 'Catat kontak',
    subtitle: widget.name,
    sendLabel: 'Simpan',
    busy: _busy,
    error: _error,
    onSend: _result == null ? null : _send,
    children: [
      const FieldLabel('Cara menghubungi'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in widget.channels.entries) PickChip(e.value, selected: _channel == e.key, onTap: () => setState(() => _channel = e.key))]),
      const FieldLabel('Hasil'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in widget.results.entries) PickChip(e.value, selected: _result == e.key, onTap: () => setState(() => _result = e.key))]),
      const FieldLabel('Hubungi lagi (opsional)'),
      OutlinedButton.icon(
        onPressed: () async {
          final now = DateTime.now();
          final d = await showDatePicker(context: context, initialDate: _next ?? now, firstDate: now, lastDate: now.add(const Duration(days: 365)));
          if (d != null && mounted) setState(() => _next = d);
        },
        icon: const Icon(Icons.event_rounded),
        label: Text(_next == null ? 'Pilih tanggal' : Fmt.date(Fmt.ymd(_next!))),
      ),
      const FieldLabel('Catatan'),
      TextField(controller: _note, minLines: 2, maxLines: 4, maxLength: 1000, decoration: softInput('Kebutuhan atau keberatan member')),
    ],
  );
}

class _Leads extends StatefulWidget {
  const _Leads();

  @override
  State<_Leads> createState() => _LeadsState();
}

class _LeadsState extends State<_Leads> {
  int _version = 0;
  String _stage = '';

  Future<void> _sheet(Widget form, String message) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => form);
    if (saved == true && mounted) {
      toast(context, message);
      setState(() => _version++);
    }
  }

  Color _stageColor(String stage) => switch (stage) {
    'won' => _green,
    'lost' => rose,
    'trial' || 'offer' => violet,
    'contacted' => amber,
    _ => brand,
  };

  Widget _card(Map<String, dynamic> l, Map<String, String> stages, Map<String, dynamic> d) {
    final hint = Theme.of(context).hintColor;
    final stage = str(l['stage']);
    final next = str(l['next_follow_up']);
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Avatar(name: str(l['name'], '?'), size: 46, photo: null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(str(l['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
              const SizedBox(height: 2),
              Text(str(l['phone']), style: TextStyle(color: hint, fontSize: 12)),
              Text([str(l['interest']), str(l['source'])].where((e) => e.isNotEmpty).join(' • '), style: TextStyle(color: hint, fontSize: 12)),
            ]),
          ),
          Tag(stages[stage] ?? stage, _stageColor(stage)),
        ]),
        if (next.isNotEmpty || str(l['notes']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              [if (next.isNotEmpty) 'Hubungi lagi ${Fmt.date(next)}', str(l['notes'])].where((e) => e.isNotEmpty).join(' • '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: hint, fontSize: 12),
            ),
          ),
        const SizedBox(height: 8),
        _Foot(Icons.badge_rounded, str(l['pic']).isEmpty ? 'Belum ada PIC' : 'PIC ${str(l['pic'])}', ''),
        const SizedBox(height: 10),
        Divider(height: 1, color: hint.withValues(alpha: .18)),
        const SizedBox(height: 10),
        Row(children: [
          if (d['can_edit'] == true) ...[
            Expanded(child: _Action('Perbarui', Icons.edit_rounded, brand, () => _sheet(_StageForm(lead: l, stages: stages, results: _options(d['results'])), 'Calon member diperbarui.'))),
            const SizedBox(width: 8),
          ],
          Expanded(child: _Action('WhatsApp', Icons.chat_rounded, _green, () => openWhatsapp(context, str(l['whatsapp'])))),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => AsyncBody<Map<String, dynamic>>(
    key: ValueKey(_version),
    interval: const Duration(minutes: 2),
    load: () async => asMap((await Session.instance.api.get('/staff/crm/leads'))['data']),
    builder: (context, d, reload) {
      final all = asList(d['rows']).map(asMap).toList();
      final stages = _options(d['stages']);
      final rows = _stage.isEmpty ? all : all.where((l) => l['stage'] == _stage).toList();
      return pageList([
        if (d['can_create'] == true) ...[
          FilledButton.icon(
            onPressed: () => _sheet(_LeadForm(sources: _options(d['sources']), interests: _options(d['interests'])), 'Calon member ditambahkan.'),
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
            label: const Text('Tambah calon member'),
            style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 48)),
          ),
          const SizedBox(height: 10),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            PickChip('Semua (${all.length})', selected: _stage.isEmpty, onTap: () => setState(() => _stage = '')),
            for (final e in stages.entries) ...[
              const SizedBox(width: 8),
              PickChip('${e.value} (${all.where((l) => l['stage'] == e.key).length})', selected: _stage == e.key, onTap: () => setState(() => _stage = e.key)),
            ],
          ]),
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty) const Panel(child: EmptyBox('Belum ada calon member.', icon: Icons.person_search_rounded)),
        ResponsiveGrid(gap: 10, children: [for (final l in rows) _card(l, stages, d)]),
      ]);
    },
  );
}

class _LeadForm extends StatefulWidget {
  const _LeadForm({required this.sources, required this.interests});
  final Map<String, String> sources;
  final Map<String, String> interests;

  @override
  State<_LeadForm> createState() => _LeadFormState();
}

class _LeadFormState extends State<_LeadForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  String _source = 'walk_in';
  String _interest = 'membership';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.api.post('/staff/crm/leads', body: {'name': _name.text.trim(), 'phone': _phone.text.trim(), 'source': _source, 'interest': _interest, 'notes': _notes.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => RequestSheet(
    icon: Icons.person_add_alt_1_rounded,
    title: 'Calon member',
    subtitle: 'Data baru',
    sendLabel: 'Simpan',
    busy: _busy,
    error: _error,
    onSend: _name.text.trim().isEmpty || _phone.text.trim().length < 8 ? null : _send,
    children: [
      const FieldLabel('Nama'),
      TextField(controller: _name, maxLength: 120, textCapitalization: TextCapitalization.words, decoration: softInput('Nama calon member'), onChanged: (_) => setState(() {})),
      const FieldLabel('Telepon / WhatsApp'),
      TextField(controller: _phone, maxLength: 30, keyboardType: TextInputType.phone, decoration: softInput('0812xxxx'), onChanged: (_) => setState(() {})),
      const FieldLabel('Minat'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in widget.interests.entries) PickChip(e.value, selected: _interest == e.key, onTap: () => setState(() => _interest = e.key))]),
      const FieldLabel('Sumber'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in widget.sources.entries) PickChip(e.value, selected: _source == e.key, onTap: () => setState(() => _source = e.key))]),
      const FieldLabel('Catatan'),
      TextField(controller: _notes, minLines: 2, maxLines: 4, maxLength: 2000, decoration: softInput('Opsional')),
    ],
  );
}

class _StageForm extends StatefulWidget {
  const _StageForm({required this.lead, required this.stages, required this.results});
  final Map<String, dynamic> lead;
  final Map<String, String> stages;
  final Map<String, String> results;

  @override
  State<_StageForm> createState() => _StageFormState();
}

class _StageFormState extends State<_StageForm> {
  final _lost = TextEditingController();
  late String _stage = str(widget.lead['stage'], 'new');
  String? _result;
  late DateTime? _next = Fmt.parse(widget.lead['next_follow_up']);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _lost.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.api.put('/staff/crm/leads/${widget.lead['id']}', body: {'stage': _stage, 'lost_reason': _lost.text.trim(), 'result': _result, 'next_follow_up': _next == null ? null : Fmt.ymd(_next!)});
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => RequestSheet(
    icon: Icons.trending_up_rounded,
    title: 'Perbarui tahap',
    subtitle: str(widget.lead['name']),
    sendLabel: 'Simpan',
    busy: _busy,
    error: _error,
    onSend: _stage == 'lost' && _lost.text.trim().isEmpty ? null : _send,
    children: [
      const FieldLabel('Tahap'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in widget.stages.entries) PickChip(e.value, selected: _stage == e.key, onTap: () => setState(() => _stage = e.key))]),
      if (_stage == 'lost') ...[
        const FieldLabel('Alasan batal'),
        TextField(controller: _lost, maxLength: 160, decoration: softInput('Misalnya harga atau jarak'), onChanged: (_) => setState(() {})),
      ],
      const FieldLabel('Hasil kontak baru (opsional)'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in widget.results.entries) PickChip(e.value, selected: _result == e.key, onTap: () => setState(() => _result = _result == e.key ? null : e.key))]),
      const FieldLabel('Hubungi lagi (opsional)'),
      OutlinedButton.icon(
        onPressed: () async {
          final now = DateTime.now();
          final d = await showDatePicker(context: context, initialDate: _next != null && _next!.isAfter(now) ? _next! : now, firstDate: now.subtract(const Duration(days: 1)), lastDate: now.add(const Duration(days: 365)));
          if (d != null && mounted) setState(() => _next = d);
        },
        icon: const Icon(Icons.event_rounded),
        label: Text(_next == null ? 'Pilih tanggal' : Fmt.date(Fmt.ymd(_next!))),
      ),
    ],
  );
}
