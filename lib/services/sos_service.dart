import 'package:flutter/foundation.dart';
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

  // Count reactions to MY sent SOSes in the last 7 days.
  // The badge is cleared visually in RootNavigation._onTabChanged — no
  // "last-viewed" timestamp needed here (that approach broke because
  // _loadSent is called at startup before the user views the tab).
  Future<int> getNewResponseCount() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return 0;

      final myAlerts = await _supabase
          .from('sos_alerts')
          .select('id')
          .eq('user_id', userId)
          .limit(100);

      final myAlertIds =
          (myAlerts as List).map((a) => a['id'] as String).toList();
      if (myAlertIds.isEmpty) return 0;

      final since = DateTime.now()
          .subtract(const Duration(days: 7))
          .toIso8601String();

      final responses = await _supabase
          .from('sos_notifications')
          .select('id')
          .inFilter('sos_alert_id', myAlertIds)
          .not('reacted_at', 'is', null)
          .gte('reacted_at', since);

      return (responses as List).length;
    } catch (_) {
      return 0;
    }
  }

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
      final alert = SOSAlert.fromJson(response.first);

      // Embed sender name/phone in device_info in the background.
      final alertId = alert.id;
      if (alertId != null) {
        _embedSenderInfoAsync(alertId, deviceInfo.toJson());
      }

      return alert;
    } catch (e) {
      debugPrint('createSOSAlert error: $e');
      return null;
    }
  }

  // Fire-and-forget: fetch sender profile and patch device_info on the alert.
  void _embedSenderInfoAsync(String alertId, Map<String, dynamic> baseDeviceInfo) {
    Future(() async {
      try {
        final userId = _supabase.auth.currentUser?.id;
        if (userId == null) return;
        final profile = await _supabase
            .from('profiles')
            .select('full_name, phone_number')
            .eq('id', userId)
            .maybeSingle();
        if (profile == null) return;
        final name = (profile['full_name'] as String? ?? '').trim();
        final phone = (profile['phone_number'] as String? ?? '').trim();
        if (name.isEmpty && phone.isEmpty) return;
        final updated = Map<String, dynamic>.from(baseDeviceInfo);
        if (name.isNotEmpty) updated['sender_name'] = name;
        if (phone.isNotEmpty) updated['sender_phone'] = phone;
        await _supabase
            .from('sos_alerts')
            .update({'device_info': updated})
            .eq('id', alertId);
      } catch (_) {}
    });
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

      // Dynamic has_account: check ALL notifications for any phone that has
      // logged in (recipient_user_id set), even on a different alert.
      final allPhones = enriched
          .expand((a) =>
              (a['sos_notifications'] as List? ?? [])
                  .map((n) => (n['recipient_phone'] as String? ?? '').trim()))
          .where((p) => p.isNotEmpty)
          .toSet()
          .toList();

      // Use profiles table — authoritative source set at account-creation time.
      // profiles.phone_number is stored as "(+237) XXXXXXXXX", so including
      // that variant in allPhones guarantees a match.
      Set<String> phonesWithAccount = {};
      if (allPhones.isNotEmpty) {
        try {
          final accountRecords = await _supabase
              .from('profiles')
              .select('phone_number')
              .inFilter('phone_number', allPhones);

          for (final r in (accountRecords as List)) {
            final phone = (r['phone_number'] as String? ?? '').trim();
            if (phone.isEmpty) continue;
            // Add every variant so the merge step below hits regardless of format
            phonesWithAccount.add(phone);
            final digits = phone.replaceAll(RegExp(r'\D'), '');
            phonesWithAccount.add(digits);
            if (digits.length > 9) {
              phonesWithAccount.add(digits.substring(digits.length - 9));
            }
          }
        } catch (_) {}
      }

      // Merge dynamic account status into enriched data
      final finalEnriched = enriched.map((alertJson) {
        final raw = Map<String, dynamic>.from(alertJson as Map);
        final notifications =
            (raw['sos_notifications'] as List<dynamic>? ?? [])
                .map((n) {
                  final nMap = Map<String, dynamic>.from(n as Map);
                  if (!(nMap['has_account'] as bool? ?? false)) {
                    final phone =
                        (nMap['recipient_phone'] as String? ?? '').trim();
                    final digits = phone.replaceAll(RegExp(r'\D'), '');
                    final hasAccount = phonesWithAccount.contains(phone) ||
                        phonesWithAccount.contains(digits) ||
                        (digits.length > 9 &&
                            phonesWithAccount
                                .contains(digits.substring(digits.length - 9)));
                    if (hasAccount) nMap['has_account'] = true;
                  }
                  return nMap;
                })
                .toList();
        raw['sos_notifications'] = notifications;
        return raw;
      }).toList();

      return finalEnriched.map((e) => SOSAlert.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  // ── Fetch alerts I RECEIVED (by my phone number) ──────────────────────
  Future<List<AlertRecipient>> getReceivedAlerts({int limit = 20}) async {
    try {
      final variants = _phoneVariants();
      if (variants.isEmpty) return [];

      // Use targeted join — avoids nested sos_notifications inside sos_alerts
      // which was causing device_info to not be returned reliably.
      final response = await _supabase
          .from('sos_notifications')
          .select(
              '*, sos_alerts(device_info, battery_state, battery_level, created_at, user_id)')
          .inFilter('recipient_phone', variants)
          .order('created_at', ascending: false)
          .limit(limit);

      final rawList = (response as List).cast<Map<String, dynamic>>();

      // Auto-mark as has_account = true for my own records
      final myId = _supabase.auth.currentUser?.id;
      final ids = rawList
          .where((r) => (r['has_account'] as bool? ?? false) == false)
          .map((r) => r['id'] as String)
          .toList();

      if (ids.isNotEmpty && myId != null) {
        await _supabase.from('sos_notifications').update({
          'has_account': true,
          'recipient_user_id': myId,
        }).inFilter('id', ids);
      }

      // Primary: sender_name/sender_phone are embedded in device_info at
      // creation time.  Fallback: query profiles for older alerts that were
      // created before that fix (profiles is now publicly readable via RLS).
      final senderIds = rawList
          .map((r) =>
              (r['sos_alerts'] as Map<String, dynamic>?)?['user_id'] as String?)
          .whereType<String>()
          .toSet()
          .toList();

      final Map<String, Map<String, String>> senderProfiles = {};
      if (senderIds.isNotEmpty) {
        try {
          final profiles = await _supabase
              .from('profiles')
              .select('id, full_name, phone_number')
              .inFilter('id', senderIds);
          for (final p in (profiles as List)) {
            final id = p['id'] as String;
            senderProfiles[id] = {
              'name': (p['full_name'] as String? ?? '').trim(),
              'phone': (p['phone_number'] as String? ?? '').trim(),
            };
          }
        } catch (_) {}
      }

      return rawList.map((r) {
        final enriched = Map<String, dynamic>.from(r);
        final senderId =
            (r['sos_alerts'] as Map<String, dynamic>?)?['user_id'] as String?;
        if (senderId != null && senderProfiles.containsKey(senderId)) {
          // Only inject profile data if device_info didn't already embed it
          final alertData = r['sos_alerts'] as Map<String, dynamic>?;
          dynamic deviceInfoRaw = alertData?['device_info'];
          Map<String, dynamic>? deviceInfo;
          if (deviceInfoRaw is Map<String, dynamic>) {
            deviceInfo = deviceInfoRaw;
          }
          final hasEmbeddedName =
              (deviceInfo?['sender_name'] as String? ?? '').isNotEmpty;
          if (!hasEmbeddedName) {
            enriched['sender_name'] = senderProfiles[senderId]!['name'];
            enriched['sender_phone'] = senderProfiles[senderId]!['phone'];
          }
        }
        return AlertRecipient.fromJson(enriched);
      }).toList();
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
      // .select() turns the UPDATE into UPDATE … RETURNING which gives back
      // the affected rows.  If RLS blocks the write or the row doesn't match,
      // the list is empty → we return false instead of silently lying.
      final result = await _supabase
          .from('sos_notifications')
          .update({
            'reacted_at': DateTime.now().toIso8601String(),
            'read_at': DateTime.now().toIso8601String(),
          })
          .eq('id', notificationId)
          .select('id');
      return (result as List).isNotEmpty;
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
