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
  Future<RuntimeStatus> resetRuntime({bool deleteData = false}) async {
    try {
      final value = await _channel.invokeMethod('reset', {'deleteData': deleteData});
      return RuntimeStatus.fromJson(value);
    } on MissingPluginException {
      return RuntimeStatus(phase: 'error', error: 'The native runtime controls are unavailable');
    } on PlatformException catch (error) {
      return RuntimeStatus(phase: 'error', error: error.message ?? 'Could not reset the runtime');
    }
  }
  Future<void> setPhoneStorage(bool enabled) => _channel.invokeMethod('setPhoneStorage', {'enabled': enabled});
  Future<void> openLogs() => _channel.invokeMethod('openLogs');
  Future<String> logs() async => await _channel.invokeMethod<String>('logs') ?? '';

  Future<bool> saveToken(String token) async {
    try {
      return await _channel.invokeMethod<bool>('saveToken', {'token': token}) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<String?> loadToken() async {
    try {
      final value = await _channel.invokeMethod<String>('loadToken');
      return value == null || value.isEmpty ? null : value;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> clearToken() async {
    try {
      await _channel.invokeMethod('clearToken');
    } on MissingPluginException {
      // No native vault (for example in widget tests).
    } on PlatformException {
      // Nothing persisted if the native store is unavailable.
    }
  }

  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .map((event) => event is Map ? Map<String, dynamic>.from(event) : <String, dynamic>{})
      .handleError((Object error) {});
}
