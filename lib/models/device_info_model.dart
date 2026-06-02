class DeviceInfoData {
  final String model;
  final String os; // iOS, Android
  final String osVersion;
  final int? batteryLevel; // 0-100
  final String batteryState; // charging, discharging, full, unknown

  DeviceInfoData({
    required this.model,
    required this.os,
    required this.osVersion,
    this.batteryLevel,
    this.batteryState = 'unknown',
  });

  factory DeviceInfoData.fromJson(Map<String, dynamic> json) {
    return DeviceInfoData(
      model: json['model'] as String,
      os: json['os'] as String,
      osVersion: json['osVersion'] as String,
      batteryLevel: json['batteryLevel'] as int?,
      batteryState: json['batteryState'] as String? ?? 'unknown',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'model': model,
      'os': os,
      'osVersion': osVersion,
      'batteryLevel': batteryLevel,
      'batteryState': batteryState,
    };
  }
}
