import 'package:flutter/material.dart';

import '../core/util.dart';
import 'kit.dart';
import 'modern.dart';

/// Shared "Jadwal ulang" bottom sheet (trainer moves a session, member asks the trainer to move it).
/// [submit] receives `yyyy-MM-dd`, `HH:mm` and the reason; return value is non-null on success.
/// Resolves to true when the move/request went through.
Future<bool> showRescheduleSheet(
  BuildContext context, {
  required String title,
  required String subject,
  required DateTime currentDate,
  required TimeOfDay currentTime,
  required Future<Object?> Function(String date, String time, String reason) submit,
  required String successMessage,
  String submitLabel = 'Simpan jadwal baru',
  String? notice,
  DateTime? earliest,
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RescheduleSheet(
      title: title,
      subject: subject,
      currentDate: currentDate,
      currentTime: currentTime,
      submit: submit,
      successMessage: successMessage,
      submitLabel: submitLabel,
      notice: notice,
      earliest: earliest,
    ),
  );
  return ok == true;
}

class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({
    required this.title,
    required this.subject,
    required this.currentDate,
    required this.currentTime,
    required this.submit,
    required this.successMessage,
    required this.submitLabel,
    this.notice,
    this.earliest,
  });

  final String title;
  final String subject;
  final DateTime currentDate;
  final TimeOfDay currentTime;
  final Future<Object?> Function(String date, String time, String reason) submit;
  final String successMessage;
  final String submitLabel;
  final String? notice;
  final DateTime? earliest;

  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  late DateTime _date;
  late TimeOfDay _time;
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    final min = widget.earliest == null ? today : DateUtils.dateOnly(widget.earliest!);
    _date = widget.currentDate.isBefore(min) ? min : widget.currentDate;
    _time = widget.currentTime;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  String get _hhmm => '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final first = DateUtils.dateOnly(widget.earliest ?? DateTime.now());
    final d = await showDatePicker(context: context, initialDate: _date.isBefore(first) ? first : _date, firstDate: first, lastDate: first.add(const Duration(days: 365)));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) setState(() => _time = t);
  }

  Future<void> _save() async {
    final at = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
    if (at.isBefore(DateTime.now())) {
      toast(context, 'Waktu baru harus di masa depan.', error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await runAction<Object?>(context, () => widget.submit(Fmt.ymd(_date), _hhmm, _reason.text.trim()), success: widget.successMessage);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final changed = !DateUtils.isSameDay(_date, widget.currentDate) || _time != widget.currentTime;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const IconChip(Icons.event_repeat_rounded, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                Text(widget.subject, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 13)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: brand.withValues(alpha: .05), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icon(Icons.history_rounded, size: 18, color: hint),
              const SizedBox(width: 8),
              Text('Jadwal saat ini  ', style: TextStyle(color: hint, fontSize: 12.5)),
              Expanded(child: Text('${Fmt.date(widget.currentDate)} • ${widget.currentTime.format(context)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            ]),
          ),
          const _Label('Jadwal baru'),
          Row(children: [
            Expanded(flex: 3, child: _Tile(icon: Icons.calendar_month_rounded, text: Fmt.date(_date), onTap: _pickDate)),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: _Tile(icon: Icons.schedule_rounded, text: _time.format(context), onTap: _pickTime)),
          ]),
          const _Label('Alasan (opsional)'),
          TextField(
            controller: _reason,
            maxLines: 2,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Mis. ada keperluan mendadak', counterText: ''),
          ),
          if (widget.notice != null) ...[
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 16, color: hint),
              const SizedBox(width: 6),
              Expanded(child: Text(widget.notice!, style: TextStyle(color: hint, fontSize: 12.5, height: 1.35))),
            ]),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: _busy || !changed ? null : _save,
              icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_rounded),
              label: Text(widget.submitLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 0, 8),
    child: Text(text.toUpperCase(), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: .8, color: Theme.of(context).hintColor)),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: brand.withValues(alpha: .04),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: brand.withValues(alpha: .12))),
        child: Row(children: [
          Icon(icon, size: 19, color: brand),
          const SizedBox(width: 8),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5))),
        ]),
      ),
    ),
  );
}
