import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'push_notification_service.dart';

class DeviceService {
  static const String _deviceUuidKey = 'device_uuid';
  static String? _deviceUuid;

  static Future<String> getDeviceUuid() async {
    if (_deviceUuid != null) {
      return _deviceUuid!;
    }

    final prefs = await SharedPreferences.getInstance();
    _deviceUuid = prefs.getString(_deviceUuidKey);

    if (_deviceUuid != null) {
      return _deviceUuid!;
    }

    // Gerar um novo UUID baseado nas informações do dispositivo
    _deviceUuid = await _generateDeviceUuid();
    await prefs.setString(_deviceUuidKey, _deviceUuid!);

    return _deviceUuid!;
  }

  static Future<String> _generateDeviceUuid() async {
    final deviceInfo = DeviceInfoPlugin();
    String deviceId = '';

    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      deviceId = androidInfo.id;
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      deviceId = iosInfo.identifierForVendor ?? '';
    } else if (Platform.isWindows) {
      final windowsInfo = await deviceInfo.windowsInfo;
      deviceId = windowsInfo.deviceId;
    } else if (Platform.isMacOS) {
      final macOsInfo = await deviceInfo.macOsInfo;
      deviceId = macOsInfo.systemGUID ?? '';
    } else if (Platform.isLinux) {
      final linuxInfo = await deviceInfo.linuxInfo;
      deviceId = linuxInfo.machineId ?? '';
    }

    // Se não conseguir obter um ID do dispositivo, gera um UUID aleatório
    if (deviceId.isEmpty) {
      return const Uuid().v4();
    }

    // Cria um UUID determinístico baseado no ID do dispositivo
    return Uuid().v5(Uuid.NAMESPACE_URL, deviceId);
  }

  /// Obtém informações completas do dispositivo para envio à API
  static Future<Map<String, String>> getDeviceInfo() async {
    final deviceInfo = DeviceInfoPlugin();
    final deviceUuid = await getDeviceUuid();
    String deviceType = 'unknown';
    String deviceOsVersion = 'unknown';

    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        deviceType = 'android';
        deviceOsVersion = androidInfo.version.release;
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        deviceType = 'ios';
        deviceOsVersion = iosInfo.systemVersion;
      } else if (Platform.isWindows) {
        final windowsInfo = await deviceInfo.windowsInfo;
        deviceType = 'windows';
        deviceOsVersion = '${windowsInfo.majorVersion}.${windowsInfo.minorVersion}';
      } else if (Platform.isMacOS) {
        final macOsInfo = await deviceInfo.macOsInfo;
        deviceType = 'macos';
        deviceOsVersion = '${macOsInfo.majorVersion}.${macOsInfo.minorVersion}';
      } else if (Platform.isLinux) {
        deviceType = 'linux';
        deviceOsVersion = 'unknown';
      }
    } catch (e) {
      // Em caso de erro, usa valores padrão
    }

    return {
      'device_uuid': deviceUuid,
      'device_type': deviceType,
      'device_os_version': deviceOsVersion,
    };
  }

  /// A API [PUT /api/auth/dispositivo](/doc_api) só aceita `device_type`: `android` | `ios`.
  static bool get supportsMobileDeviceRegistration =>
      Platform.isAndroid || Platform.isIOS;

  /// Payload para `AuthService` / PUT dispositivo, ou `null` em desktop/emuladores não móveis.
  static Future<Map<String, dynamic>?> getDeviceRegistrationPayload() async {
    if (!supportsMobileDeviceRegistration) {
      return null;
    }

    final deviceUuid = await getDeviceUuid();
    final os = await getDeviceInfo();
    final deviceTypeLabel = Platform.isIOS ? 'ios' : 'android';

    final pushToken = await getPushToken();
    final body = <String, dynamic>{
      'device_uuid': deviceUuid,
      'device_type': deviceTypeLabel,
      'device_os_version': os['device_os_version']!,
    };
    if (pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    return body;
  }

  /// Token FCM (quando disponível); string vazia caso contrário — não usar placeholder na API quando vazio.
  static Future<String> getPushToken() async {
    return PushNotificationService.currentToken();
  }
}
