import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/hazards/gdacs_service.dart';
import 'package:shongjog/features/home/threat_adapters.dart';

/// Replays a severe cyclone crossing the Bay of Bengal, from raw GDACS RSS to
/// the threat level, for a user in Khulna.
void main() {
  const userLat = 22.81;
  const userLon = 89.56;
  // Outside the cyclone season, so the distance tiers are tested on their own.
  final start = DateTime.utc(2026, 12, 10, 6);

  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  String rfc822(DateTime t) =>
      'Thu, ${t.day} ${months[t.month - 1]} ${t.year} '
      '${'${t.hour}'.padLeft(2, '0')}:00:00 GMT';

  List<GdacsAlert> bulletin(double lat, double lon, DateTime at,
          {String current = 'true', String level = 'Red'}) =>
      GdacsService.parseRssForTest('''
<rss><channel><item>
  <title>$level alert for tropical cyclone TEST-26</title>
  <pubDate>${rfc822(start)}</pubDate>
  <gdacs:iscurrent>$current</gdacs:iscurrent>
  <gdacs:todate>${rfc822(at)}</gdacs:todate>
  <georss:point>$lat $lon</georss:point>
  <gdacs:eventtype>TC</gdacs:eventtype>
  <gdacs:alertlevel>$level</gdacs:alertlevel>
</item></channel></rss>''')!;

  void pass(DateTime now, {List<GdacsAlert>? gdacs, bool gps = true}) =>
      applyFeeds(
        eonet: const [],
        quakes: const [],
        gdacs: gdacs,
        userLat: gps ? userLat : null,
        userLon: gps ? userLon : null,
        now: now,
      );

  setUp(() {
    debugClearFeeds();
    threatStateService.reset();
  });
  tearDown(threatStateService.reset);

  test('watch, then warning, then crisis; a failed feed never drops it', () {
    // 11N, mid-Bay: about 1,300 km out. The old 18N limit hid this.
    pass(start, gdacs: bulletin(11, 88, start));
    expect(threatStateService.level, ThreatLevel.watch);

    // Day 2: ~250 km away. More than 24 h after pubDate, which never moves.
    final day2 = start.add(const Duration(hours: 48));
    pass(day2, gdacs: bulletin(20.6, 89.3, day2));
    expect(threatStateService.level, ThreatLevel.warning);
    expect(threatStateService.source, 'GDACS');
    expect(threatStateService.sourceTime, day2);

    // GDACS fails while the other feeds answer "nothing here".
    pass(day2.add(const Duration(minutes: 15)));
    expect(threatStateService.level, ThreatLevel.warning);

    final day3 = start.add(const Duration(hours: 60));
    pass(day3, gdacs: bulletin(22.1, 89.5, day3));
    expect(threatStateService.level, ThreatLevel.crisis);

    pass(day3.add(const Duration(hours: 6)));
    expect(threatStateService.level, ThreatLevel.crisis);

    // Only GDACS itself can withdraw it.
    pass(day3.add(const Duration(hours: 7)), gdacs: const []);
    expect(threatStateService.level, ThreatLevel.peace);
    expect(threatStateService.source, isNull);
  });

  test('a feed that stays down stops counting after 12 hours', () {
    pass(start, gdacs: bulletin(22.1, 89.5, start));
    expect(threatStateService.level, ThreatLevel.crisis);
    pass(start.add(const Duration(hours: 13)));
    expect(threatStateService.level, ThreatLevel.peace);
  });

  test('a storm GDACS calls over, or silent for a day, no longer counts', () {
    pass(start, gdacs: bulletin(22.1, 89.5, start, current: 'false'));
    expect(threatStateService.level, ThreatLevel.peace);

    // iscurrent stays true for days after the last bulletin.
    pass(start.add(const Duration(hours: 30)),
        gdacs: bulletin(22.1, 89.5, start));
    expect(threatStateService.level, ThreatLevel.peace);
  });

  test('without GPS a far storm is watch and a storm on the coast is warning',
      () {
    pass(start, gdacs: bulletin(11, 88, start), gps: false);
    expect(threatStateService.level, ThreatLevel.watch);
    pass(start, gdacs: bulletin(21.5, 89.5, start), gps: false);
    expect(threatStateService.level, ThreatLevel.warning);
  });

  test('a green storm in the Bay is at least watch', () {
    pass(start, gdacs: bulletin(9, 85, start, level: 'Green'));
    expect(threatStateService.level, ThreatLevel.watch);
  });
}
