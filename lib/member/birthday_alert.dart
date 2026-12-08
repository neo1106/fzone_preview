import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/util.dart';

/// True when [dob] falls on [now]'s day and month. Birth dates are stored as local (WIB) midnight, which the API
/// serialises as the previous day at 17:00 UTC, so shift +7h before reading the calendar date. A 29 February
/// birthday is celebrated on 28 February in non-leap years.
bool isBirthdayToday(dynamic dob, DateTime now) {
  final raw = DateTime.tryParse(str(dob));
  if (raw == null) return false;
  final d = raw.isUtc ? raw.add(const Duration(hours: 7)) : raw;
  if (d.month == 2 && d.day == 29) {
    final leap = (now.year % 4 == 0 && now.year % 100 != 0) || now.year % 400 == 0;
    return now.month == 2 && now.day == (leap ? 29 : 28);
  }
  return d.month == now.month && d.day == now.day;
}

/// Age the member turns today.
int birthdayAge(dynamic dob, DateTime now) {
  final raw = DateTime.tryParse(str(dob));
  if (raw == null) return 0;
  final d = raw.isUtc ? raw.add(const Duration(hours: 7)) : raw;
  return now.year - d.year;
}

/// Dashboard alert shown only on the member's birthday. Can be closed; stays closed for the rest of that day.
class MemberBirthdayAlert extends StatefulWidget {
  const MemberBirthdayAlert({super.key, required this.name, required this.dob, this.now});
  final String name;
  final dynamic dob;
  /// Overrides the clock (tests).
  final DateTime? now;

  @override
  State<MemberBirthdayAlert> createState() => _MemberBirthdayAlertState();
}

class _MemberBirthdayAlertState extends State<MemberBirthdayAlert> {
  bool _closed = false;

  DateTime get _today => widget.now ?? DateTime.now();
  String get _key => 'birthday_alert_closed_${_today.year}-${_today.month}-${_today.day}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted && (p.getBool(_key) ?? false)) setState(() => _closed = true);
    }).catchError((_) {});
  }

  Future<void> _close() async {
    setState(() => _closed = true);
    try {
      (await SharedPreferences.getInstance()).setBool(_key, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_closed || !isBirthdayToday(widget.dob, _today)) return const SizedBox.shrink();
    final first = widget.name.trim().split(' ').first;
    final age = birthdayAge(widget.dob, _today);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF9D174D), Color(0xFFDB2777), Color(0xFFF59E0B)]),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: const Color(0xFFDB2777).withValues(alpha: .35), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 44, 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .2), shape: BoxShape.circle),
                child: const Icon(Icons.cake_rounded, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Selamat ulang tahun, $first! 🎉', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17, height: 1.2)),
                  const SizedBox(height: 4),
                  Text(
                    age > 0
                        ? 'Hari ini kamu genap $age tahun. Semoga sehat selalu dan target kebugaranmu tercapai!'
                        : 'Semoga sehat selalu dan target kebugaranmu tercapai!',
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600),
                  ),
                ]),
              ),
            ]),
          ),
          Positioned(
            right: 4,
            top: 4,
            child: IconButton(
              tooltip: 'Tutup',
              onPressed: _close,
              icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
            ),
          ),
        ]),
      ),
    );
  }
}
