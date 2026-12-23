import 'dart:convert';
import 'dart:io';

import 'package:shongjog/features/warnings/cap_alert.dart';

/// Real BMD bulletins, see `test/unit/warnings_test.dart`.
const depressionSignal3 = '6b32ae0d-0d31-4283-b237-a76916f15060';
const akvanRain = '478f3b0c-2fb8-42b8-ad23-e428ea29fa9d';
const hillRain = '778339bb-aa90-4b4f-aad5-687abf172332';
const bayOnly = '33f837a8-c1d1-481c-8230-0512abb2824e';
const moderateRain = 'aef312a2-f7dc-4e1a-86dd-7a7f9de5e22f';

/// The bulletin with its own words and outline, in force from an hour ago for
/// [lasts]. [change] edits its stored form.
CapAlert bmdAlert(
  String id, {
  Duration lasts = const Duration(hours: 20),
  Map<String, dynamic> change = const {},
}) {
  final real = CapAlert.tryParseXml(
      File('test/fixtures/bmd/$id.xml').readAsStringSync())!;
  final now = DateTime.now();
  return CapAlert.fromJson({
    ...jsonDecode(jsonEncode(real.toJson())) as Map<String, dynamic>,
    'sent': now.subtract(const Duration(hours: 1)).toIso8601String(),
    'from': now.subtract(const Duration(hours: 1)).toIso8601String(),
    'to': now.add(lasts).toIso8601String(),
    ...change,
  });
}
