import 'package:flutter/services.dart';

/// Reads the Material You wallpaper color on Android 12 and later.
class SystemAccent {
  static const MethodChannel _channel = MethodChannel('hesabak/system_accent');

  /// Null when the platform has no wallpaper-based color.
  static Future<Color?> load() async {
    try {
      final argb = await _channel.invokeMethod<int>('getAccent');
      return argb == null ? null : Color(argb & 0xFFFFFFFF);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
