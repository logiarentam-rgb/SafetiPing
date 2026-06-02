import 'dart:io';
import 'package:battery_plus/battery_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import '../models/device_info_model.dart';

class DeviceInfoService {
  static final DeviceInfoService _instance = DeviceInfoService._internal();
  final _battery = Battery();
  final _deviceInfo = DeviceInfoPlugin();

  factory DeviceInfoService() {
    return _instance;
  }

  DeviceInfoService._internal();

  Future<DeviceInfoData> getDeviceInfo() async {
    try {
      final batteryLevel = await _battery.batteryLevel;
      final batteryState = await _getBatteryState();

      String model = 'Unknown';
      String os = Platform.isAndroid ? 'Android' : 'iOS';
      String osVersion = 'Unknown';

      if (Platform.isAndroid) {
        final androidInfo = await _deviceInfo.androidInfo;
        model = '${androidInfo.manufacturer} ${androidInfo.model}';
        osVersion = 'Android ${androidInfo.version.release}';
      } else if (Platform.isIOS) {
        final iosInfo = await _deviceInfo.iosInfo;
        model = iosInfo.model;
        osVersion = 'iOS ${iosInfo.systemVersion}';
      }

      return DeviceInfoData(
        model: model,
        os: os,
        osVersion: osVersion,
        batteryLevel: batteryLevel,
        batteryState: batteryState,
      );
    } catch (e) {
      print('Error getting device info: $e');
      return DeviceInfoData(
        model: 'Unknown',
        os: Platform.isAndroid ? 'Android' : 'iOS',
        osVersion: 'Unknown',
        batteryLevel: null,
        batteryState: 'unknown',
      );
    }
  }

  Future<int> getBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (e) {
      print('Error getting battery level: $e');
      return 0;
    }
  }

  Future<String> _getBatteryState() async {
    try {
      final state = await _battery.batteryState;
      switch (state) {
        case BatteryState.charging:
          return 'charging';
        case BatteryState.discharging:
          return 'discharging';
        case BatteryState.full:
          return 'full';
        case BatteryState.connectedNotCharging:
          return 'connected';
        case BatteryState.unknown:
          return 'unknown';
      }
    } catch (e) {
      print('Error getting battery state: $e');
    }
    return 'unknown';
  }

  Stream<int> getBatteryLevelStream({
    Duration interval = const Duration(seconds: 10),
  }) async* {
    while (true) {
      final level = await getBatteryLevel();
      yield level;
      await Future.delayed(interval);
    }
  }
}
