import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../core/api.dart';
import '../core/voice_file.dart';
import '../ui/kit.dart';

/// Chat attachments: emoji picker, photo preview and viewer, voice recording and playback.

/// Absolute address of a signed attachment link from the server.
String chatFileUrl(String path) => AppConfig.apiBase.startsWith('/') ? Uri.base.resolve(path).toString() : '${Uri.parse(AppConfig.apiBase).origin}$path';

String mmss(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

bool _isEmoji(String grapheme) {
  final c = grapheme.runes.first;
  // Pictographs, flags, symbols; digits and punctuation only count when drawn as emoji (keycaps, U+FE0F).
  return (c >= 0x1F000 && c <= 0x1FAFF) || (c >= 0x2600 && c <= 0x27BF) || (c >= 0x2B00 && c <= 0x2BFF) || (c >= 0x2300 && c <= 0x23FF) || grapheme.runes.contains(0xFE0F);
}

/// Message text with emoji drawn larger than the words, and much larger when the message is only a few emoji.
List<InlineSpan> emojiSpans(String text) {
  final chars = text.characters.toList();
  final visible = chars.where((g) => g.trim().isNotEmpty).toList();
  final onlyEmoji = visible.isNotEmpty && visible.every(_isEmoji);
  final double size = !onlyEmoji ? 17 : (visible.length <= 3 ? 28 : (visible.length <= 8 ? 22 : 18));

  final spans = <InlineSpan>[];
  final buffer = StringBuffer();
  var emoji = false;
  void flush() {
    if (buffer.isEmpty) return;
    spans.add(TextSpan(text: buffer.toString(), style: emoji ? TextStyle(fontSize: size, height: 1.2) : null));
    buffer.clear();
  }

  for (final g in chars) {
    final e = _isEmoji(g);
    if (e != emoji) flush();
    emoji = e;
    buffer.write(g);
  }
  flush();
  return spans;
}

const _emojiGroups = <(String, String)>[
  ('😀', '😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 😉 😊 😇 🥰 😍 🤩 😘 😗 😚 😋 😛 😜 🤪 😝 🤑 🤗 🤭 🤫 🤔 🤐 🤨 😐 😑 😶 😏 😒 🙄 😬 😌 😔 😪 🤤 😴 😷 🤒 🤕 🤢 🤧 🥵 🥶 😵 🤯 🤠 🥳 😎 🤓 😕 😟 🙁 😮 😯 😲 😳 🥺 😦 😨 😰 😥 😢 😭 😱 😖 😣 😞 😓 😩 😫 🥱 😤 😡 😠'),
  ('👍', '👍 👎 👌 🤌 ✌️ 🤞 🤟 🤘 🤙 👈 👉 👆 👇 ☝️ ✋ 🤚 🖐️ 🖖 👋 🤝 👏 🙌 👐 🤲 🙏 ✍️ 💪 👀 🧠 🗣️ 👤 👥 🙋 🙆 🙅 🤷 🤦 🏃 🚶'),
  ('❤️', '❤️ 🧡 💛 💚 💙 💜 🖤 🤍 💔 ❣️ 💕 💞 💓 💗 💖 💘 💝 ✨ ⭐ 🌟 💫 🔥 💯 ✅ ❌ ❗ ❓ ⚠️ 🔔 📣 🎉 🎊 🎁 🏆 🥇 🎯'),
  ('🏋️', '🏋️ 🤸 🧘 🏊 🚴 🥊 ⚽ 🏀 🏐 🎾 🏓 🏸 ☕ 🥤 🍵 🍔 🍕 🍜 🍚 🍗 🥗 🍎 🍌 💧 📅 ⏰ ⌛ 📌 📍 📝 📞 📱 💻 💰 💳 🧾 🚗 🏍️ 🏠 🏢 🌧️ ☀️ 🌙'),
];

class EmojiPanel extends StatefulWidget {
  const EmojiPanel({super.key, required this.onPick, required this.onBackspace});
  final ValueChanged<String> onPick;
  final VoidCallback onBackspace;

  @override
  State<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<EmojiPanel> {
  int _group = 0;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final emojis = _emojiGroups[_group].$2.split(' ');
    return Container(
      height: 250,
      color: dark ? const Color(0xFF111B21) : Colors.white,
      child: Column(children: [
        Row(children: [
          for (final (i, g) in _emojiGroups.indexed)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _group = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 2, color: i == _group ? const Color(0xFF00A884) : Colors.transparent))),
                  child: Text(g.$1, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19)),
                ),
              ),
            ),
          IconButton(tooltip: 'Hapus', onPressed: widget.onBackspace, icon: const Icon(Icons.backspace_outlined, size: 20)),
        ]),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(6),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 46),
            itemCount: emojis.length,
            itemBuilder: (context, i) => InkWell(
              onTap: () => widget.onPick(emojis[i]),
              borderRadius: BorderRadius.circular(8),
              child: Center(child: Text(emojis[i], style: const TextStyle(fontSize: 24))),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Shows the chosen photo and asks for a caption. Returns the caption, or null when cancelled.
class PhotoPreview extends StatefulWidget {
  const PhotoPreview(this.bytes, {super.key});
  final List<int> bytes;

  @override
  State<PhotoPreview> createState() => _PhotoPreviewState();
}

class _PhotoPreviewState extends State<PhotoPreview> {
  final _caption = TextEditingController();
  late final _image = MemoryImage(Uint8List.fromList(widget.bytes));

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, title: const Text('Kirim foto')),
    body: SafeArea(
      child: Column(children: [
        Expanded(child: Center(child: Image(image: _image, errorBuilder: (_, _, _) => const Text('Pratinjau tidak tersedia', style: TextStyle(color: Colors.white70))))),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(child: TextField(controller: _caption, maxLength: 2000, minLines: 1, maxLines: 3, decoration: const InputDecoration(hintText: 'Tambah keterangan', counterText: '', isDense: true))),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Kirim foto',
              onPressed: () => Navigator.pop(context, _caption.text.trim()),
              style: IconButton.styleFrom(backgroundColor: const Color(0xFF00A884), foregroundColor: Colors.white),
              icon: const Icon(Icons.send_rounded),
            ),
          ]),
        ),
      ]),
    ),
  );
}

