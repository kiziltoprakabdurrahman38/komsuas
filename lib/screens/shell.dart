import 'package:flutter/material.dart';

import '../layout.dart';
import '../models.dart';
import '../notification_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/market.dart';
import '../widgets/notification_banner.dart';
import '../widgets/notifications_sheet.dart';
import 'cook_screen.dart';
import 'explore_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'share_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.store});

  final AppStore store;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  late final List<Widget> _pages;

  static const _destinations = <({IconData icon, IconData selected, String label})>[
    (icon: Icons.home_outlined, selected: Icons.home, label: 'Ana Sayfa'),
    (icon: Icons.map_outlined, selected: Icons.map, label: 'Keşfet'),
    (icon: Icons.add_circle_outline, selected: Icons.add_circle, label: 'Paylaş'),
    (icon: Icons.soup_kitchen_outlined, selected: Icons.soup_kitchen, label: 'Mutfak'),
    (icon: Icons.receipt_long_outlined, selected: Icons.receipt_long, label: 'Siparişlerim'),
    (icon: Icons.person_outline, selected: Icons.person, label: 'Profilim'),
  ];

  void _goKitchen() => setState(() => _index = 3);

  void _applyDeepLinkPayload(String payload) {
    if (payload.startsWith('cook:')) {
      final id = payload.substring(5);
      if (id.isEmpty) return;
      widget.store.setFocusOrder(id);
      setState(() => _index = 3);
      return;
    }
    if (payload.startsWith('orders:')) {
      final id = payload.substring(7);
      if (id.isEmpty) return;
      widget.store.setFocusOrder(id);
      setState(() => _index = 4);
    }
  }

  void _openNotification(AppNotification note) {
    widget.store.markNotificationRead(note.id);
    widget.store.clearBanner(note.id);
    final orderId = note.orderId;
    if (orderId == null) {
      showNotificationsSheet(context, widget.store, onOpenNotification: _openNotification);
      return;
    }
    final cookKinds = {'order_new'};
    final goCook = cookKinds.contains(note.kind);
    widget.store.setFocusOrder(orderId);
    setState(() => _index = goCook ? 3 : 4);
  }

  @override
  void initState() {
    super.initState();
    widget.store.notificationNavigator = _openNotification;
    widget.store.notificationDeepLink = _applyDeepLinkPayload;
    NotificationService.onSelect = (payload) {
      if (payload != null) widget.store.handleNotificationPayload(payload);
    };
    _pages = [
      MarketView(
        key: const ValueKey('home'),
        store: widget.store,
        autofocusSearch: false,
        onManageKitchen: _goKitchen,
      ),
      ExploreScreen(store: widget.store, onManageKitchen: _goKitchen),
      ShareScreen(store: widget.store),
      CookScreen(store: widget.store, onShareTap: () => setState(() => _index = 2)),
      OrdersScreen(store: widget.store),
      ProfileScreen(store: widget.store),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.store.refreshGpsIfNeeded();
      final launch = NotificationService.launchPayload;
      if (launch != null && launch.isNotEmpty) {
        NotificationService.launchPayload = null;
        widget.store.handleNotificationPayload(launch);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    final mode = classifyScreen(size, orientation);
    final bottom = usesBottomBar(mode);

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_index != 0) setState(() => _index = 0);
      },
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          return NotificationHost(
            store: widget.store,
            onBannerTap: _openNotification,
            child: Scaffold(
              backgroundColor: sage,
              body: Row(
                children: [
                  if (!bottom)
                    NavigationRail(
                      extended: railExtended(mode),
                      backgroundColor: sage,
                      selectedIndex: _index,
                      onDestinationSelected: (value) => setState(() => _index = value),
                      labelType: railExtended(mode) ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                      destinations: [
                        for (final item in _destinations)
                          NavigationRailDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selected, color: item.label == 'Paylaş' ? brand : null),
                            label: Text(item.label),
                          ),
                      ],
                    ),
                  Expanded(
                    child: IndexedStack(
                      index: _index,
                      children: _pages,
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: bottom
                  ? NavigationBar(
                      backgroundColor: sage,
                      selectedIndex: _index,
                      onDestinationSelected: (value) => setState(() => _index = value),
                      destinations: [
                        for (final item in _destinations)
                          NavigationDestination(
                            icon: item.label == 'Paylaş'
                                ? _ShareGlyph(selected: false)
                                : Icon(item.icon),
                            selectedIcon: item.label == 'Paylaş'
                                ? const _ShareGlyph(selected: true)
                                : Icon(item.selected),
                            label: item.label == 'Ana Sayfa'
                                ? 'Ana'
                                : item.label == 'Siparişlerim'
                                    ? 'Sipariş'
                                    : item.label == 'Profilim'
                                        ? 'Profil'
                                        : item.label,
                          ),
                      ],
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }
}

class _ShareGlyph extends StatelessWidget {
  const _ShareGlyph({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: brand,
        shape: BoxShape.circle,
        boxShadow: selected ? const [BoxShadow(color: Color(0x330F766E), blurRadius: 8)] : null,
      ),
      child: const Icon(Icons.add, color: Colors.white, size: 22),
    );
  }
}
