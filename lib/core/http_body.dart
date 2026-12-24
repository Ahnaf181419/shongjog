import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

/// GET [uri] and return the body, or null on anything but a 200 in time.
///
/// The public feeds all want the same thing: never throw, never hang, and let
/// null mean "we don't know".
Future<String?> fetchBody(
  Uri uri, {
  http.Client? client,
  Duration timeout = const Duration(seconds: 10),
  void Function(Map<String, String> headers)? onHeaders,
}) async {
  final c = client ?? http.Client();
  try {
    final res = await c.get(uri).timeout(timeout);
    // Every feed is UTF-8. `res.body` would read XML sent without a charset as
    // Latin-1 and turn Bangla into noise.
    if (res.statusCode == 200) {
      onHeaders?.call(res.headers);
      return utf8.decode(res.bodyBytes, allowMalformed: true);
    }
    debugPrint('[http] ${uri.host} answered ${res.statusCode}');
  } catch (e) {
    debugPrint('[http] ${uri.host} failed: ${e.runtimeType}');
  } finally {
    if (client == null) c.close();
  }
  return null;
}
