import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/sos_alert_model.dart';
import '../models/alert_recipient_model.dart';
import '../models/location_model.dart';
import '../models/device_info_model.dart';

class SOSService {
  static final SOSService _instance = SOSService._internal();
  final _supabase = Supabase.instance.client;

  factory SOSService() => _instance;
  SOSService._internal();

  // ── All possible formats the phone could be stored in ───────────────
  // The trusted_contacts screen stores numbers as "(+237) XXXXXXXXX".
  // Accounts are created as user_237XXXXXXXXX@... → we must match both.
  List<String> _phoneVariants() {
    final email = _supabase.auth.currentUser?.email ?? '';
    final match = RegExp(r'user_(\d+)@').firstMatch(email);
    if (match == null) return [];

    final rawDigits = match.group(1)!; // e.g. "237612345678"
    final variants = <String>{};

    // Strip country code to get local 9-digit part
    String local = rawDigits;
    if (rawDigits.startsWith('237') && rawDigits.length > 3) {
      local = rawDigits.substring(3); // "612345678"
    }

    variants.add(rawDigits);              // 237612345678
    variants.add('+$rawDigits');          // +237612345678
    variants.add(local);                  // 612345678
    variants.add('0$local');              // 0612345678
    variants.add('(+237) $local');        // (+237) 612345678  ← stored by contacts screen
    variants.add('+237 $local');          // +237 612345678
    variants.add('+237$local');           // +237612345678
    variants.add('237$local');            // 237612345678

    return variants.toList();
  }

  // ── Send SOS alert ───────────────────────────────────────────────────
  Future<SOSAlert?> createSOSAlert({
    required LocationData location,
    required DeviceInfoData deviceInfo,
    String message = 'I need help! Please respond to my SOS alert.',
  }) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      final response = await _supabase.from('sos_alerts').insert({
        'user_id': userId,
        'location_latitude': location.latitude,
        'location_longitude': location.longitude,
        'location_accuracy': location.accuracy,
        'location_address': location.address,
        'battery_level': deviceInfo.batteryLevel,
        'battery_state': deviceInfo.batteryState,
        'device_info': deviceInfo.toJson(),
        'message': message,
        'status': 'sent',
      }).select();

