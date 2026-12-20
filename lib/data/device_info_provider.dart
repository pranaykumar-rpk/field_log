import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

class DeviceMetadata {
  const DeviceMetadata({
    required this.deviceId,
    required this.platform,
    required this.model,
    required this.osVersion,
    required this.isPhysicalDevice,
  });

  final String deviceId;
  final String platform;
  final String model;
  final String osVersion;
  final bool isPhysicalDevice;

  Map<String, Object?> toMap() => {
    'deviceId': deviceId,
    'platform': platform,
    'model': model,
    'osVersion': osVersion,
    'isPhysicalDevice': isPhysicalDevice,
  };
}

class DeviceInfoProvider {
  DeviceInfoProvider({DeviceInfoPlugin? plugin})
    : _plugin = plugin ?? DeviceInfoPlugin();

  final DeviceInfoPlugin _plugin;
  DeviceMetadata? _cached;

  Future<DeviceMetadata> getMetadata() async {
    if (_cached != null) return _cached!;
    try {
      if (kIsWeb) {
        final info = await _plugin.webBrowserInfo;
        final model = info.browserName.name;
        _cached = DeviceMetadata(
          deviceId: 'web-$model-${info.platform ?? 'unknown'}',
          platform: 'web',
          model: model,
          osVersion: info.userAgent ?? 'unknown',
          isPhysicalDevice: true,
        );
      } else if (Platform.isIOS) {
        final info = await _plugin.iosInfo;
        final model = '${info.name} (${info.utsname.machine})';
        final vendorId = info.identifierForVendor;
        _cached = DeviceMetadata(
          deviceId: vendorId != null && vendorId.isNotEmpty
              ? 'ios-$vendorId'
              : 'ios-$model',
          platform: 'ios',
          model: model,
          osVersion: '${info.systemName} ${info.systemVersion}',
          isPhysicalDevice: info.isPhysicalDevice,
        );
      } else if (Platform.isAndroid) {
        final info = await _plugin.androidInfo;
        final model = '${info.manufacturer} ${info.model}';
        _cached = DeviceMetadata(
          deviceId: 'android-${info.fingerprint}',
          platform: 'android',
          model: model,
          osVersion:
              'Android ${info.version.release} (SDK ${info.version.sdkInt})',
          isPhysicalDevice: info.isPhysicalDevice,
        );
      } else if (Platform.isMacOS) {
        final info = await _plugin.macOsInfo;
        _cached = DeviceMetadata(
          deviceId: 'macos-${info.systemGUID ?? info.computerName}',
          platform: 'macos',
          model: info.model,
          osVersion: info.osRelease,
          isPhysicalDevice: true,
        );
      } else {
        _cached = DeviceMetadata(
          deviceId: '${Platform.operatingSystem}-${Platform.localHostname}',
          platform: Platform.operatingSystem,
          model: Platform.localHostname,
          osVersion: Platform.operatingSystemVersion,
          isPhysicalDevice: true,
        );
      }
    } catch (_) {
      final platform = kIsWeb ? 'web' : Platform.operatingSystem;
      _cached = DeviceMetadata(
        deviceId: '$platform-unknown',
        platform: platform,
        model: 'unknown',
        osVersion: kIsWeb ? 'unknown' : Platform.operatingSystemVersion,
        isPhysicalDevice: false,
      );
    }
    return _cached!;
  }
}
