import 'location_model.dart';
import 'device_info_model.dart';
import 'alert_recipient_model.dart';

class SOSAlert {
  final String? id;
  final String? userId;
  final LocationData location;
  final DeviceInfoData deviceInfo;
  final String message;
  final DateTime createdAt;
  final String status;
  final List<AlertRecipient> recipients;

  SOSAlert({
    this.id,
    this.userId,
    required this.location,
    required this.deviceInfo,
    this.message = 'I need help! Please respond to my SOS alert.',
    required this.createdAt,
    this.status = 'sent',
    this.recipients = const [],
  });

  factory SOSAlert.fromJson(Map<String, dynamic> json) {
    final recipientsJson = json['sos_notifications'] as List<dynamic>? ?? [];
    return SOSAlert(
      id: json['id'] as String?,
      userId: json['user_id'] as String?,
      location: LocationData(
        latitude: (json['location_latitude'] as num).toDouble(),
        longitude: (json['location_longitude'] as num).toDouble(),
        accuracy: (json['location_accuracy'] as num?)?.toDouble() ?? 0,
        address: json['location_address'] as String?,
        timestamp: json['created_at'] is String
            ? DateTime.parse(json['created_at'] as String)
            : DateTime.now(),
      ),
      deviceInfo: json['device_info'] != null
          ? DeviceInfoData.fromJson(
              Map<String, dynamic>.from(json['device_info'] as Map))
          : DeviceInfoData(
              model: 'Unknown',
              os: 'Unknown',
              osVersion: 'Unknown',
              batteryLevel: json['battery_level'] as int?,
              batteryState: json['battery_state'] as String? ?? 'unknown',
            ),
      message: json['message'] as String? ??
          'I need help! Please respond to my SOS alert.',
      createdAt: json['created_at'] is String
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      status: json['status'] as String? ?? 'sent',
      recipients: recipientsJson
          .map((r) => AlertRecipient.fromJson(r as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'location_latitude': location.latitude,
        'location_longitude': location.longitude,
        'location_accuracy': location.accuracy,
        'location_address': location.address,
        'battery_level': deviceInfo.batteryLevel,
        'battery_state': deviceInfo.batteryState,
        'device_info': deviceInfo.toJson(),
        'message': message,
        'created_at': createdAt.toIso8601String(),
        'status': status,
      };
}