/// Photo inside a bubble; tap for full screen with pinch zoom.
class ChatPhoto extends StatelessWidget {
  const ChatPhoto(this.url, {super.key, required this.width});
  final String url;
  final double width;

  @override
  Widget build(BuildContext context) {
    final full = chatFileUrl(url);
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black),
            body: Center(child: InteractiveViewer(maxScale: 5, child: Image.network(full))),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.network(
          full,
          width: width,
          height: width,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          loadingBuilder: (context, child, progress) => progress == null ? child : SizedBox(width: width, height: width, child: const Center(child: CircularProgressIndicator(strokeWidth: 2))),
          errorBuilder: (_, _, _) => SizedBox(width: width, height: 90, child: const Center(child: Icon(Icons.broken_image_rounded))),
        ),
      ),
    );
  }
}

/// One player shared by a conversation, so only one voice note plays at a time.
class VoicePlayer extends ChangeNotifier {
  AudioPlayer? _player;
  final List<StreamSubscription<dynamic>> _subs = [];
  int? current;
  bool playing = false;
  Duration position = Duration.zero;
  Duration length = Duration.zero;

  AudioPlayer _ensure() {
    final existing = _player;
    if (existing != null) return existing;
    final p = _player = AudioPlayer();
    _subs
      ..add(p.onPositionChanged.listen((d) {
        position = d;
        notifyListeners();
      }))
      ..add(p.onDurationChanged.listen((d) {
        length = d;
        notifyListeners();
      }))
      ..add(p.onPlayerStateChanged.listen((s) {
        playing = s == PlayerState.playing;
        notifyListeners();
      }))
      ..add(p.onPlayerComplete.listen((_) {
        current = null;
        position = Duration.zero;
        notifyListeners();
      }));
    return p;
  }

  Future<void> toggle(int id, String url) async {
    final p = _ensure();
    if (current == id) {
      playing ? await p.pause() : await p.resume();
      return;
    }
    current = id;
    position = length = Duration.zero;
    notifyListeners();
    await p.play(UrlSource(chatFileUrl(url)));
  }

  Future<void> stop() async {
    current = null;
    await _player?.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    super.dispose();
  }
}

