import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../common/notifications_page.dart';
import '../common/profile_page.dart';
import '../core/api.dart';
import '../core/notifications_hub.dart';
import '../ui/backdrop.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import '../ui/top_banner.dart';
import 'classes_page.dart';
import 'home_page.dart';
import 'membership_page.dart';
import 'qr_page.dart';

class MemberShell extends StatefulWidget {
  const MemberShell({super.key});

  @override
  State<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends State<MemberShell> {
  static const _navItems = [
    NavItem('Beranda', Icons.home_outlined, Icons.home_rounded),
    NavItem('Kelas', Icons.event_outlined, Icons.event_rounded),
    NavItem('Check-in', Icons.qr_code_2_rounded, Icons.qr_code_2_rounded, fab: true),
    NavItem('Langganan', Icons.card_membership_outlined, Icons.card_membership),
    NavItem('Profil', Icons.person_outline, Icons.person),
  ];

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
    hub.start();
  }

  void go(int i) => setState(() => _index = i);

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const NotificationsPage()),
    );
    NotificationsHub.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      Session.instance.name,
      'Kelas',
      'Check-in',
      'Langganan',
      'Profil',
    ];
    final desktop = AppNav.responsive && isDesktopWidth(context);
    final maxWidth = contentMaxWidth(context);
    final content = Column(
      children: [
        TopBar(
          title: titles[_index],
          home: _index == 0,
          onBack: () => go(0),
          onBell: _openNotifications,
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: IndexedStack(
                index: _index,
                children: [
                  MemberHomePage(onNavigate: go),
                  const ClassesPage(),
                  const QrPage(),
                  const MembershipPage(),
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
                  SideNav(index: _index, items: _navItems, onSelect: go),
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
                    onSelect: go,
                    items: _navItems,
                  ),
                ),
              ),
      ),
    );
  }
}
