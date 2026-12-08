import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../common/chat_page.dart';
import '../common/notifications_page.dart';
import '../common/profile_page.dart';
import '../core/api.dart';
import '../core/notifications_hub.dart';
import '../trainer/checkin_qr_page.dart';
import '../trainer/documents_page.dart';
import '../ui/backdrop.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import '../ui/top_banner.dart';
import 'staff_commission_page.dart';
import 'staff_home_page.dart';

/// Shell for every employee who is not a trainer: home, attendance QR and profile.
/// Marketing accounts also get Komisi and Dokumen in the bottom navigation.
class StaffShell extends StatefulWidget {
  const StaffShell({super.key});

  @override
  State<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends State<StaffShell> {
  /// Mutated in place so the navigation of pushed pages (AppNav) stays in step.
  final List<NavItem> _items = [];
  final Set<String> _visited = {'Beranda'};

  int _index = 0;
  bool? _marketing;
  bool? _qr;

  /// The home page records which layout the account has, from the server.
  void _syncItems() {
    final marketing = Session.instance.user['layout'] == 'marketing';
    final qr = Session.instance.qrCheckin;
    if (marketing == _marketing && qr == _qr) return;
    final current = _items.isEmpty ? 'Beranda' : _items[_index].label;
    _marketing = marketing;
    _qr = qr;
    _items
      ..clear()
      ..addAll([
        const NavItem('Beranda', Icons.home_outlined, Icons.home_rounded),
        if (marketing) const NavItem('Komisi', Icons.payments_outlined, Icons.payments_rounded),
        if (qr) NavItem('QR', Icons.qr_code_2_rounded, Icons.qr_code_2_rounded, onAction: _openQr),
        // Without the QR button there is room for Dokumen on every staff account.
        if (marketing || !qr) const NavItem('Dokumen', Icons.folder_copy_outlined, Icons.folder_copy_rounded),
        const NavItem('Profil', Icons.person_outline, Icons.person),
      ]);
    final at = _items.indexWhere((i) => i.label == current);
    _index = at < 0 ? 0 : at;
  }

  /// Tabs are built on first visit, then kept alive.
  Widget _page(NavItem item) {
    if (!_visited.contains(item.label)) return const SizedBox.shrink();
    return KeyedSubtree(
      key: ValueKey(item.label),
      child: switch (item.label) {
        'Beranda' => const StaffHomePage(),
        'Komisi' => const StaffCommissionPage(embedded: true),
        'Dokumen' => const TrainerDocumentsPage(embedded: true),
        'Profil' => const ProfilePage(),
        _ => const SizedBox.shrink(),
      },
    );
  }

  void _openQr() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const TrainerCheckinQrPage()));

  @override
  void initState() {
    super.initState();
    _syncItems();
    AppNav.register(items: _items, current: () => _index, go: go, responsive: kIsWeb);
    final hub = NotificationsHub.instance;
    hub.onIncoming = (title, message) => showTopBanner(title: title, message: message, onTap: _openNotifications);
    hub.onChat = (m) => showTopBanner(
      title: m['type'] == 'group' ? '${m['name']} • Semua Staff' : '${m['name']}',
      message: '${m['body']}',
      onTap: _openChat,
    );
    hub.start();
  }

  @override
  void dispose() {
    AppNav.unregister();
    dismissTopBanner();
    NotificationsHub.instance
      ..onIncoming = null
      ..onChat = null
      ..stop();
    super.dispose();
  }

  void go(int i) => setState(() => _index = i);

  void _openChat() => appNavigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => const ChatListPage()));

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NotificationsPage()));
    NotificationsHub.instance.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Session.instance,
    builder: (context, _) {
      _syncItems();
      _visited.add(_items[_index].label);
      final desktop = AppNav.responsive && isDesktopWidth(context);
      final maxWidth = contentMaxWidth(context);
      void select(int i) => _items[i].onAction != null ? _items[i].onAction!() : go(i);
      final content = Column(children: [
        TopBar(title: _index == 0 ? Session.instance.name : _items[_index].label, home: _index == 0, onBack: () => go(0), onBell: _openNotifications, onChat: _openChat),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: IndexedStack(index: _index, children: [for (final item in _items) KeyedSubtree(key: ValueKey('tab-${item.label}'), child: _page(item))]),
            ),
          ),
        ),
      ]);
      return PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) go(0);
        },
        child: Scaffold(
          extendBody: !desktop,
          body: desktop
              ? Row(children: [SideNav(index: _index, items: _items, onSelect: select), Expanded(child: AppBackdrop(child: content))])
              : AppBackdrop(child: content),
          bottomNavigationBar: desktop
              ? null
              : Align(
                  alignment: Alignment.bottomCenter,
                  heightFactor: 1,
                  child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: FloatingNav(index: _index, onSelect: select, items: _items)),
                ),
        ),
      );
    },
  );
}