      if (response.isEmpty) throw Exception('Failed to create SOS alert');
      return SOSAlert.fromJson(response.first);
    } catch (e) {
      return null;
    }
  }

  // ── Notify trusted contacts & record recipients ───────────────────────
  Future<bool> notifyTrustedContacts({
    required SOSAlert alert,
    required List<String> contactPhones,
    List<String>? contactNames,
  }) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return false;

      final rows = <Map<String, dynamic>>[];
      for (int i = 0; i < contactPhones.length; i++) {
        final phone = contactPhones[i];
        final name = (contactNames != null && i < contactNames.length)
            ? contactNames[i]
            : null;
        rows.add({
          'sos_alert_id': alert.id,
          'recipient_phone': phone,
          'recipient_name': name,
          'location_latitude': alert.location.latitude,
          'location_longitude': alert.location.longitude,
          'location_address': alert.location.address,
          'battery_level': alert.deviceInfo.batteryLevel,
          'message': alert.message,
          'status': 'sent',
          'has_account': false,
        });
      }

      await _supabase.from('sos_notifications').insert(rows);

      // Also store the phone list on the alert itself for quick lookup
      final phonesJson = contactPhones
          .asMap()
          .entries
          .map((e) => {
                'phone': e.value,
                'name': contactNames != null && e.key < contactNames.length
                    ? contactNames[e.key]
                    : null,
              })
          .toList();
      await _supabase
          .from('sos_alerts')
          .update({'contacts_notified': phonesJson})
          .eq('id', alert.id!);

      return true;
    } catch (e) {
      return false;
    }
  }

  // ── Fetch my SENT alerts with recipient status ────────────────────────
  Future<List<SOSAlert>> getSentAlerts({int limit = 20}) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return [];

      // Fetch alerts and trusted contacts in parallel
      final results = await Future.wait([
        _supabase
            .from('sos_alerts')
            .select('*, sos_notifications(*)')
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(limit),
        _supabase
            .from('trusted_contacts')
            .select('phone_number, contact_name')
            .eq('user_id', userId),
      ]);

      final alerts = results[0] as List;
      final contacts = results[1] as List;

      // Build a phone→name lookup covering all common formats
      final phoneToName = <String, String>{};
      for (final c in contacts) {
        final phone = (c['phone_number'] as String? ?? '').trim();
        final name = (c['contact_name'] as String? ?? '').trim();
        if (phone.isEmpty || name.isEmpty) continue;
        phoneToName[phone] = name;
        final digits = phone.replaceAll(RegExp(r'\D'), '');
        phoneToName[digits] = name;
        if (digits.startsWith('237') && digits.length > 9) {
          phoneToName[digits.substring(3)] = name; // local 9-digit
        }
      }

      // Enrich each notification with the name from trusted_contacts
      // when recipient_name is missing/empty in the DB.
      final enriched = alerts.map((alertJson) {
        final raw = Map<String, dynamic>.from(alertJson as Map);
        final notifications =
            (raw['sos_notifications'] as List<dynamic>? ?? [])
                .map((n) {
                  final nMap = Map<String, dynamic>.from(n as Map);
                  final storedName =
                      (nMap['recipient_name'] as String? ?? '').trim();
                  if (storedName.isEmpty) {
                    final phone =
                        (nMap['recipient_phone'] as String? ?? '').trim();
                    final digits = phone.replaceAll(RegExp(r'\D'), '');
                    final resolved = phoneToName[phone] ??
                        phoneToName[digits] ??
                        (digits.length >= 9
                            ? phoneToName[digits.substring(digits.length - 9)]
                            : null);
                    if (resolved != null) nMap['recipient_name'] = resolved;
                  }
                  return nMap;
                })
                .toList();
        raw['sos_notifications'] = notifications;
        return raw;
      }).toList();

      return enriched.map((e) => SOSAlert.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  // ── Fetch alerts I RECEIVED (by my phone number) ──────────────────────
  Future<List<AlertRecipient>> getReceivedAlerts({int limit = 20}) async {
    try {
      final variants = _phoneVariants();
      if (variants.isEmpty) return [];

      final response = await _supabase
          .from('sos_notifications')
          .select('*, sos_alerts(*, sos_notifications(*))')
          .inFilter('recipient_phone', variants)
          .order('created_at', ascending: false)
          .limit(limit);

      // Auto-mark as has_account = true for my own records
      final myId = _supabase.auth.currentUser?.id;
      final ids = (response as List)
          .where((r) => (r['has_account'] as bool? ?? false) == false)
          .map((r) => r['id'] as String)
          .toList();

      if (ids.isNotEmpty && myId != null) {
        await _supabase.from('sos_notifications').update({
          'has_account': true,
          'recipient_user_id': myId,
        }).inFilter('id', ids);
      }

      return (response as List)
          .map((r) => AlertRecipient.fromJson(r))
          .toList();
    } catch (e) {
      return [];
    }
  }

  // ── Count unread received alerts ─────────────────────────────────────
  Future<int> getUnreadReceivedCount() async {
    try {
      final variants = _phoneVariants();
      if (variants.isEmpty) return 0;

      final response = await _supabase
          .from('sos_notifications')
          .select('id')
          .inFilter('recipient_phone', variants)
          .isFilter('read_at', null);

      return (response as List).length;
    } catch (e) {
      return 0;
    }
  }

  // ── Mark a received notification as read ─────────────────────────────
  Future<void> markAsRead(String notificationId) async {
    try {
      await _supabase.from('sos_notifications').update({
        'read_at': DateTime.now().toIso8601String(),
      }).eq('id', notificationId);
    } catch (_) {}
  }

  // ── React to an alert ("I'm on my way") ──────────────────────────────
  Future<bool> reactToAlert(String notificationId) async {
    try {
      await _supabase.from('sos_notifications').update({
        'reacted_at': DateTime.now().toIso8601String(),
        'read_at': DateTime.now().toIso8601String(),
      }).eq('id', notificationId);
      return true;
    } catch (e) {
      return false;
    }
  }

  // ── Get recent alerts (legacy compat) ────────────────────────────────
  Future<List<SOSAlert>> getRecentAlerts({int limit = 10}) =>
      getSentAlerts(limit: limit);

  Future<bool> cancelPendingAlert(String alertId) async {
    try {
      await _supabase
          .from('sos_alerts')
          .update({'status': 'cancelled'})
          .eq('id', alertId);
      return true;
    } catch (e) {
      return false;
    }
  }
}
