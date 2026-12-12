import 'package:flutter/services.dart';

/// Bridge to the Android voice control service.
class NativeService {
  static const _ch = MethodChannel('screen_control');

  Future<bool> isEnabled() async =>
      (await _ch.invokeMethod<bool>('isEnabled')) ?? false;
  Future<bool> isListening() async =>
      (await _ch.invokeMethod<bool>('isListening')) ?? false;
  Future<Map<String, bool>> getFeatures() async =>
      (await _ch.invokeMapMethod<String, bool>('getFeatures')) ?? {};
  Future<void> setFeature(String key, bool on) =>
      _ch.invokeMethod('setFeature', {'key': key, 'on': on});
  Future<void> openAccessibility() => _ch.invokeMethod('openAccessibility');
  Future<void> startListening() => _ch.invokeMethod('startListening');
  Future<void> stopListening() => _ch.invokeMethod('stopListening');
  Future<void> openBatterySettings() => _ch.invokeMethod('openBatterySettings');
}