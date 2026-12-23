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

/// A new position after an SOS, for the family only. [last] says that no more
/// will come by themselves, so silence after it is not read as bad news.
String sosUpdateSmsBody(String name, double? lat, double? lon,
        {DateTime? at, bool last = false}) =>
    'এখনো সাহায্য দরকার। ${_sender(name, '')}'
    '${lat == null ? 'অবস্থান জানা যায়নি। ' : _place(lat, lon)}'
    '${last ? 'আর অবস্থান যাবে না। ' : ''}${smsTime(at)}';

/// Ends an SOS.
String sosOverSmsBody(String name, {DateTime? at}) =>
    'আমি এখন নিরাপদ। আগের SOS শেষ। ${_sender(name, '')}${smsTime(at)}';

/// "Are you OK?". The answer comes back as a normal SMS that a person reads.
String askOkSmsBody(String name, {DateTime? at}) =>
    '${_sender(name, '')}আপনি ঠিক আছেন? উত্তর দিন: ১ = ঠিক আছি, '
    '২ = সাহায্য চাই। ${smsTime(at)}';

/// How many SMS the operator charges for [body]: Bangla fits 70 characters in
/// one, 67 in each part of a longer one. Same rule as SmsSender.kt.
int smsParts(String body) =>
    body.length <= 70 ? 1 : (body.length / 67).ceil();

/// Callers leave a space after the link: some SMS apps would otherwise make
/// the following "।" part of the address.
///
/// Five decimals is about a metre. More only makes the SMS cost another part.
String mapsLink(double lat, double lon) {
  double round(double v) => double.parse(v.toStringAsFixed(5));
  return 'https://maps.google.com/?q=${round(lat)},${round(lon)}';
}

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
