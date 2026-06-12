// ignore: depend_on_referenced_packages
import 'dart:convert';

class AlertRecipient {
  final String id;
  final String alertId;
  final String phone;
  final String? name;
  final String? recipientUserId;
  final bool hasAccount;
  final DateTime? readAt;
  final DateTime? reactedAt;
  final DateTime createdAt;

  // ── From sos_notifications (duplicated at send time) ─────────────────
  final double? latitude;
  final double? longitude;
  final String? address;
  final int? batteryLevel;
  final String? alertMessage;

  // ── From nested sos_alerts join ──────────────────────────────────────
  final String? batteryState;
  final String? deviceModel;
  final String? osVersion;
  final DateTime? alertSentAt;

  // ── Sender info (embedded in device_info at alert creation time) ──────
  final String? senderName;
  final String? senderPhone;

  AlertRecipient({
    required this.id,
    required this.alertId,
    required this.phone,
    this.name,
    this.recipientUserId,
    this.hasAccount = false,
    this.readAt,
    this.reactedAt,
    required this.createdAt,
    this.latitude,
    this.longitude,
    this.address,
    this.batteryLevel,
    this.alertMessage,
    this.batteryState,
    this.deviceModel,
    this.osVersion,
    this.alertSentAt,
    this.senderName,
    this.senderPhone,
  });

  bool get hasRead => readAt != null;
  bool get hasReacted => reactedAt != null;
  bool get hasCoordinates => latitude != null && longitude != null;

  factory AlertRecipient.fromJson(Map<String, dynamic> json) {
    final alertData = json['sos_alerts'] as Map<String, dynamic>?;

    // Robust device_info parsing: handle both Map (Supabase JSONB) and String
    Map<String, dynamic>? deviceInfo;
    final deviceInfoRaw = alertData?['device_info'];
    if (deviceInfoRaw is Map<String, dynamic>) {
      deviceInfo = deviceInfoRaw;
    } else if (deviceInfoRaw is String && deviceInfoRaw.isNotEmpty) {
      try {
        deviceInfo = jsonDecode(deviceInfoRaw) as Map<String, dynamic>?;
      } catch (_) {}
    }

    // Battery level: prefer notification-level, fallback to alert-level
    final batteryLevel = json['battery_level'] as int? ??
        alertData?['battery_level'] as int?;

    return AlertRecipient(
      id: json['id'] as String,
      alertId: json['sos_alert_id'] as String,
      phone: json['recipient_phone'] as String,
      name: json['recipient_name'] as String?,
      recipientUserId: json['recipient_user_id'] as String?,
      hasAccount: json['has_account'] as bool? ?? false,
      readAt: json['read_at'] != null
          ? DateTime.parse(json['read_at'] as String)
          : null,
      reactedAt: json['reacted_at'] != null
          ? DateTime.parse(json['reacted_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      latitude: (json['location_latitude'] as num?)?.toDouble(),
      longitude: (json['location_longitude'] as num?)?.toDouble(),
      address: json['location_address'] as String?,
      batteryLevel: batteryLevel,
      alertMessage: json['message'] as String?,
      batteryState: alertData?['battery_state'] as String?,
      deviceModel: deviceInfo?['model'] as String?,
      osVersion: deviceInfo?['osVersion'] as String?,
      alertSentAt: alertData?['created_at'] != null
          ? DateTime.parse(alertData!['created_at'] as String)
          : null,
      // Sender info: prefer device_info (embedded at creation), then injected
      // profile fallback (for older alerts created before the embed fix).
      senderName: (deviceInfo?['sender_name'] as String? ?? '').isNotEmpty
          ? deviceInfo!['sender_name'] as String
          : (json['sender_name'] as String? ?? '').isNotEmpty
              ? json['sender_name'] as String
              : null,
      senderPhone: (deviceInfo?['sender_phone'] as String? ?? '').isNotEmpty
          ? deviceInfo!['sender_phone'] as String
          : (json['sender_phone'] as String? ?? '').isNotEmpty
              ? json['sender_phone'] as String
              : null,
    );
  }
}