class VoiceNote extends StatelessWidget {
  const VoiceNote({super.key, required this.id, required this.url, required this.duration, required this.player, required this.color});
  final int id;
  final String url;
  final Duration duration;
  final VoicePlayer player;
  final Color color;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final mine = player.current == id;
      final total = mine && player.length > Duration.zero ? player.length : duration;
      final done = mine && total > Duration.zero ? (player.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0) : 0.0;
      return SizedBox(
        width: 210,
        child: Row(children: [
          IconButton(
            tooltip: mine && player.playing ? 'Jeda' : 'Putar pesan suara',
            visualDensity: VisualDensity.compact,
            onPressed: () async {
              try {
                await player.toggle(id, url);
              } catch (_) {
                if (context.mounted) toast(context, 'Pesan suara tidak bisa diputar di perangkat ini.', error: true);
              }
            },
            icon: Icon(mine && player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30, color: color),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: done.toDouble(), minHeight: 4, color: const Color(0xFF00A884), backgroundColor: color.withValues(alpha: .2)),
            ),
          ),
          const SizedBox(width: 8),
          Text(mmss(mine && player.position > Duration.zero ? player.position : duration), style: TextStyle(fontSize: 11.5, color: color)),
        ]),
      );
    },
  );
}

/// Bar shown while recording: elapsed time, discard, send. Stops by itself at the limit.
class VoiceRecorderBar extends StatefulWidget {
  const VoiceRecorderBar({super.key, required this.onDone, required this.onCancel});
  final void Function(List<int> bytes, String filename, Duration duration) onDone;
  final ValueChanged<String?> onCancel;

  /// Long enough for a message, short enough to stay under the upload limit in either format.
  static const limit = Duration(minutes: 3);

  @override
  State<VoiceRecorderBar> createState() => _VoiceRecorderBarState();
}

class _VoiceRecorderBarState extends State<VoiceRecorderBar> {
  final _recorder = AudioRecorder();
  final _watch = Stopwatch();
  Timer? _tick;
  String _ext = 'm4a';
  bool _recording = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      if (!await _recorder.hasPermission()) {
        widget.onCancel('Izinkan akses mikrofon untuk merekam suara.');
        return;
      }
      // AAC plays everywhere; browsers that cannot record it use WAV (never WebM, which iPhone cannot play).
      final aac = await _recorder.isEncoderSupported(AudioEncoder.aacLc);
      _ext = aac ? 'm4a' : 'wav';
      await _recorder.start(RecordConfig(encoder: aac ? AudioEncoder.aacLc : AudioEncoder.wav, numChannels: 1, sampleRate: aac ? 44100 : 16000, bitRate: 64000), path: await voicePath(_ext));
      if (!mounted) return;
      _watch.start();
      setState(() => _recording = true);
      _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (_watch.elapsed >= VoiceRecorderBar.limit) {
          _send();
        } else {
          setState(() {});
        }
      });
    } catch (_) {
      widget.onCancel('Mikrofon tidak bisa dipakai di perangkat ini.');
    }
  }

  Future<void> _send() async {
    if (!_recording || _finishing) return;
    _finishing = true;
    _tick?.cancel();
    final duration = _watch.elapsed;
    try {
      final path = await _recorder.stop();
      if (path == null || duration < const Duration(milliseconds: 700)) {
        widget.onCancel(null);
        return;
      }
      widget.onDone(await voiceBytes(path), 'suara.$_ext', duration);
    } catch (_) {
      widget.onCancel('Rekaman gagal disimpan.');
    }
  }

  Future<void> _discard() async {
    _tick?.cancel();
    try {
      await _recorder.cancel();
    } catch (_) {}
    widget.onCancel(null);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.only(left: 4, right: 16),
            decoration: BoxDecoration(color: dark ? const Color(0xFF202C33) : Colors.white, borderRadius: BorderRadius.circular(26)),
            child: Row(children: [
              IconButton(tooltip: 'Buang rekaman', onPressed: _discard, icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF43F5E))),
              const Icon(Icons.fiber_manual_record_rounded, size: 14, color: Color(0xFFF43F5E)),
              const SizedBox(width: 8),
              Text(_recording ? mmss(_watch.elapsed) : 'Menyiapkan mikrofon…', style: const TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('maks ${VoiceRecorderBar.limit.inMinutes} menit', style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: 'Kirim pesan suara',
          onPressed: _recording ? _send : null,
          style: IconButton.styleFrom(backgroundColor: const Color(0xFF00A884), foregroundColor: Colors.white, minimumSize: const Size(48, 48)),
          icon: const Icon(Icons.send_rounded, size: 20),
        ),
      ]),
    );
  }
}
