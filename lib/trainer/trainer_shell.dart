import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../common/chat_page.dart';
import '../common/notifications_page.dart';
import '../common/profile_page.dart';
import '../core/api.dart';
import '../core/notifications_hub.dart';
import '../ui/backdrop.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import '../ui/top_banner.dart';
import 'classes_page.dart';
import 'clients_page.dart';
import 'home_page.dart';
import 'schedule_page.dart';
import 'scan_page.dart';

class TrainerShell extends StatefulWidget {
  const TrainerShell({super.key});

  @override
  State<TrainerShell> createState() => _TrainerShellState();
}

class _TrainerShellState extends State<TrainerShell> {
  /// Trainers who only teach classes have no clients: that tab becomes "Kelas".
  bool get _classOnly => Session.instance.user['class_only'] == true;

  List<NavItem> get _navItems => [
    const NavItem('Beranda', Icons.home_outlined, Icons.home_rounded),
    const NavItem(
      'Jadwal',
      Icons.calendar_month_outlined,
      Icons.calendar_month,
    ),
    NavItem(
      'Scan',
      Icons.qr_code_scanner_rounded,
      Icons.qr_code_scanner_rounded,
      onAction: _openScan,
    ),
    if (_classOnly)
      const NavItem('Kelas', Icons.groups_outlined, Icons.groups)
    else
      const NavItem('Klien', Icons.groups_outlined, Icons.groups),
    const NavItem('Profil', Icons.person_outline, Icons.person),
  ];

  void _openScan() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const ScanAttendancePage()),
  );

  int _index = 0;

  @override
  void initState() {
    super.initState();
    AppNav.register(
      items: _navItems,
      current: () => _index,
      go: go,
      responsive: kIsWeb,
    );
    _startNotifications();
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

  /// Live unread count (Reverb + periodic refresh) and a banner for notifications that arrive while the app is open.
  void _startNotifications() {
    final hub = NotificationsHub.instance;
    hub.onIncoming = (title, message) => showTopBanner(
      title: title,
      message: message,
      onTap: _openNotifications,
    );
    hub.onChat = (m) => showTopBanner(
      title: m['type'] == 'group' ? '${m['name']} • Semua Staff' : '${m['name']}',
      message: '${m['body']}',
      onTap: _openChat,
    );
    hub.start();
  }

  void go(int i) => setState(() => _index = i);

  void _openChat() => appNavigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => const ChatListPage()));

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const NotificationsPage()),
    );
    NotificationsHub.instance.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Session.instance,
    builder: (context, _) => _buildShell(context),
  );

  Widget _buildShell(BuildContext context) {
    final classOnly = _classOnly;
    final navItems = _navItems;
    // keep the pages pushed above the shell in sync when the "Klien"/"Kelas" tab changes
    AppNav.register(items: navItems, current: () => _index, go: go, responsive: kIsWeb);
    final titles = [Session.instance.name, 'Jadwal', '', classOnly ? 'Kelas' : 'Klien', 'Profil'];
    final desktop = AppNav.responsive && isDesktopWidth(context);
    final maxWidth = contentMaxWidth(context);
    void select(int i) =>
        navItems[i].onAction != null ? navItems[i].onAction!() : go(i);
    final content = Column(
      children: [
        TopBar(
          title: titles[_index],
          home: _index == 0,
          onBack: () => go(0),
          onBell: _openNotifications, onChat: _openChat,
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: IndexedStack(
                index: _index,
                children: [
                  TrainerHomePage(onNavigate: go),
                  const SchedulePage(),
                  const SizedBox.shrink(), // the Scan button is an action, not a tab
                  classOnly ? const ClassesPage() : const ClientsPage(),
                  const ProfilePage(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) go(0);
      },
      child: Scaffold(
        extendBody: !desktop,
        body: desktop
            ? Row(
                children: [
                  SideNav(index: _index, items: navItems, onSelect: select),
                  Expanded(child: AppBackdrop(child: content)),
                ],
              )
            : AppBackdrop(child: content),
        bottomNavigationBar: desktop
            ? null
            : Align(
                alignment: Alignment.bottomCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: FloatingNav(
                    index: _index,
                    onSelect: select,
                    items: navItems,
                  ),
                ),
              ),
      ),
    );
  }
}
