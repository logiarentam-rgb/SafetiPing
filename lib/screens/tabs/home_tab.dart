import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/location_model.dart';
import '../../models/device_info_model.dart';
import '../../services/location_service.dart';
import '../../services/device_info_service.dart';
import '../../services/sos_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../main.dart';
import 'components/location_card.dart';
import 'components/sos_button.dart';
import 'components/device_status_card.dart';
import 'components/emergency_contact_preview.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> with TickerProviderStateMixin {
  late LocationService _locationService;
  late DeviceInfoService _deviceInfoService;
  late SOSService _sosService;
  final _supabase = Supabase.instance.client;

  LocationData? _currentLocation;
  DeviceInfoData? _deviceInfo;
  bool _isLocationPermissionGranted = false;
  bool _isLoadingLocation = false;
  bool _isLoadingDevice = false;
  int _sosCountdown = 0;
  final int _sosDefaultDuration = 5;
  bool _isSOSLoading = false;
  List<TrustedContact> _trustedContacts = [];
  StreamSubscription<LocationData>? _locationSubscription;

  late AnimationController _sosCountdownController;

  @override
  void initState() {
    super.initState();
    _locationService = LocationService();
    _deviceInfoService = DeviceInfoService();
    _sosService = SOSService();
    _sosCountdownController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _requestLocationPermission();
    await _initializeDeviceInfo();
    await _fetchTrustedContacts();
    if (_isLocationPermissionGranted) {
      await _getCurrentLocation();
      _startLocationTracking();
    }
  }

  Future<void> _requestLocationPermission() async {
    try {
      final granted = await _locationService.requestLocationPermission();
      if (!mounted) return;
      setState(() => _isLocationPermissionGranted = granted);
    } catch (e) {
      debugPrint('Error requesting location permission: $e');
    }
  }

  Future<void> _initializeDeviceInfo() async {
    if (!mounted) return;
    setState(() => _isLoadingDevice = true);
    try {
      final info = await _deviceInfoService.getDeviceInfo();
      if (!mounted) return;
      setState(() => _deviceInfo = info);
    } catch (e) {
      debugPrint('Error initializing device info: $e');
    } finally {
      if (mounted) setState(() => _isLoadingDevice = false);
    }
  }

  Future<void> _getCurrentLocation() async {
    if (!mounted) return;
    setState(() => _isLoadingLocation = true);
    try {
      final location = await _locationService.getCurrentLocation();
      if (!mounted) return;
      setState(() => _currentLocation = location);
    } catch (e) {
      debugPrint('Error getting current location: $e');
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  void _startLocationTracking() {
    _locationSubscription?.cancel();
    _locationSubscription = _locationService
        .getLocationStream(interval: const Duration(seconds: 30))
        .listen(
          (location) {
            if (mounted) setState(() => _currentLocation = location);
          },
          onError: (error) => debugPrint('Location stream error: $error'),
          cancelOnError: false,
        );
  }

  Future<void> _fetchTrustedContacts() async {
    try {
      final response = await _supabase.from('trusted_contacts').select().limit(6);
      final contacts = (response as List)
          .map((c) => TrustedContact(
                id: c['id'] as String,
                name: c['contact_name'] as String,
                phone: c['phone_number'] as String,
              ))
          .toList();
      if (!mounted) return;
      setState(() => _trustedContacts = contacts);
    } catch (e) {
      debugPrint('Error fetching trusted contacts: $e');
    }
  }

  void _handleSOSPress() {
    if (_sosCountdown > 0) return;
    setState(() => _sosCountdown = _sosDefaultDuration);
    _startCountdown();
  }

  void _startCountdown() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted && _sosCountdown > 0) {
        setState(() => _sosCountdown--);
        if (_sosCountdown == 0) {
          _triggerSOS();
          return false;
        }
        return true;
      }
      return false;
    });
  }

  Future<void> _triggerSOS() async {
    if (_currentLocation == null || _deviceInfo == null) {
      _showError(appLanguage.value == 'fr'
          ? 'Localisation ou infos appareil non disponibles'
          : 'Location or device info not available');
      return;
    }
    if (!mounted) return;
    setState(() => _isSOSLoading = true);
    try {
      final alert = await _sosService.createSOSAlert(
        location: _currentLocation!,
        deviceInfo: _deviceInfo!,
      );
      if (alert != null) {
        final contactPhones = _trustedContacts.map((c) => c.phone).toList();
        final contactNames = _trustedContacts.map((c) => c.name).toList();
        if (contactPhones.isNotEmpty) {
          await _sosService.notifyTrustedContacts(
            alert: alert,
            contactPhones: contactPhones,
            contactNames: contactNames,
          );
        }
        _showSuccess(
          appLanguage.value == 'fr' ? 'Alerte SOS Envoyée' : 'SOS Alert Sent',
          appLanguage.value == 'fr'
              ? 'Alerte envoyée à ${_trustedContacts.length} contact(s)'
              : 'Alert sent to ${_trustedContacts.length} trusted contact${_trustedContacts.length != 1 ? 's' : ''}',
        );
      } else {
        _showError(appLanguage.value == 'fr'
            ? "Échec de l'envoi de l'alerte"
            : 'Failed to send SOS alert');
      }
    } catch (e) {
      debugPrint('Error triggering SOS: $e');
      _showError(appLanguage.value == 'fr'
          ? "Erreur lors de l'envoi de l'alerte"
          : 'Error sending SOS alert');
    } finally {
      if (mounted) setState(() => _isSOSLoading = false);
    }
  }

  void _handleSOSCancel() {
    setState(() => _sosCountdown = 0);
    _showInfo(
      appLanguage.value == 'fr' ? 'Alerte Annulée' : 'SOS Alert Cancelled',
      appLanguage.value == 'fr'
          ? "Votre alerte n'a pas été envoyée"
          : 'Your alert was not sent',
    );
  }

  void _showSuccess(String title, String message) =>
      _showAlert(_AlertKind.success, title, message);

  void _showError(String message) =>
      _showAlert(_AlertKind.error, message, null);

  void _showInfo(String title, String message) =>
      _showAlert(_AlertKind.warning, title, message);

  void _showAlert(_AlertKind kind, String title, String? subtitle) {
    final isDark = isDarkMode.value;

    late final Color accent;
    late final IconData icon;
    switch (kind) {
      case _AlertKind.success:
        accent = const Color(0xFF22C55E);
        icon = Icons.check_circle_outline_rounded;
        break;
      case _AlertKind.error:
        accent = Colors.redAccent;
        icon = Icons.error_outline_rounded;
        break;
      case _AlertKind.warning:
        accent = const Color(0xFFF59E0B);
        icon = Icons.warning_amber_rounded;
        break;
    }

    // Dark: dark card with coloured border + icon
    // Light: solid colour background, white (or black for yellow) text
    final Color bg = isDark ? const Color(0xFF1C1C1E) : accent;
    final Color titleColor = isDark
        ? Colors.white
        : (kind == _AlertKind.warning ? Colors.black87 : Colors.white);
    final Color subtitleColor = isDark
        ? const Color(0xFF9CA3AF)
        : (kind == _AlertKind.warning
            ? Colors.black.withValues(alpha: 0.65)
            : Colors.white.withValues(alpha: 0.85));
    final Color iconColor = isDark ? accent : titleColor;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        dismissDirection: DismissDirection.horizontal,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        backgroundColor: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: isDark
              ? BorderSide(color: accent, width: 1.5)
              : BorderSide.none,
        ),
        elevation: 6,
        content: Row(
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                        color: titleColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 13),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: subtitleColor, fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ));
  }

  void _showMenuBottomSheet(
      BuildContext context, bool isDark, bool isEnglish, Color primaryText, Color cardBg) {
    final Color itemColor = isDark ? Colors.white70 : Colors.black87;
    showModalBottomSheet(
      context: context,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: itemColor.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                _menuItem(ctx, Icons.history_rounded,
                    isEnglish ? 'Alert History' : 'Historique des alertes', itemColor, primaryText),
                _menuItem(ctx, Icons.contacts_rounded,
                    isEnglish ? 'Edit Contacts' : 'Modifier les contacts', itemColor, primaryText),
                _menuItem(ctx, Icons.settings_rounded,
                    isEnglish ? 'Settings' : 'Paramètres', itemColor, primaryText),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _menuItem(BuildContext ctx, IconData icon, String label, Color iconColor, Color textColor) {
    return ListTile(
      leading: Icon(icon, color: iconColor, size: 22),
      title: Text(label, style: TextStyle(color: textColor, fontSize: 14, fontWeight: FontWeight.w500)),
      onTap: () {
        Navigator.pop(ctx);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$label — ${appLanguage.value == 'fr' ? 'Bientôt disponible' : 'Coming soon'}'),
            duration: const Duration(seconds: 2),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _sosCountdownController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, lang, _) {
        final bool isEnglish = lang == 'en';
        return ValueListenableBuilder<bool>(
          valueListenable: isDarkMode,
          builder: (context, isDark, _) {
            final Color scaffoldBg = isDark ? const Color(0xFF0D1117) : const Color(0xFFF3F4F6);
            final Color cardBg = isDark ? const Color(0xFF161B22) : Colors.white;
            final Color primaryText = isDark ? Colors.white : const Color(0xFF111827);
            final Color secondaryText = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

            return Stack(
              children: [
                Container(
                  color: scaffoldBg,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 100),
                      child: Column(
                        children: [
                          // ── Header ───────────────────────────────────────
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SafetiDing',
                                      style: TextStyle(
                                        color: primaryText,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isEnglish ? 'Emergency Alert System' : "Système d'alerte d'urgence",
                                      style: TextStyle(color: secondaryText, fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  onPressed: () => _showMenuBottomSheet(
                                      context, isDark, isEnglish, primaryText, cardBg),
                                  icon: Icon(Icons.menu_rounded, color: secondaryText, size: 26),
                                ),
                              ],
                            ),
                          ),

                          // ── SOS Button ───────────────────────────────────
                          const SizedBox(height: 8),
                          SOSButton(
                            onPressed: _handleSOSPress,
                            isCountdownActive: _sosCountdown > 0,
                            isLoading: _isSOSLoading,
                          ),

                          const SizedBox(height: 28),

                          // ── Location permission prompt ────────────────────
                          if (!_isLocationPermissionGranted)
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.location_off_rounded, color: Colors.orange, size: 24),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isEnglish ? 'Location Required' : 'Localisation Requise',
                                          style: TextStyle(color: primaryText, fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          isEnglish
                                              ? 'Enable location to use SOS alerts'
                                              : 'Activez la localisation pour les alertes SOS',
                                          style: TextStyle(color: secondaryText, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: _requestLocationPermission,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.orange,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isEnglish ? 'Enable' : 'Activer',
                                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // ── Location card (collapsible map) ──────────────
                          if (_isLocationPermissionGranted)
                            LocationCard(
                              location: _currentLocation,
                              isLoading: _isLoadingLocation,
                              onRefresh: _getCurrentLocation,
                              isDark: isDark,
                              isEnglish: isEnglish,
                            ),

                          // ── Device status card ────────────────────────────
                          DeviceStatusCard(
                            deviceInfo: _deviceInfo,
                            isLoading: _isLoadingDevice,
                            onRefresh: _initializeDeviceInfo,
                            isDark: isDark,
                            isEnglish: isEnglish,
                          ),

                          const SizedBox(height: 20),

                          // ── Be Aware button ───────────────────────────────
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            child: Opacity(
                              opacity: 0.5,
                              child: GestureDetector(
                                onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                  content: Text(isEnglish
                                      ? 'Be Aware feature coming soon'
                                      : 'Fonctionnalité Vigilance bientôt disponible'),
                                  duration: const Duration(seconds: 2),
                                )),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.blue.withValues(alpha: 0.3), width: 2),
                                    borderRadius: BorderRadius.circular(12),
                                    color: Colors.blue.withValues(alpha: 0.05),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.visibility_rounded, color: Colors.blue.withValues(alpha: 0.5), size: 20),
                                      const SizedBox(width: 12),
                                      Text(
                                        isEnglish ? 'Be Aware Mode' : 'Mode Vigilance',
                                        style: TextStyle(
                                          color: Colors.blue.withValues(alpha: 0.5),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),

                // ── Countdown modal overlay ───────────────────────────────
                if (_sosCountdown > 0)
                  _buildCountdownModal(context, isDark, isEnglish, primaryText, cardBg),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCountdownModal(
      BuildContext context, bool isDark, bool isEnglish, Color primaryText, Color cardBg) {
    return Container(
      color: Colors.black.withValues(alpha: 0.78),
      child: Center(
        child: Container(
          width: MediaQuery.of(context).size.width * 0.82,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
            boxShadow: [
              BoxShadow(color: Colors.redAccent.withValues(alpha: 0.25), blurRadius: 40, spreadRadius: 4),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isEnglish ? 'SOS ALERT' : 'ALERTE SOS',
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.redAccent, width: 3),
                  color: Colors.redAccent.withValues(alpha: 0.08),
                ),
                child: Center(
                  child: Text(
                    '$_sosCountdown',
                    style: TextStyle(
                      color: primaryText,
                      fontSize: 60,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                isEnglish ? 'Sending alert in...' : "Envoi de l'alerte dans...",
                style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _handleSOSCancel,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.redAccent),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    isEnglish ? 'Cancel' : 'Annuler',
                    style: const TextStyle(color: Colors.redAccent, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _AlertKind { success, error, warning }
