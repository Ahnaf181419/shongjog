import 'package:flutter/services.dart';

/// Thin wrapper around a platform MethodChannel that calls Android's
/// SmsManager for silent SMS sending (SmsSender.kt).
class SmsChannel {
  static const _channel = MethodChannel('dev.hackathon.shongjog/sms');

  /// Send an SMS to [to] with [body] via SmsManager.
  /// True only when the radio confirmed every part of the message.
  static Future<bool> send(String to, String body) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'sendSms',
        {'to': to, 'body': body},
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
