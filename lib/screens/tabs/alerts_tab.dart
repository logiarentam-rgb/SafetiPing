import 'package:flutter/material.dart';
import 'components/tab_template.dart';

class AlertsTab extends StatelessWidget {
  const AlertsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabTemplate(
      icon: Icons.notifications_active_rounded,
      title: "Command Log",
      subtitle: "Incoming pings and historical sent SOS logs will appear here.",
      color: Color(0xFF60A5FA),
    );
  }
}