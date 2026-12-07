import 'dart:async';

import 'package:flutter/services.dart';

import 'models.dart';

/// The Kotlin side owns the PRoot runtime: install, start, stop and logs.
class RuntimeBridge {
  RuntimeBridge({MethodChannel? channel, EventChannel? events})
      : _channel = channel ?? const MethodChannel('io.github.cfyz1297.freehand/runtime'),
        _events = events ?? const EventChannel('io.github.cfyz1297.freehand/runtime/events');

  final MethodChannel _channel;
  final EventChannel _events;

  Future<RuntimeStatus> status() async {
    try {
      final value = await _channel.invokeMethod<Object?>('status');
      return RuntimeStatus.fromJson(value);
    } on MissingPluginException {
      return RuntimeStatus.idle;
    } on PlatformException catch (error) {
      return RuntimeStatus(phase: 'error', error: error.message ?? 'Runtime unavailable');
    }
  }

  Future<RuntimeStatus> install() async => RuntimeStatus.fromJson(await _channel.invokeMethod('install'));
  Future<RuntimeStatus> start() async => RuntimeStatus.fromJson(await _channel.invokeMethod('start'));
  Future<RuntimeStatus> stop() async => RuntimeStatus.fromJson(await _channel.invokeMethod('stop'));
  Future<RuntimeStatus> restart() async => RuntimeStatus.fromJson(await _channel.invokeMethod('restart'));
  Future<void> setPhoneStorage(bool enabled) => _channel.invokeMethod('setPhoneStorage', {'enabled': enabled});
  Future<void> openLogs() => _channel.invokeMethod('openLogs');
  Future<String> logs() async => await _channel.invokeMethod<String>('logs') ?? '';

  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .map((event) => event is Map ? Map<String, dynamic>.from(event) : <String, dynamic>{})
      .handleError((Object error) {});
}
