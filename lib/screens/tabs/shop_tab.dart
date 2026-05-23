import 'package:flutter/material.dart';
import 'components/tab_template.dart';

class ShopTab extends StatelessWidget {
  const ShopTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabTemplate(
      icon: Icons.storefront_rounded,
      title: "SafetiDing Pro",
      subtitle: "MTN MoMo and Orange Money integrations for Pro unlocks will go here.",
      color: Color(0xFFFBBF24),
    );
  }
}