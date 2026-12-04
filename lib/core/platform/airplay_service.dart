import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AirPlayService {
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static const _channel = MethodChannel('com.songloft/airplay');

  static Future<bool> showPicker() async {
    if (!isSupported) return false;

    try {
      return await _channel.invokeMethod<bool>('showPicker') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
