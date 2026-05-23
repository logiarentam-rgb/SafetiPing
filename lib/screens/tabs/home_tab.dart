import 'package:flutter/material.dart';
import 'components/tab_template.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabTemplate(
      icon: Icons.shield_rounded,
      title: "SOS Command Center",
      subtitle: "The massive red 40% circular button and countdown timers will be built here.",
      color: Colors.redAccent,
    );
  }
}