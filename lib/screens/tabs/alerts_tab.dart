import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../main.dart';
import '../../models/sos_alert_model.dart';
import '../../models/alert_recipient_model.dart';
import '../../services/sos_service.dart';

class AlertsTab extends StatefulWidget {
  const AlertsTab({super.key});

  @override
  State<AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends State<AlertsTab>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _sosService = SOSService();

  List<SOSAlert> _sentAlerts = [];
  List<AlertRecipient> _receivedAlerts = [];
  bool _loadingSent = true;
  bool _loadingReceived = true;
  final Set<String> _reacting = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadSent();
    _loadReceived();
    _tabController.addListener(() {
      if (_tabController.index == 0 && !_loadingSent) {
        _loadSent(); // refresh sent list so sender sees new reactions immediately
      }
      if (_tabController.index == 1 && !_loadingReceived) {
        _loadReceived();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSent() async {
    if (!mounted) return;
    setState(() => _loadingSent = true);
    final alerts = await _sosService.getSentAlerts();
    if (!mounted) return;
    setState(() {
      _sentAlerts = alerts;
      _loadingSent = false;
    });
  }

  Future<void> _loadReceived() async {
    if (!mounted) return;
    setState(() => _loadingReceived = true);
    final alerts = await _sosService.getReceivedAlerts();
    // mark visible ones as read
    for (final r in alerts) {
      if (!r.hasRead) await _sosService.markAsRead(r.id);
    }
    if (!mounted) return;
    setState(() {
      _receivedAlerts = alerts;
      _loadingReceived = false;
    });
  }

  Future<void> _react(AlertRecipient r, bool isEnglish) async {
    if (_reacting.contains(r.id)) return;
    setState(() => _reacting.add(r.id));
    final ok = await _sosService.reactToAlert(r.id);
    if (!mounted) return;
    if (ok) {
      // Reload first so the card rebuilds with hasReacted=true before we
      // remove the ID from _reacting — prevents a brief re-enable flash.
      await _loadReceived();
      if (mounted) {
        setState(() => _reacting.remove(r.id));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isEnglish
              ? 'Response sent — the sender has been notified.'
              : 'Réponse envoyée — l\'expéditeur a été notifié.'),
          backgroundColor: const Color(0xFF22C55E),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    } else {
      // Only re-enable on failure so the user can retry
      setState(() => _reacting.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, lang, _) {
        final isEnglish = lang == 'en';
        return ValueListenableBuilder<bool>(
          valueListenable: isDarkMode,
          builder: (context, isDark, _) {
            final bg = isDark ? const Color(0xFF0D1117) : const Color(0xFFF3F4F6);
            final cardBg = isDark ? const Color(0xFF161B22) : Colors.white;
            final primaryText =
                isDark ? Colors.white : const Color(0xFF111827);
            final secondaryText =
                isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
            final border = isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.08);
            final tabIndicator = const Color(0xFF60A5FA);

            return Container(
              color: bg,
              child: SafeArea(
                child: Column(
                  children: [
                    // ── Header ──────────────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEnglish ? 'Alert Log' : 'Journal d\'alertes',
                                  style: TextStyle(
                                    color: primaryText,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isEnglish
                                      ? 'Sent & received SOS alerts'
                                      : 'Alertes SOS envoyées et reçues',
                                  style: TextStyle(
                                      color: secondaryText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              _loadSent();
                              _loadReceived();
                            },
                            icon: Icon(Icons.refresh_rounded,
                                color: secondaryText, size: 22),
                          ),
                        ],
                      ),
                    ),

                    // ── Tab bar ──────────────────────────────────────────
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicator: BoxDecoration(
                          color: tabIndicator,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        labelColor: Colors.white,
                        unselectedLabelColor: secondaryText,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                        tabs: [
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.send_rounded, size: 15),
                                const SizedBox(width: 6),
                                Text(isEnglish ? 'Sent' : 'Envoyées'),
                              ],
                            ),
                          ),
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.move_to_inbox_rounded, size: 15),
                                const SizedBox(width: 6),
                                Text(isEnglish ? 'Received' : 'Reçues'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ── Tab views ────────────────────────────────────────
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          // SENT
                          _loadingSent
                              ? _loader(secondaryText)
                              : _sentAlerts.isEmpty
                                  ? _empty(
                                      isEnglish
                                          ? 'No alerts sent yet'
                                          : 'Aucune alerte envoyée',
                                      isEnglish
                                          ? 'Your SOS alerts will appear here'
                                          : 'Vos alertes SOS apparaîtront ici',
                                      Icons.send_rounded,
                                      secondaryText)
                                  : RefreshIndicator(
                                      onRefresh: _loadSent,
                                      child: ListView.builder(
                                        padding: const EdgeInsets.fromLTRB(
                                            16, 0, 16, 100),
                                        itemCount: _sentAlerts.length,
                                        itemBuilder: (ctx, i) => _sentCard(
                                          _sentAlerts[i],
                                          cardBg,
                                          primaryText,
                                          secondaryText,
                                          border,
                                          isDark,
                                          isEnglish,
                                        ),
                                      ),
                                    ),

                          // RECEIVED
                          _loadingReceived
                              ? _loader(secondaryText)
                              : _receivedAlerts.isEmpty
                                  ? _empty(
                                      isEnglish
                                          ? 'No alerts received'
                                          : 'Aucune alerte reçue',
                                      isEnglish
                                          ? 'SOS alerts from your contacts will appear here'
                                          : 'Les alertes de vos contacts apparaîtront ici',
                                      Icons.inbox_rounded,
                                      secondaryText)
                                  : RefreshIndicator(
                                      onRefresh: _loadReceived,
                                      child: ListView.builder(
                                        padding: const EdgeInsets.fromLTRB(
                                            16, 0, 16, 100),
                                        itemCount: _receivedAlerts.length,
                                        itemBuilder: (ctx, i) =>
                                            _receivedCard(
                                          _receivedAlerts[i],
                                          cardBg,
                                          primaryText,
                                          secondaryText,
                                          border,
                                          isDark,
                                          isEnglish,
                                        ),
                                      ),
                                    ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── Sent alert card ───────────────────────────────────────────────────
  Widget _sentCard(
    SOSAlert alert,
    Color cardBg,
    Color primaryText,
    Color secondaryText,
    Color border,
    bool isDark,
    bool isEnglish,
  ) {
    final reacted = alert.recipients.where((r) => r.hasReacted).length;
    final read = alert.recipients.where((r) => r.hasRead).length;
    final total = alert.recipients.length;

    // Border: green ≥1 responded, amber ≥1 read, red otherwise
    final Color borderColor = reacted > 0
        ? const Color(0xFF22C55E)
        : read > 0
            ? const Color(0xFFF59E0B)
            : Colors.redAccent;

    final rowBg = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

    return Card(
      color: cardBg,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor.withValues(alpha: 0.5), width: 1.5),
      ),
      elevation: 0,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: borderColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.sos_rounded, color: borderColor, size: 20),
          ),
          title: Text(
            _formatTime(alert.createdAt, isEnglish),
            style: TextStyle(
                color: primaryText, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              if (alert.location.address != null)
                Text(
                  alert.location.address!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: secondaryText, fontSize: 11),
                ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _pill('$total ${isEnglish ? 'notified' : 'notifiés'}',
                      Colors.blue, isDark),
                  if (read > 0)
                    _pill('$read ${isEnglish ? 'read' : 'lu'}',
                        const Color(0xFFF59E0B), isDark),
                  if (reacted > 0)
                    _pill(
                        '$reacted ${isEnglish ? 'responding' : 'en route'}',
                        const Color(0xFF22C55E),
                        isDark),
                ],
              ),
            ],
          ),
          children: [
            // ── Device info snapshot ──────────────────────────────
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: rowBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish ? 'Device snapshot at alert time' : 'Snapshot appareil à l\'envoi',
                    style: TextStyle(
                        color: secondaryText,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 10),
                  _deviceRow(Icons.phone_android_rounded,
                      isEnglish ? 'Device' : 'Appareil',
                      alert.deviceInfo.model, primaryText, secondaryText),
                  const SizedBox(height: 6),
                  _deviceRow(Icons.memory_rounded,
                      isEnglish ? 'System' : 'Système',
                      alert.deviceInfo.osVersion, primaryText, secondaryText),
                  const SizedBox(height: 6),
                  _deviceRow(
                    Icons.battery_charging_full_rounded,
                    isEnglish ? 'Battery' : 'Batterie',
                    alert.deviceInfo.batteryLevel != null
                        ? '${alert.deviceInfo.batteryLevel}% — ${alert.deviceInfo.batteryState.toUpperCase()}'
                        : (isEnglish ? 'Unknown' : 'Inconnu'),
                    primaryText,
                    secondaryText,
                  ),
                  if (alert.location.address != null) ...[
                    const SizedBox(height: 6),
                    _deviceRow(Icons.place_rounded,
                        isEnglish ? 'Location' : 'Position',
                        alert.location.address!, primaryText, secondaryText),
                  ],
                ],
              ),
            ),

            // ── Recipients ────────────────────────────────────────
            if (alert.recipients.isEmpty)
              Text(
                isEnglish
                    ? 'No recipient data yet'
                    : 'Aucune donnée destinataire',
                style: TextStyle(color: secondaryText, fontSize: 12),
              )
            else
              Column(
                children: alert.recipients
                    .map((r) => _recipientRow(r, primaryText, secondaryText,
                        border, isDark, isEnglish))
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _deviceRow(IconData icon, String label, String value,
      Color primaryText, Color secondaryText) {
    return Row(
      children: [
        Icon(icon, size: 13, color: secondaryText.withValues(alpha: 0.6)),
        const SizedBox(width: 8),
        Text('$label: ',
            style: TextStyle(
                color: secondaryText, fontSize: 11, fontWeight: FontWeight.w500)),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: primaryText, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _recipientRow(
    AlertRecipient r,
    Color primaryText,
    Color secondaryText,
    Color border,
    bool isDark,
    bool isEnglish,
  ) {
    final initials = _nameInitials(r.name, r.phone);
    final displayName = r.name?.isNotEmpty == true ? r.name! : r.phone;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: Colors.blue.withValues(alpha: 0.15),
            child: Text(
              initials,
              style: const TextStyle(
                  color: Colors.blue,
                  fontSize: 14,
                  fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: TextStyle(
                      color: primaryText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                // Always show the phone number below, smaller
                Text(
                  r.phone,
                  style: TextStyle(color: secondaryText, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _statusBadge(
                  r.hasAccount
                      ? (isEnglish ? 'Has app' : 'A l\'app')
                      : (isEnglish ? 'No app' : 'Sans app'),
                  r.hasAccount ? Colors.blue : Colors.grey),
              const SizedBox(height: 4),
              if (r.hasReacted)
                _statusBadge(
                    isEnglish ? '✓ On the way' : '✓ En route',
                    const Color(0xFF22C55E))
              else if (r.hasRead)
                _statusBadge(isEnglish ? 'Read' : 'Lu', Colors.amber)
              else
                _statusBadge(
                    isEnglish ? 'Delivered' : 'Livré', Colors.grey),
            ],
          ),
        ],
      ),
    );
  }

  /// Returns 1-2 letter initials — prefers name letters, falls back to first
  /// alphanumeric character in the phone number.
  String _nameInitials(String? name, String phone) {
    if (name != null && name.trim().isNotEmpty) {
      final words = name.trim().split(RegExp(r'\s+'));
      if (words.length >= 2) {
        return '${words[0][0]}${words[1][0]}'.toUpperCase();
      }
      return words[0][0].toUpperCase();
    }
    // No name — pick first digit from phone, skip symbols
    final digit = phone.split('').firstWhere(
      (c) => RegExp(r'[0-9]').hasMatch(c),
      orElse: () => '?',
    );
    return digit;
  }

  // ── Received alert card — comprehensive full-detail view ─────────────
  Widget _receivedCard(
    AlertRecipient r,
    Color cardBg,
    Color primaryText,
    Color secondaryText,
    Color border,
    bool isDark,
    bool isEnglish,
  ) {
    // Border reflects the highest status reached
    final Color statusColor = r.hasReacted
        ? const Color(0xFF22C55E)
        : r.hasRead
            ? const Color(0xFFF59E0B)
            : Colors.redAccent;

    final Color rowBg = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

    // Split the concatenated address string into individual parts.
    // Format is most-specific first: "Street, Quarter, City, Region, Country"
    // We reverse to display Country → Region → City → Quarter → Street.
    final addressParts = (r.address ?? '').split(', ').where((s) => s.isNotEmpty).toList();
    final addressLabels = isEnglish
        ? ['Country', 'Region', 'City', 'Quarter', 'Street']
        : ['Pays', 'Région', 'Ville', 'Quartier', 'Rue'];
    final addressIcons = [
      Icons.flag_rounded,
      Icons.map_rounded,
      Icons.location_city_rounded,
      Icons.holiday_village_rounded,
      Icons.turn_right_rounded,
    ];
    // Pair reversed parts with labels (country=last part, street=first)
    final reversedParts = addressParts.reversed.toList();

    final hasBattery = r.batteryLevel != null;
    final hasDevice = (r.deviceModel?.isNotEmpty ?? false) ||
        (r.osVersion?.isNotEmpty ?? false);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor.withValues(alpha: 0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: isDark ? 0.12 : 0.06),
            blurRadius: 20,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.sos_rounded,
                      color: Colors.redAccent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEnglish ? '🆘 SOS ALERT RECEIVED' : '🆘 ALERTE SOS REÇUE',
                        style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 4),
                      // Sender name
                      Row(
                        children: [
                          Icon(Icons.person_rounded,
                              size: 12,
                              color: secondaryText.withValues(alpha: 0.7)),
                          const SizedBox(width: 4),
                          Text(
                            r.senderName?.isNotEmpty == true
                                ? r.senderName!
                                : (isEnglish ? 'Unknown' : 'Inconnu'),
                            style: TextStyle(
                                color: primaryText,
                                fontSize: 12,
                                fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      // Sender phone
                      if (r.senderPhone?.isNotEmpty == true) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(Icons.phone_rounded,
                                size: 11,
                                color: secondaryText.withValues(alpha: 0.7)),
                            const SizedBox(width: 4),
                            Text(
                              r.senderPhone!,
                              style: TextStyle(
                                  color: secondaryText, fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                      // Device
                      if (r.deviceModel?.isNotEmpty == true) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(Icons.phone_android_rounded,
                                size: 11,
                                color: secondaryText.withValues(alpha: 0.7)),
                            const SizedBox(width: 4),
                            Text(
                              r.deviceModel!,
                              style: TextStyle(
                                  color: secondaryText, fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 3),
                      Text(
                        _formatTime(r.alertSentAt ?? r.createdAt, isEnglish),
                        style: TextStyle(color: secondaryText, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                // Status badge
                _statusBadge(
                  r.hasReacted
                      ? (isEnglish ? '✓ Responded' : '✓ Répondu')
                      : r.hasRead
                          ? (isEnglish ? '👁 Viewed' : '👁 Vu')
                          : (isEnglish ? '🔴 New' : '🔴 Nouveau'),
                  statusColor,
                ),
              ],
            ),
          ),

          Divider(height: 1, color: border),

          // ── SOS Message ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: isDark ? 0.06 : 0.05),
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.format_quote_rounded,
                      color: Colors.redAccent.withValues(alpha: 0.6), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      r.alertMessage ??
                          (isEnglish
                              ? 'I need help! Please respond to my SOS alert.'
                              : 'J\'ai besoin d\'aide ! Veuillez répondre à mon alerte SOS.'),
                      style: TextStyle(
                          color: primaryText,
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Location section ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionLabel(
                    isEnglish ? 'Precise Location' : 'Localisation précise',
                    Icons.place_rounded,
                    Colors.redAccent,
                    primaryText),
                const SizedBox(height: 10),

                // Map
                if (r.hasCoordinates)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      height: 230,
                      child: FlutterMap(
                        options: MapOptions(
                          initialCenter:
                              LatLng(r.latitude!, r.longitude!),
                          initialZoom: 16,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.all,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName:
                                'com.safetiping.safetiping_app',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(r.latitude!, r.longitude!),
                                width: 52,
                                height: 52,
                                child: const Icon(Icons.location_pin,
                                    color: Colors.red, size: 44),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                if (r.hasCoordinates) const SizedBox(height: 10),

                // Coordinate row
                if (r.hasCoordinates)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: rowBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.my_location_rounded,
                            size: 13,
                            color: secondaryText.withValues(alpha: 0.7)),
                        const SizedBox(width: 8),
                        Text(
                          '${r.latitude!.toStringAsFixed(6)}, ${r.longitude!.toStringAsFixed(6)}',
                          style: TextStyle(
                              color: const Color(0xFF60A5FA),
                              fontSize: 11,
                              fontFamily: 'Courier',
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),

                // Address parts (Country → Street, most general first)
                if (reversedParts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...List.generate(
                    reversedParts.length.clamp(0, 5),
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: rowBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              i < addressIcons.length
                                  ? addressIcons[i]
                                  : Icons.place_rounded,
                              size: 14,
                              color:
                                  Colors.redAccent.withValues(alpha: 0.7),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              i < addressLabels.length
                                  ? addressLabels[i]
                                  : '',
                              style: TextStyle(
                                  color: secondaryText,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                reversedParts[i],
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: primaryText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ── Device info snapshot ──────────────────────────────────────
          if (hasBattery || hasDevice)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel(
                      isEnglish
                          ? 'Device at alert time'
                          : 'Appareil au moment de l\'alerte',
                      Icons.phone_android_rounded,
                      Colors.blue,
                      primaryText),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: rowBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: [
                        if (r.deviceModel?.isNotEmpty ?? false)
                          _deviceRow(
                              Icons.devices_rounded,
                              isEnglish ? 'Device' : 'Appareil',
                              r.deviceModel!,
                              primaryText,
                              secondaryText),
                        if ((r.deviceModel?.isNotEmpty ?? false) &&
                            (r.osVersion?.isNotEmpty ?? false))
                          const SizedBox(height: 6),
                        if (r.osVersion?.isNotEmpty ?? false)
                          _deviceRow(
                              Icons.memory_rounded,
                              isEnglish ? 'System' : 'Système',
                              r.osVersion!,
                              primaryText,
                              secondaryText),
                        if (hasBattery) ...[
                          const SizedBox(height: 6),
                          _deviceRow(
                            Icons.battery_charging_full_rounded,
                            isEnglish ? 'Battery' : 'Batterie',
                            r.batteryState != null
                                ? '${r.batteryLevel}% — ${r.batteryState!.toUpperCase()}'
                                : '${r.batteryLevel}%',
                            primaryText,
                            secondaryText,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // ── Reaction button ───────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: r.hasReacted
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color:
                          const Color(0xFF22C55E).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: const Color(0xFF22C55E)
                              .withValues(alpha: 0.4)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_rounded,
                            color: Color(0xFF22C55E), size: 20),
                        SizedBox(width: 10),
                        Text(
                          'On my way — Response sent ✓',
                          style: TextStyle(
                              color: Color(0xFF22C55E),
                              fontSize: 14,
                              fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  )
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _reacting.contains(r.id)
                          ? null
                          : () => _react(r, isEnglish),
                      icon: _reacting.contains(r.id)
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: secondaryText))
                          : const Icon(Icons.directions_run_rounded,
                              size: 20),
                      label: Text(
                        _reacting.contains(r.id)
                            ? (isEnglish
                                ? 'Sending response…'
                                : 'Envoi en cours…')
                            : (isEnglish ? 'I\'m on my way!' : 'J\'arrive !'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        // Explicit grey so the red backgroundColor does not
                        // bleed through when onPressed is null.
                        disabledBackgroundColor:
                            isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.08),
                        disabledForegroundColor: secondaryText,
                        padding:
                            const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(
      String label, IconData icon, Color iconColor, Color textColor) {
    return Row(
      children: [
        Icon(icon, size: 15, color: iconColor.withValues(alpha: 0.8)),
        const SizedBox(width: 7),
        Text(
          label.toUpperCase(),
          style: TextStyle(
              color: textColor,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2),
        ),
      ],
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────

  Widget _loader(Color color) => Center(
        child: CircularProgressIndicator(
            color: const Color(0xFF60A5FA),
            strokeWidth: 2,
            backgroundColor: color.withValues(alpha: 0.2)),
      );

  Widget _empty(String title, String subtitle, IconData icon, Color color) =>
      Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: color.withValues(alpha: 0.4)),
              const SizedBox(height: 16),
              Text(title,
                  style: TextStyle(
                      color: color,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: color.withValues(alpha: 0.6), fontSize: 13)),
            ],
          ),
        ),
      );

  Widget _pill(String label, Color color, bool isDark) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.12 : 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w700)),
      );

  Widget _statusBadge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w600)),
      );

  String _formatTime(DateTime dt, bool isEnglish) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) {
      return isEnglish ? 'Just now' : 'À l\'instant';
    } else if (diff.inHours < 1) {
      return isEnglish
          ? '${diff.inMinutes}m ago'
          : 'Il y a ${diff.inMinutes}min';
    } else if (diff.inDays < 1) {
      return isEnglish
          ? '${diff.inHours}h ago'
          : 'Il y a ${diff.inHours}h';
    } else {
      return '${dt.day}/${dt.month}/${dt.year}';
    }
  }
}
