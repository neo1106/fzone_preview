import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../trainer/attendance_page.dart';
import '../trainer/checkin_qr_page.dart';
import '../trainer/documents_page.dart';
import '../trainer/leave_page.dart';
import '../trainer/loan_page.dart';
import '../trainer/overtime_page.dart';
import '../trainer/reimbursement_page.dart';
import '../trainer/schedule_work_page.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'achievement_hero.dart';
import 'approvals_page.dart';
import 'crm_page.dart';
import 'marketing_home.dart';
import 'role_panels.dart';
import 'staff_commission_page.dart';

const _typeLabels = {'leave': 'Cuti', 'overtime': 'Lembur', 'loan': 'Kasbon', 'reimburse': 'Reimburse'};

/// Employee dashboard. What it shows follows the account's roles: role panels, commission for sales, approvals for approvers.
class StaffHomePage extends StatelessWidget {
  const StaffHomePage({super.key});

  void _open(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  Future<Map<String, dynamic>> _load() async {
    final api = Session.instance.api;
    final home = asMap((await api.get('/staff/home'))['data']);
    if (home['has_commission'] == true) {
      home['commission'] = asMap((await api.get('/staff/commission'))['data']);
    }
    final keys = [for (final p in (home['panels'] as List? ?? const [])) asMap(p)['key']];
    // Decides the bottom navigation of the shell.
    await Session.instance.updateUser({'photo': home['photo'], 'layout': keys.contains('marketing') && !keys.contains('operations') ? 'marketing' : 'default'});
    return home;
  }

  @override
  Widget build(BuildContext context) => AsyncBody<Map<String, dynamic>>(
    load: _load,
    interval: const Duration(seconds: 30),
    builder: (context, d, reload) {
      final approvals = asMap(d['approvals']);
      final waiting = approvals.values.fold<int>(0, (s, v) => s + toNum(v).toInt());
      final hasCommission = d['has_commission'] == true;
      final commission = asMap(d['commission']);
      final attendance = asMap(d['attendance']);
      final checkIn = str(attendance['check_in']);
      final checkOut = str(attendance['check_out']);
      final panels = [for (final p in (d['panels'] as List? ?? const [])) asMap(p)];
      // A marketing account gets its own layout; managers who also sell keep the operations view.
      final marketing = panels.where((p) => p['key'] == 'marketing').firstOrNull;
      if (marketing != null && !panels.any((p) => p['key'] == 'operations')) {
        return pageList(marketingHome(context, d, marketing, MarketingActions(
          clients: (filter) => _open(context, CrmPage(filter: filter)),
          leads: () => _open(context, const CrmPage(tab: 2)),
          commission: () => AppNav.select(1),
          attendance: () => _open(context, const TrainerAttendancePage()),
          reload: reload,
          // CRM opens from "Klien saya", QR from the middle button, Komisi and Dokumen from the bottom bar.
          shortcuts: [
            if (approvals.isNotEmpty) QuickAction('Persetujuan', Icons.fact_check_rounded, amber, () => _open(context, const ApprovalsPage())),
          ],
        )));
      }
      VoidCallback? opener(Map<String, dynamic> p) => p['action'] == 'crm' ? () => _open(context, const CrmPage()) : null;

      // Managers and owners lead with the achievement; attendance moves to a slim row at the bottom.
      final achievement = asMap(panels.where((p) => p['key'] == 'operations').firstOrNull?['achievement']);

      return pageList([
        if (achievement.isNotEmpty) AchievementHero(achievement) else HeroCard(
          colors: const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)],
          onTap: () => _open(context, const TrainerAttendancePage()),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 6, children: [
              GlassPill(Fmt.date(DateTime.now().toIso8601String(), pattern: 'EEEE, d MMM'), icon: Icons.today_rounded),
              GlassPill(str(d['role'], 'Staff'), icon: Icons.workspace_premium_rounded),
            ]),
            const SizedBox(height: 16),
            Text(
              checkIn.isEmpty ? (d['qr_checkin'] == false ? 'Presensi via fingerprint' : 'Belum presensi hari ini') : (checkOut.isEmpty ? 'Masuk ${Fmt.time(checkIn)}' : '${Fmt.time(checkIn)} – ${Fmt.time(checkOut)}'),
              style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -.5),
            ),
            const SizedBox(height: 6),
            Text(
              [str(d['position']), str(d['branch'])].where((e) => e.isNotEmpty).join(' • '),
              style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          ]),
        ),
        if (d['linked'] != true) ...[
          const SizedBox(height: 12),
          const Panel(child: Text('Akun Anda belum terhubung ke data karyawan, sehingga Dokumen dan presensi belum bisa dipakai. Hubungi admin.')),
        ],
        if (achievement.isNotEmpty && waiting > 0) ...[
          const SizedBox(height: 14),
          Panel(
            onTap: () => _open(context, const ApprovalsPage()),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const IconChip(Icons.fact_check_rounded, color: amber, size: 38),
              const SizedBox(width: 12),
              Expanded(child: Text('$waiting pengajuan menunggu persetujuan', style: const TextStyle(fontWeight: FontWeight.w800))),
              const Icon(Icons.chevron_right_rounded),
            ]),
          ),
        ],
        if (achievement.isEmpty && (hasCommission || approvals.isNotEmpty)) ...[
          const SizedBox(height: 14),
          Row(children: [
            if (hasCommission)
              Expanded(
                child: InkWell(
                  onTap: () => _open(context, const StaffCommissionPage()),
                  child: MetricTile(label: 'Komisi\nbulan ini', value: Fmt.rupiah(commission['total']), icon: Icons.payments_rounded, color: emerald),
                ),
              ),
            if (hasCommission && approvals.isNotEmpty) const SizedBox(width: 10),
            if (approvals.isNotEmpty)
              Expanded(
                child: InkWell(
                  onTap: () => _open(context, const ApprovalsPage()),
                  child: MetricTile(label: 'Menunggu\npersetujuan', value: '$waiting', icon: Icons.fact_check_rounded, color: amber),
                ),
              ),
          ]),
        ],
        for (final p in panels)
          if (p['key'] != 'marketing') PanelStats(p, onOpen: opener(p)),
        const SectionTitle('Menu staff'),
        QuickGrid(
          columns: MediaQuery.sizeOf(context).width >= Breakpoints.wide ? 5 : 4,
          items: [
            if (d['has_crm'] == true) QuickAction('CRM', Icons.contact_phone_rounded, rose, () => _open(context, const CrmPage())),
            if (approvals.isNotEmpty) QuickAction('Persetujuan', Icons.fact_check_rounded, amber, () => _open(context, const ApprovalsPage())),
            if (hasCommission) QuickAction('Komisi', Icons.payments_rounded, emerald, () => _open(context, const StaffCommissionPage())),
            QuickAction('Dokumen', Icons.folder_copy_rounded, const Color(0xFF0D9488), () => _open(context, const TrainerDocumentsPage())),
            QuickAction('Jadwal', Icons.calendar_month_rounded, const Color(0xFF0891B2), () => _open(context, const WorkSchedulePage())),
            QuickAction('Lembur', Icons.more_time_rounded, violet, () => _open(context, const OvertimePage())),
            QuickAction('Reimburse', Icons.request_quote_rounded, rose, () => _open(context, const ReimbursementPage())),
            QuickAction('Cuti', Icons.event_available_rounded, brand, () => _open(context, const TrainerLeavePage())),
            QuickAction('Kasbon', Icons.account_balance_wallet_rounded, violet, () => _open(context, const TrainerLoanPage())),
            QuickAction('Kehadiran', Icons.history_rounded, const Color(0xFF64748B), () => _open(context, const TrainerAttendancePage())),
            if (d['qr_checkin'] != false) QuickAction('QR\ncheck-in', Icons.qr_code_2_rounded, violet, () => _open(context, const TrainerCheckinQrPage())),
          ],
        ),
        for (final p in panels)
          if (p['key'] != 'marketing') PanelList(p, onOpen: opener(p)),
        if (approvals.isNotEmpty && achievement.isEmpty) ...[
          const SectionTitle('Perlu tindakan'),
          Panel(
            onTap: () => _open(context, const ApprovalsPage()),
            child: Column(children: [
              for (final e in approvals.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(child: Text('Pengajuan ${_typeLabels[e.key] ?? e.key}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text('${toNum(e.value).toInt()}', style: const TextStyle(fontWeight: FontWeight.w900)),
                  ]),
                ),
            ]),
          ),
        ],
        if (achievement.isNotEmpty) ...[
          const SizedBox(height: 14),
          Panel(
            onTap: () => _open(context, const TrainerAttendancePage()),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              IconChip(Icons.fingerprint_rounded, color: checkIn.isEmpty ? amber : emerald, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  checkIn.isEmpty ? (d['qr_checkin'] == false ? 'Presensi via mesin fingerprint' : 'Belum presensi hari ini') : (checkOut.isEmpty ? 'Presensi masuk ${Fmt.time(checkIn)}' : 'Presensi ${Fmt.time(checkIn)} – ${Fmt.time(checkOut)}'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
          ),
        ],
      ]);
    },
  );
}
