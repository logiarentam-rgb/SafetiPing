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
  });

  bool get hasRead => readAt != null;
  bool get hasReacted => reactedAt != null;
  bool get hasCoordinates => latitude != null && longitude != null;

  factory AlertRecipient.fromJson(Map<String, dynamic> json) {
    // Nested sos_alerts data (populated when querying received alerts)
    final alertData = json['sos_alerts'] as Map<String, dynamic>?;
    final deviceInfo =
        alertData?['device_info'] as Map<String, dynamic>?;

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

      // Location (stored in notifications at send time)
      latitude: (json['location_latitude'] as num?)?.toDouble(),
      longitude: (json['location_longitude'] as num?)?.toDouble(),
      address: json['location_address'] as String?,
      batteryLevel: json['battery_level'] as int?,
      alertMessage: json['message'] as String?,

      // Device info from nested alert
      batteryState: alertData?['battery_state'] as String?,
      deviceModel: deviceInfo?['model'] as String?,
      osVersion: deviceInfo?['osVersion'] as String?,
      alertSentAt: alertData?['created_at'] != null
          ? DateTime.parse(alertData!['created_at'] as String)
          : null,
    );
  }
}
