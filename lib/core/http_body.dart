import 'dart:async';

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
}) async {
  final c = client ?? http.Client();
  try {
    final res = await c.get(uri).timeout(timeout);
    if (res.statusCode == 200) return res.body;
    debugPrint('[http] ${uri.host} answered ${res.statusCode}');
  } catch (e) {
    debugPrint('[http] ${uri.host} failed: ${e.runtimeType}');
  } finally {
    if (client == null) c.close();
  }
  return null;
}
