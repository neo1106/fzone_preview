import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/notifications_hub.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'chat_media.dart';

DateTime? _local(dynamic v) => DateTime.tryParse(str(v))?.toLocal();

String _two(int n) => n.toString().padLeft(2, '0');

String _clock(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

String _dayLabel(DateTime d) {
  final now = DateTime.now();
  final diff = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  return Fmt.date(d.toIso8601String());
}

/// Internal staff chat: the shared "Semua Staff" room and one-to-one conversations.
class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key});

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  List<Map<String, dynamic>>? _items;
  String? _error;
  Timer? _poll;

  NotificationsHub get _hub => NotificationsHub.instance;

  @override
  void initState() {
    super.initState();
    _load();
    _hub.chatEvents.addListener(_load);
    // Safety net for messages that arrive while the live connection is down.
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _hub.chatEvents.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = asMap((await Session.instance.api.get('/staff/chat'))['data']);
      if (!mounted) return;
      _hub.chatUnread.value = toNum(data['unread']).toInt();
      setState(() {
        _items = asList(data['conversations']).map(asMap).toList();
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open(int id, String title, {String subtitle = '', dynamic photo}) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChatThreadPage(id: id, title: title, subtitle: subtitle, photo: photo)));
    if (mounted) _load();
  }

  Future<void> _newChat() async {
    final person = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => const _Contacts());
    if (person == null || !mounted) return;
    try {
      final res = asMap((await Session.instance.api.post('/staff/chat/direct', body: {'user_id': person['id']}))['data']);
      if (mounted) await _open(toNum(res['id']).toInt(), str(person['name']), subtitle: str(person['role']), photo: person['photo']);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Widget _row(Map<String, dynamic> c) {
    final hint = Theme.of(context).hintColor;
    final group = c['type'] == 'group';
    final unread = toNum(c['unread']).toInt();
    final at = _local(c['last_at']);
    final last = str(c['last']);
    final preview = last.isEmpty ? (group ? 'Ruang bersama seluruh karyawan' : '') : '${c['last_mine'] == true ? 'Anda: ' : ''}$last';
    return InkWell(
      onTap: () => _open(toNum(c['id']).toInt(), str(c['name']), subtitle: str(c['role']), photo: c['photo']),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          group ? const IconChip(Icons.groups_rounded, color: brand, size: 48, filled: true) : Avatar(name: str(c['name'], '?'), photo: c['photo'], size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(str(c['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5))),
                if (at != null) Text(_dayLabel(at) == 'Hari ini' ? _clock(at) : _dayLabel(at), style: TextStyle(fontSize: 11, color: unread > 0 ? brand : hint, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 3),
              Row(children: [
                Expanded(child: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: unread > 0 ? null : hint, fontWeight: unread > 0 ? FontWeight.w800 : FontWeight.w500))),
                if (unread > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(99)),
                    child: Text(unread > 99 ? '99+' : '$unread', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                  ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return SubPage(
      title: 'Pesan',
      body: items == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), TextButton(onPressed: _load, child: const Text('Coba lagi'))]))
          : pageList([
              FilledButton.icon(
                onPressed: _newChat,
                icon: const Icon(Icons.edit_square, size: 19),
                label: const Text('Pesan baru'),
                style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 48)),
              ),
              const SizedBox(height: 12),
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (final (i, c) in items.indexed) ...[if (i > 0) const Divider(height: 1, indent: 74), _row(c)],
                ]),
              ),
            ]),
    );
  }
}

/// Pick a colleague to write to.
class _Contacts extends StatefulWidget {
  const _Contacts();

  @override
  State<_Contacts> createState() => _ContactsState();
}

