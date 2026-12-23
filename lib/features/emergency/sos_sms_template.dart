import '../../core/bangla_numerals.dart';

/// Bodies of the emergency messages, sent as SMS on the cellular network
/// (docs/prd.md §2, user story 6). Hardcoded Bangla on purpose: this is
/// payload for a Bangla-speaking recipient, not UI copy.
///
/// Every body carries the time it was written. A message can wait hours for a
/// signal, and "I'm in danger" must never read as fresh when it is not.
///
/// If GPS is unavailable, pass [gpsWarning] so the reader sees an honest
/// marker instead of being told to search for (0,0) in the Atlantic Ocean.
String sosSmsBody({
  required String name,
  required String phone,
  double? lat,
  double? lon,
  String? gpsWarning,
  DateTime? at,
}) {
  final location = lat != null && lon != null
      ? mapsLink(lat, lon)
      : (gpsWarning ?? 'GPS অনুপলব্ধ');
  return 'জরুরি সাহায্য দরকার। ${_sender(name, phone)}'
      'অবস্থান: $location । ${smsTime(at)}';
}

/// "I'm safe".
String safeSmsBody(String name, String phone, double? lat, double? lon,
        {DateTime? at}) =>
    'আমি নিরাপদ আছি। ${_sender(name, phone)}'
    '${_place(lat, lon)}${smsTime(at)}';

/// "I'm in danger", with what kind of danger.
String dangerSmsBody(
        String name, String phone, String danger, double? lat, double? lon,
        {DateTime? at}) =>
    'জরুরি! আমি বিপদে আছি। সমস্যা: $danger। ${_sender(name, phone)}'
    '${_place(lat, lon)}${smsTime(at)}';

/// Callers leave a space after the link: some SMS apps would otherwise make
/// the following "।" part of the address.
String mapsLink(double lat, double lon) =>
    'https://maps.google.com/?q=$lat,$lon';

String smsTime([DateTime? at]) {
  final t = at ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return 'সময়: ${toBanglaDigits('${two(t.hour)}:${two(t.minute)}, ${t.day}/${t.month}')}';
}

String _sender(String name, String phone) => [
      if (name.isNotEmpty) 'আমি $name। ',
      if (phone.isNotEmpty) 'ফোন: $phone। ',
    ].join();

String _place(double? lat, double? lon) =>
    lat != null && lon != null ? 'অবস্থান: ${mapsLink(lat, lon)} । ' : '';
