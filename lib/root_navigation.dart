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
  int _responseCount = 0; // new responses to my sent SOSes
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
    final results = await Future.wait([
      _sosService.getUnreadReceivedCount(),
      _sosService.getNewResponseCount(),
    ]);
    if (mounted) {
      setState(() {
        _unreadAlerts = results[0];
        _responseCount = results[1];
      });
    }
  }

  void _onTabChanged(int index) {
    setState(() => _selectedIndex = index);
    // Clear both badge types when user opens Alerts tab
    if (index == 1) {
      setState(() {
        _unreadAlerts = 0;
        _responseCount = 0;
      });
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

        // Green badge when someone responded to my SOS; red for unread received
        final bool hasResponses = _responseCount > 0;
        final int alertsBadge =
            hasResponses ? _responseCount : _unreadAlerts;
        final List<int> badges = [0, alertsBadge, 0, 0, 0];
        final List<Color?> badgeColors = [
          null,
          hasResponses ? const Color(0xFF22C55E) : null,
          null,
          null,
          null,
        ];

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
                badgeColors: badgeColors,
                onChange: _onTabChanged,
              ),
            );
          },
        );
      },
    );
  }
}
