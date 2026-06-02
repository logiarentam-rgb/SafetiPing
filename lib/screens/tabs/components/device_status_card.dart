import 'package:flutter/material.dart';
import '../../../models/device_info_model.dart';

class DeviceStatusCard extends StatelessWidget {
  final DeviceInfoData? deviceInfo;
  final bool isLoading;
  final VoidCallback? onRefresh;
  final bool isDark;
  final bool isEnglish;

  const DeviceStatusCard({
    super.key,
    this.deviceInfo,
    this.isLoading = false,
    this.onRefresh,
    this.isDark = true,
    this.isEnglish = true,
  });

  Color _batteryColor(int? level) {
    if (level == null) return Colors.grey;
    if (level >= 80) return const Color(0xFF22C55E);
    if (level >= 50) return const Color(0xFFF59E0B);
    if (level >= 20) return const Color(0xFFF97316);
    return const Color(0xFFEF4444);
  }

  String _batteryLabel(int? level, bool isEnglish) {
    if (level == null) return isEnglish ? 'Unknown' : 'Inconnu';
    if (level >= 80) return isEnglish ? 'Good' : 'Bon';
    if (level >= 50) return isEnglish ? 'Fair' : 'Correct';
    if (level >= 20) return isEnglish ? 'Low' : 'Faible';
    return isEnglish ? 'Critical' : 'Critique';
  }

  String _translateState(String state, bool isEnglish) {
    if (!isEnglish) {
      switch (state.toLowerCase()) {
        case 'charging':
          return 'EN CHARGE';
        case 'discharging':
          return 'EN DÉCHARGE';
        case 'full':
          return 'PLEIN';
        case 'connected':
          return 'CONNECTÉ';
        default:
          return 'INCONNU';
      }
    }
    return state.replaceAll('_', ' ').toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final Color cardBg = isDark ? const Color(0xFF161B22) : Colors.white;
    final Color primaryText = isDark ? Colors.white : const Color(0xFF111827);
    final Color secondaryText = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final Color borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    final Color rowBg = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

    if (deviceInfo == null) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(
                    secondaryText.withValues(alpha: 0.6)),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              isEnglish ? 'Loading device info…' : 'Chargement des infos appareil…',
              style: TextStyle(color: secondaryText, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final batteryColor = _batteryColor(deviceInfo!.batteryLevel);
    final batteryLabel = _batteryLabel(deviceInfo!.batteryLevel, isEnglish);
    final batteryPercent = deviceInfo!.batteryLevel ?? 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
            blurRadius: 14,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: batteryColor.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.phone_android_rounded,
                        color: batteryColor, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    isEnglish ? 'Device Status' : 'État de l\'appareil',
                    style: TextStyle(
                        color: primaryText,
                        fontSize: 14,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              if (onRefresh != null)
                GestureDetector(
                  onTap: isLoading ? null : onRefresh,
                  child: Icon(
                    Icons.refresh_rounded,
                    color: secondaryText.withValues(alpha: isLoading ? 0.3 : 0.8),
                    size: 18,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 14),

          // ── Battery bar ──────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: batteryColor.withValues(alpha: isDark ? 0.08 : 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: batteryColor.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.battery_charging_full_rounded,
                    color: batteryColor, size: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEnglish ? 'Battery' : 'Batterie',
                        style: TextStyle(
                            color: secondaryText,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.4),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            '$batteryPercent%',
                            style: TextStyle(
                                color: primaryText,
                                fontSize: 22,
                                fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: batteryColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: batteryColor.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              batteryLabel,
                              style: TextStyle(
                                  color: batteryColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: batteryPercent / 100,
                          backgroundColor:
                              batteryColor.withValues(alpha: 0.15),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(batteryColor),
                          minHeight: 5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── Info rows ────────────────────────────────────────────────
          _infoRow(
            icon: Icons.bolt_rounded,
            label: isEnglish ? 'State' : 'État',
            value: _translateState(deviceInfo!.batteryState, isEnglish),
            primaryText: primaryText,
            secondaryText: secondaryText,
            rowBg: rowBg,
          ),
          const SizedBox(height: 6),
          _infoRow(
            icon: Icons.devices_rounded,
            label: isEnglish ? 'Device' : 'Appareil',
            value: deviceInfo!.model,
            primaryText: primaryText,
            secondaryText: secondaryText,
            rowBg: rowBg,
          ),
          const SizedBox(height: 6),
          _infoRow(
            icon: Icons.memory_rounded,
            label: isEnglish ? 'System' : 'Système',
            value: deviceInfo!.osVersion,
            primaryText: primaryText,
            secondaryText: secondaryText,
            rowBg: rowBg,
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color primaryText,
    required Color secondaryText,
    required Color rowBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: rowBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: secondaryText.withValues(alpha: 0.7)),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
                color: secondaryText, fontSize: 11, fontWeight: FontWeight.w500),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: primaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
