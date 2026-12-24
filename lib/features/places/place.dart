/// A place whose warnings matter to this person: home, a parent's village.
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    this.district,
    this.division,
    this.near = const [],
  });

  /// The [id] of wherever the phone is now. Never saved.
  static const hereId = 'here';

  final String id;

  /// What the person calls it. Empty: use the district's name.
  final String name;
  final double lat;
  final double lon;

  /// English names, to match warnings that name an area but do not draw it.
  final String? district;
  final String? division;

  /// Every district this place may be in, for one found by position: the
  /// closest middle of a district is often the neighbour's. Empty: [district].
  final List<String> near;

  /// Whether a message for [districts] may be meant for this place. When in
  /// doubt, yes.
  bool mayBeIn(List<String> districts) =>
      district == null ||
      districts.contains(district) ||
      near.any(districts.contains);

  /// Spellings BMD still uses, and ours.
  static const _old = {
    'chittagong': 'chattogram',
    'barisal': 'barishal',
    'comilla': 'cumilla',
    'jessore': 'jashore',
    'bogra': 'bogura',
    'maulvibazar': 'moulvibazar',
    'jhalokati': 'jhalokathi',
    'nawabganj': 'chapainawabganj',
    'netrakona': 'netrokona',
    'brahamanbaria': 'brahmanbaria',
  };

  static String _norm(String s) {
    final n = s
        .toLowerCase()
        .replaceAll(RegExp(r'\b(district|division|zila)s?\b'), '')
        .replaceAll(RegExp(r'[^a-z]'), '');
    return _old[n] ?? n;
  }

  bool isNamed(String area) {
    final a = _norm(area);
    return a.isNotEmpty &&
        (a == _norm(district ?? '') ||
            near.any((d) => a == _norm(d)) ||
            a == _norm(division ?? '') ||
            a == 'bangladesh');
  }

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        id: j['id'] as String,
        name: j['name'] as String,
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        district: j['district'] as String?,
        division: j['division'] as String?,
        near: (j['near'] as List?)?.cast<String>() ?? const [],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lat': lat,
        'lon': lon,
        'district': district,
        'division': division,
        if (near.isNotEmpty) 'near': near,
      };
}