class _ContactsState extends State<_Contacts> {
  late final Future<List<Map<String, dynamic>>> _all = Session.instance.api.get('/staff/chat/contacts').then((r) => asList(asMap(r['data'])['contacts']).map(asMap).toList());
  String _search = '';

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .75,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            decoration: const InputDecoration(hintText: 'Cari nama atau jabatan', prefixIcon: Icon(Icons.search_rounded), isDense: true),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _all,
            builder: (context, snap) {
              if (snap.hasError) return const Center(child: Text('Daftar karyawan tidak bisa dimuat.'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final rows = snap.data!.where((c) => '${c['name']} ${c['role']}'.toLowerCase().contains(_search)).toList();
              if (rows.isEmpty) return const Center(child: Text('Tidak ada yang cocok.'));
              return ListView.builder(
                itemCount: rows.length,
                itemBuilder: (context, i) => ListTile(
                  leading: Avatar(name: str(rows[i]['name'], '?'), photo: rows[i]['photo'], size: 42),
                  title: Text(str(rows[i]['name']), style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(str(rows[i]['role'])),
                  onTap: () => Navigator.pop(context, rows[i]),
                ),
              );
            },
          ),
        ),
      ]),
    ),
  );
}

/// Rounded bubble with a small tail at the top corner of the first message in a run, as in WhatsApp.
class _BubblePainter extends CustomPainter {
  const _BubblePainter({required this.color, required this.mine, required this.tail});
  final Color color;
  final bool mine;
  final bool tail;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(12);
    final body = Path()
      ..addRRect(RRect.fromRectAndCorners(Offset.zero & size, topLeft: tail && !mine ? Radius.zero : r, topRight: tail && mine ? Radius.zero : r, bottomLeft: r, bottomRight: r));
    if (tail) {
      final x = mine ? size.width : 0.0;
      final out = mine ? 7.0 : -7.0;
      body
        ..moveTo(x, 0)
        ..lineTo(x + out, 0)
        ..quadraticBezierTo(x + out * .6, 3, x, 10)
        ..close();
    }
    // Drawn twice instead of a path union: a faint shadow, then the fill.
    canvas.drawPath(body.shift(const Offset(0, 1)), Paint()..color = const Color(0x14000000));
    canvas.drawPath(body, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color || old.mine != mine || old.tail != tail;
}

/// One conversation. New messages arrive over Reverb; older ones load while scrolling up.
class ChatThreadPage extends StatefulWidget {
  const ChatThreadPage({super.key, required this.id, required this.title, this.subtitle = '', this.photo});
  final int id;
  final String title;
  final String subtitle;
  final dynamic photo;

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> with WidgetsBindingObserver {
  final Map<int, Map<String, dynamic>> _messages = {};
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  final _voice = VoicePlayer();
  Timer? _poll;
  bool _emoji = false;
  bool _recording = false;
  bool _group = false;
  bool _hasMore = false;
  bool _loadingOlder = false;
  bool _loaded = false;
  bool _sending = false;
  int _readUpTo = 0;
  String? _error;

  NotificationsHub get _hub => NotificationsHub.instance;

  int get _me => toNum(Session.instance.user['id']).toInt();

  @override
  void initState() {
    super.initState();
    _hub.openChat = widget.id;
    _hub.chatEvents.addListener(_onEvent);
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 200) _older();
    });
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) => _refresh());
  }

  @override
  void dispose() {
    if (_hub.openChat == widget.id) _hub.openChat = null;
    _hub.chatEvents.removeListener(_onEvent);
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    _voice.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _onEvent() {
    final e = _hub.chatEvents.value;
    if (e == null || toNum(e.data['conversation_id']).toInt() != widget.id) return;
    if (e.name == 'chat.read') {
      setState(() => _readUpTo = toNum(e.data['read_up_to']).toInt());
    } else {
      // Fetch rather than trust the broadcast: long messages are cut there.
      _refresh();
    }
  }

  void _merge(List<dynamic> rows) {
    for (final r in rows.map(asMap)) {
      _messages[toNum(r['id']).toInt()] = r;
    }
  }

  Future<Map<String, dynamic>> _fetch([int? before]) async =>
      asMap((await Session.instance.api.get('/staff/chat/${widget.id}/messages', query: {'before': ?before}))['data']);

  Future<void> _refresh() async {
    try {
      final data = await _fetch();
      if (!mounted) return;
      final newest = _messages.keys.fold<int>(0, (a, b) => b > a ? b : a);
      setState(() {
        _group = data['type'] == 'group';
        if (!_loaded) _hasMore = data['has_more'] == true;
        _merge(asList(data['messages']));
        _readUpTo = toNum(data['read_up_to']).toInt();
        _loaded = true;
        _error = null;
      });
      if (_messages.keys.any((id) => id > newest)) _markRead();
    } on ApiException catch (e) {
      if (mounted && !_loaded) setState(() => _error = e.message);
    }
  }

  Future<void> _older() async {
    if (!_hasMore || _loadingOlder || _messages.isEmpty) return;
    _loadingOlder = true;
    try {
      final data = await _fetch(_messages.keys.reduce((a, b) => a < b ? a : b));
      if (mounted) {
        setState(() {
          _hasMore = data['has_more'] == true;
          _merge(asList(data['messages']));
        });
      }
    } on ApiException catch (_) {
      // Scrolling again retries.
    } finally {
      _loadingOlder = false;
    }
  }

  Future<void> _markRead() async {
    try {
      final data = asMap((await Session.instance.api.post('/staff/chat/${widget.id}/read'))['data']);
      _hub.chatUnread.value = toNum(data['unread']).toInt();
    } catch (_) {}
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final data = asMap((await Session.instance.api.post('/staff/chat/${widget.id}/messages', body: {'body': text}))['data']);
      if (!mounted) return;
      setState(() {
        _merge([data['message']]);
        _input.clear();
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } on ApiException catch (e) {
      // The text stays in the box so it can be sent again.
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Uploads a photo or voice note.
  Future<bool> _sendFile(String kind, List<int> bytes, String filename, {String caption = '', Duration? duration}) async {
    setState(() => _sending = true);
    try {
      final data = asMap((await Session.instance.api.upload(
        '/staff/chat/${widget.id}/messages',
        fields: {'kind': kind, if (caption.isNotEmpty) 'body': caption, if (duration != null) 'duration_ms': '${duration.inMilliseconds}'},
        fileField: 'file',
        bytes: bytes,
        filename: filename,
      ))['data']);
      if (!mounted) return false;
      setState(() => _merge([data['message']]));
      if (_scroll.hasClients) _scroll.jumpTo(0);
      return true;
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
      return false;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _photo(ImageSource source) async {
    List<int> bytes;
    String name;
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (file == null) return;
      bytes = await file.readAsBytes();
      name = file.name.isEmpty ? 'foto.jpg' : file.name;
    } catch (_) {
      if (mounted) toast(context, 'Foto tidak bisa diambil. Periksa izin kamera atau galeri.', error: true);
      return;
    }
    if (!mounted) return;
    final caption = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => PhotoPreview(bytes)));
    if (caption != null && mounted) await _sendFile('image', bytes, name, caption: caption);
  }

  Future<void> _attach() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_library_rounded, color: violet), title: const Text('Galeri'), onTap: () => Navigator.pop(context, ImageSource.gallery)),
          ListTile(leading: const Icon(Icons.photo_camera_rounded, color: rose), title: const Text('Kamera'), onTap: () => Navigator.pop(context, ImageSource.camera)),
        ]),
      ),
    );
    if (source != null && mounted) await _photo(source);
  }

  void _startRecording() {
    _voice.stop();
    _focus.unfocus();
    setState(() {
      _emoji = false;
      _recording = true;
    });
  }

  void _toggleEmoji() {
    setState(() => _emoji = !_emoji);
    _emoji ? _focus.unfocus() : _focus.requestFocus();
  }

  /// Inserts at the cursor and leaves the cursor after it.
  void _insert(String text) {
    final v = _input.value;
    final start = v.selection.start < 0 ? v.text.length : v.selection.start;
    final end = v.selection.end < 0 ? v.text.length : v.selection.end;
    _input.value = TextEditingValue(text: v.text.replaceRange(start, end, text), selection: TextSelection.collapsed(offset: start + text.length));
  }

  void _backspace() {
    final v = _input.value;
    final end = v.selection.end < 0 ? v.text.length : v.selection.end;
    if (end == 0) return;
    // Remove a whole visible character, so an emoji is not cut in half.
    final head = v.text.substring(0, end).characters.skipLast(1).toString();
    _input.value = TextEditingValue(text: head + v.text.substring(end), selection: TextSelection.collapsed(offset: head.length));
  }

  Widget _composer(bool dark) {
    if (_recording) {
      return VoiceRecorderBar(
        onDone: (bytes, name, duration) {
          setState(() => _recording = false);
          _sendFile('audio', bytes, name, duration: duration);
        },
        onCancel: (message) {
          setState(() => _recording = false);
          if (message != null) toast(context, message, error: true);
        },
      );
    }
    final muted = dark ? const Color(0xFF8696A0) : const Color(0xFF667781);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(color: dark ? const Color(0xFF202C33) : Colors.white, borderRadius: BorderRadius.circular(26)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              IconButton(tooltip: _emoji ? 'Keyboard' : 'Emoji', color: muted, onPressed: _toggleEmoji, icon: Icon(_emoji ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined)),
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  onTap: () {
                    if (_emoji) setState(() => _emoji = false);
                  },
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Tulis pesan',
                    counterText: '',
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              IconButton(tooltip: 'Lampirkan foto', color: muted, onPressed: _sending ? null : _attach, icon: const Icon(Icons.attach_file_rounded)),
              IconButton(tooltip: 'Kamera', color: muted, onPressed: _sending ? null : () => _photo(ImageSource.camera), icon: const Icon(Icons.photo_camera_outlined)),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        // Microphone while the box is empty, send once there is text.
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _input,
          builder: (context, value, _) {
            final typing = value.text.trim().isNotEmpty;
            return IconButton.filled(
              tooltip: typing ? 'Kirim' : 'Rekam suara',
              onPressed: _sending ? null : (typing ? _send : _startRecording),
              style: IconButton.styleFrom(backgroundColor: const Color(0xFF00A884), foregroundColor: Colors.white, minimumSize: const Size(48, 48)),
              icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(typing ? Icons.send_rounded : Icons.mic_rounded, size: 21),
            );
          },
        ),
      ]),
    );
  }

  Widget _bubble(Map<String, dynamic> m, bool first) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mine = toNum(m['user_id']).toInt() == _me;
    final at = _local(m['sent_at']);
    final read = toNum(m['id']).toInt() <= _readUpTo;
    final ticks = mine && !_group;
    final color = mine ? (dark ? const Color(0xFF005C4B) : const Color(0xFFD9FDD3)) : (dark ? const Color(0xFF202C33) : Colors.white);
    final text = dark ? const Color(0xFFE9EDEF) : const Color(0xFF111B21);
    final meta = dark ? const Color(0xFF8696A0) : const Color(0xFF667781);
    final time = Row(mainAxisSize: MainAxisSize.min, children: [
      Text(at == null ? '' : _clock(at), style: TextStyle(color: meta, fontSize: 10.5)),
      if (ticks) ...[
        const SizedBox(width: 3),
        Icon(read ? Icons.done_all_rounded : Icons.check_rounded, size: 14, color: read ? const Color(0xFF53BDEB) : meta, semanticLabel: read ? 'Dibaca' : 'Terkirim'),
      ],
    ]);

    final bubble = CustomPaint(
      painter: _BubblePainter(color: color, mine: mine, tail: first),
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 640) * .72, minWidth: 74),
        padding: const EdgeInsets.fromLTRB(10, 6, 9, 5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (_group && !mine && first) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(str(m['name']), style: const TextStyle(color: violet, fontWeight: FontWeight.w900, fontSize: 12.5))),
          if (m['kind'] == 'image') ...[
            Padding(padding: const EdgeInsets.only(top: 2), child: ChatPhoto(str(m['url']), width: (MediaQuery.sizeOf(context).width * .6).clamp(160, 260).toDouble())),
            if (str(m['body']).isEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: SelectionContainer.disabled(child: time)),
          ],
          if (m['kind'] == 'audio') ...[
            VoiceNote(id: toNum(m['id']).toInt(), url: str(m['url']), duration: Duration(milliseconds: toNum(m['duration_ms']).toInt()), player: _voice, color: meta),
            SelectionContainer.disabled(child: time),
          ],
          // Time sits in the bottom-right corner; an invisible copy at the end of the text keeps room for it.
          if (m['kind'] != 'audio' && str(m['body']).isNotEmpty) Stack(children: [
            Text.rich(
              TextSpan(children: [
                ...emojiSpans(str(m['body'])),
                WidgetSpan(child: SelectionContainer.disabled(child: Opacity(opacity: 0, child: Padding(padding: const EdgeInsets.only(left: 8), child: ExcludeSemantics(child: time))))),
              ]),
              style: TextStyle(color: text, fontSize: 14.5, height: 1.3),
            ),
            Positioned(right: 0, bottom: 0, child: SelectionContainer.disabled(child: time)),
          ]),
        ]),
      ),
    );
    // The photo marks the first message of a run; the rest keep its space so bubbles line up.
    final photo = SizedBox(width: 30, child: first ? Avatar(name: str(m['name'], '?'), photo: m['photo'], size: 30) : null);
    return Padding(
      padding: EdgeInsets.only(top: first ? 9 : 2),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: mine ? [Flexible(child: bubble), const SizedBox(width: 10), photo] : [photo, const SizedBox(width: 10), Flexible(child: bubble)],
      ),
    );
  }

  Widget _list() {
    if (!_loaded) {
      return Center(child: _error == null ? const CircularProgressIndicator() : Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), TextButton(onPressed: _refresh, child: const Text('Coba lagi'))]));
    }
    if (_messages.isEmpty) return Center(child: Text('Belum ada pesan. Mulai percakapan.', style: TextStyle(color: Theme.of(context).hintColor)));
    final ids = _messages.keys.toList()..sort((a, b) => b.compareTo(a)); // newest first, list is reversed
    // SelectionArea: long press to copy a message.
    return SelectionArea(child: ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      itemCount: ids.length,
      itemBuilder: (context, i) {
        final m = _messages[ids[i]]!;
        final older = i + 1 < ids.length ? _messages[ids[i + 1]] : null;
        final day = _local(m['sent_at']);
        final olderDay = older == null ? null : _local(older['sent_at']);
        final newDay = day != null && (olderDay == null || DateUtils.dateOnly(day) != DateUtils.dateOnly(olderDay));
        final showName = newDay || older == null || older['user_id'] != m['user_id'];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (newDay)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF182229) : Colors.white, borderRadius: BorderRadius.circular(8)),
                  child: Text(_dayLabel(day), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF8696A0))),
                ),
              ),
            ),
          _bubble(m, showName),
        ]);
      },
    ));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final group = widget.title == 'Semua Staff';
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          group ? const CircleAvatar(radius: 19, backgroundColor: Colors.white24, child: Icon(Icons.groups_rounded, color: Colors.white, size: 21)) : Avatar(name: widget.title, photo: widget.photo, size: 38, onDark: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
              if (group || widget.subtitle.isNotEmpty) Text(group ? 'Seluruh karyawan' : widget.subtitle, style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
            ]),
          ),
        ]),
      ),
      body: ColoredBox(
        color: dark ? const Color(0xFF0B141A) : const Color(0xFFEFEAE2),
        child: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
              child: Column(children: [
                Expanded(child: _list()),
                _composer(dark),
                if (_emoji && !_recording) EmojiPanel(onPick: _insert, onBackspace: _backspace),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
