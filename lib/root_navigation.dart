import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';
import 'screens/tabs/home_tab.dart';
import 'screens/tabs/alerts_tab.dart';
import 'screens/tabs/network_tab.dart';
import 'screens/tabs/shop_tab.dart';
import 'screens/tabs/profile_tab.dart';
import 'components/fluid_nav_bar.dart';
import 'services/sos_service.dart';

class RootNavigation extends StatefulWidget {
  const RootNavigation({super.key});

  @override
  State<RootNavigation> createState() => _RootNavigationState();
}

class _RootNavigationState extends State<RootNavigation> {
  int _selectedIndex = 0;
  int _unreadAlerts = 0;
  Timer? _badgeTimer;
  final _sosService = SOSService();

  static const List<Widget> _pages = [
    HomeTab(),
    AlertsTab(),
    NetworkTab(),
    ShopTab(),
    ProfileTab(),
  ];

  @override
  void initState() {
    super.initState();
    _refreshBadge();
    // Re-check every 30 seconds for new received alerts
    _badgeTimer = Timer.periodic(const Duration(seconds: 30), (_) => _refreshBadge());
  }

  @override
  void dispose() {
    _badgeTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshBadge() async {
    final count = await _sosService.getUnreadReceivedCount();
    if (mounted) setState(() => _unreadAlerts = count);
  }

  void _onTabChanged(int index) {
    setState(() => _selectedIndex = index);
    // Clear badge when user opens Alerts tab
    if (index == 1 && _unreadAlerts > 0) {
      setState(() => _unreadAlerts = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, currentLang, child) {
        final bool isEnglish = currentLang == 'en';

        final List<String> labels = [
          'SOS',
          isEnglish ? 'Alerts' : 'Alertes',
          isEnglish ? 'Network' : 'Réseau',
          isEnglish ? 'Shop' : 'Boutique',
          isEnglish ? 'Profile' : 'Profil',
        ];

        final List<IconData> icons = [
          Icons.shield_rounded,
          Icons.notifications_active_rounded,
          Icons.people_alt_rounded,
          Icons.storefront_rounded,
          Icons.person_rounded,
        ];

        // badge list: index 1 = Alerts tab gets the unread count
        final List<int> badges = [0, _unreadAlerts, 0, 0, 0];

        return ValueListenableBuilder<bool>(
          valueListenable: isDarkMode,
          builder: (context, isDark, _) {
            final bgColor =
                isDark ? const Color(0xFF0D1117) : const Color(0xFFF3F4F6);

            return Scaffold(
              backgroundColor: bgColor,
              extendBody: true,
              body: IndexedStack(
                index: _selectedIndex,
                children: _pages,
              ),
              bottomNavigationBar: FluidNavBar(
                selectedIndex: _selectedIndex,
                labels: labels,
                icons: icons,
                badgeCounts: badges,
                onChange: _onTabChanged,
              ),
            );
          },
        );
      },
    );
  }
}
