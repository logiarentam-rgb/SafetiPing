import 'package:flutter/material.dart';
import '../../main.dart'; 
import 'screens/tabs/home_tab.dart';
import 'screens/tabs/alerts_tab.dart';
import 'screens/tabs/network_tab.dart';
import 'screens/tabs/shop_tab.dart';
import 'screens/tabs/profile_tab.dart';
import 'components/fluid_nav_bar.dart'; // 🚀 IMPORT THE NEW COMPONENT HERE

class RootNavigation extends StatefulWidget {
  const RootNavigation({super.key});

  @override
  State<RootNavigation> createState() => _RootNavigationState();
}

class _RootNavigationState extends State<RootNavigation> {
  int _selectedIndex = 0;

  static const Color bgColor = Color(0xFF0D1117);

  final List<Widget> _pages = [
    const HomeTab(),
    const AlertsTab(),
    const NetworkTab(),
    const ShopTab(),
    const ProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, currentLang, child) {
        final bool isEnglish = currentLang == 'en';

        // Set up the labels dynamically based on global language
        final List<String> labels = [
          isEnglish ? "SOS" : "SOS",
          isEnglish ? "Alerts" : "Alertes",
          isEnglish ? "Network" : "Réseau",
          isEnglish ? "Shop" : "Boutique",
          isEnglish ? "Profile" : "Profil",
        ];

        final List<IconData> icons = [
          Icons.shield_rounded,
          Icons.notifications_active_rounded,
          Icons.people_alt_rounded,
          Icons.storefront_rounded,
          Icons.person_rounded,
        ];

        return Scaffold(
          backgroundColor: bgColor,
          // extendBody allows the page content to scroll behind the floating bar
          extendBody: true, 
          body: IndexedStack(
            index: _selectedIndex,
            children: _pages,
          ),
          
          // 🚀 CALL THE FLUID NAV BAR HERE
          bottomNavigationBar: FluidNavBar(
            selectedIndex: _selectedIndex,
            labels: labels,
            icons: icons,
            onChange: (index) {
              setState(() {
                _selectedIndex = index;
              });
            },
          ),
        );
      },
    );
  }
}