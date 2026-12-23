import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/mesh_comm/sos_payload.dart';
import 'package:shongjog/features/pairing/identity.dart';
import 'package:shongjog/features/pairing/member_reports.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';

/// Exactly what versions without signatures send.
const _oldDanger = 'DANGER:{"id":"danger-1","userId":"u-1","userName":"রহিম",'
    '"userPhone":"01700000000","status":"danger","dangerType":"flood",'
    '"note":"ছাদে","lat":23.81,"lon":90.41,'
    '"timestamp":"2026-07-31T12:00:00.000","hopCount":0}';

Map<String, dynamic> _json(String text) =>
    jsonDecode(text.substring(text.indexOf(':') + 1)) as Map<String, dynamic>;

/// Signed by another phone than this one.
Future<Map<String, dynamic>> _signedBy(
    SimpleKeyPair pair, Map<String, dynamic> m) async {
  final sig = await Ed25519().sign(utf8.encode(reportContent(m)), keyPair: pair);
  return {
    ...m,
    'pk': encodeKey((await pair.extractPublicKey()).bytes),
    'sig': base64Url.encode(sig.bytes),
  };
}

/// Who only "says" they are safe, as the household card shows it.
Map<String, DateTime> claimedCheckIns(
        List<HouseholdMember> members, Iterable<SafetyReport> reports) =>
    {
      for (final m in members)
        if (newsAbout(m, reports).claimed case final r? when r.isSafe)
          m.name: r.timestamp,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SafetyStatusService svc;
  final t0 = DateTime.now().subtract(const Duration(minutes: 30));

  Map<String, dynamic> report(String status,
          {int minute = 0, String name = 'Rahim'}) =>
      {
        'id': '$status-$minute',
        'userId': 'u-1',
        'userName': name,
        'userPhone': '01700000000',
        'status': status,
        'timestamp': t0.add(Duration(minutes: minute)).toIso8601String(),
        'hopCount': 0,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    Identity.debugForget();
    svc = SafetyStatusService();
  });

  group('the signature', () {
    test('holds after three relays', () async {
      final sent = await signReport(_oldDanger);
      final key = await Identity.publicKey();
      expect(await reportSigner(_json(sent)), key);

      var text = sent;
      for (final phone in ['a', 'b', 'c']) {
        text = SosPayload.fromReport(text).relayFrom(phone).encodeReport();
      }
      expect(_json(text)['hops'], ['a', 'b', 'c']);
      expect(_json(text)['hopCount'], 3);
      expect(await reportSigner(_json(text)), key);
    });

    test('breaks when any signed field changes, goes or is added', () async {
      final m = _json(await signReport(_oldDanger));
      const fields = [
        'id', 'userId', 'userName', 'userPhone', 'status', 'dangerType',
        'note', 'lat', 'lon', 'timestamp', 'pk', 'sig', //
      ];
      expect(m.keys.toSet().difference(fields.toSet()), {'hopCount'},
          reason: 'a new field must be signed, or named here');
      for (final f in fields) {
        final v = m[f];
        final changed = v is num
            ? v + 1
            : '${(v as String).substring(1)}${v.codeUnitAt(0) == 65 ? 'B' : 'A'}';
        expect(await reportSigner({...m, f: changed}), isNull, reason: f);
        expect(await reportSigner({...m}..remove(f)), isNull, reason: f);
      }
      final other = await Ed25519().newKeyPair();
      final theirs = await _signedBy(other, _json(_oldDanger));
      expect(await reportSigner({...m, 'pk': theirs['pk']}), isNull);
      expect(await reportSigner({...m, 'sig': theirs['sig']}), isNull);
    });

    test('survives junk', () async {
      final m = _json(await signReport(_oldDanger));
      for (final junk in [null, 5, '', 'x', '=' * 43, <Object>[], 'ক' * 43]) {
        expect(await reportSigner({...m, 'pk': junk}), isNull);
        expect(await reportSigner({...m, 'sig': junk}), isNull);
      }
      expect(await reportSigner({}), isNull);
    });

    test('is made with the same key after a restart', () async {
      final key = await Identity.publicKey();
      Identity.debugForget();
      expect(await Identity.publicKey(), key);
    });

    test('is one that version 1 phones will always read', () async {
      // Fixed for good: a change here cuts off every phone not updated yet.
      expect(
          reportContent(_json(_oldDanger)),
          '["shongjog-report-v1","danger-1","u-1","রহিম","01700000000",'
          '"danger","flood","ছাদে",23.81,90.41,"2026-07-31T12:00:00.000"]');
    });
  });

  group('phones without signatures', () {
    test('can read ours: the old text and two more keys', () async {
      final sent = await signReport(_oldDanger);
      expect(sent, startsWith('DANGER:'));
      expect(_json(sent)..remove('pk')..remove('sig'), _json(_oldDanger));
    });

    test('are still heard, as unproven', () async {
      await svc.ingestJson(jsonEncode(_json(_oldDanger)));
      final r = svc.dangerReports.single;
      expect(r.userName, 'রহিম');
      expect(r.note, 'ছাদে');
      expect(r.viaMesh, isTrue);
      expect(r.signedBy, isNull);
    });
  });

  group('nothing forged or replayed', () {
    late SimpleKeyPair father;
    late String fathersKey;
    setUp(() async {
      father = await Ed25519().newKeyPair();
      fathersKey = encodeKey((await father.extractPublicKey()).bytes);
    });
    Future<void> hear(Map<String, dynamic> m) => svc.ingestJson(jsonEncode(m));

    test('marks somebody safe or clears a danger', () async {
      await hear(await _signedBy(father, report('danger')));
      final forged = {
        'unsigned': report('safe', minute: 5),
        'another key':
            await _signedBy(await Ed25519().newKeyPair(), report('safe', minute: 6)),
        'changed': {
          ...await _signedBy(father, report('danger', minute: 7)),
          'status': 'safe',
        },
        'old signature': {
          ...report('safe', minute: 8),
          'pk': fathersKey,
          'sig': (await _signedBy(father, report('danger')))['sig'],
        },
        'far ahead': await _signedBy(father, report('safe', minute: 500)),
      };
      for (final e in forged.entries) {
        await hear(e.value);
        expect(svc.dangerCount, 1, reason: e.key);
        expect(svc.safeCount, 0, reason: e.key);
        expect(svc.all.single.signedBy, fathersKey, reason: e.key);
      }
      expect(svc.claimedSafeAfter(svc.dangerReports.single), isNotNull,
          reason: 'shown beside the danger');
    });

    test('but their own later report does', () async {
      await hear(await _signedBy(father, report('danger')));
      await hear(await _signedBy(father, report('safe', minute: 5)));
      expect(svc.dangerCount, 0);
      expect(svc.claimedSafeCount, 1);
    });

    test('a replayed "safe" does not undo a newer danger', () async {
      final safe = await _signedBy(father, report('safe'));
      await hear(safe);
      await hear(await _signedBy(father, report('danger', minute: 5)));
      await hear(safe);
      expect(svc.dangerCount, 1);
    });

    test('nor after a restart', () async {
      await HouseholdStore.addMember(HouseholdMember(
          name: 'Father', relation: '', publicKey: fathersKey));
      final safe = await _signedBy(father, report('safe'));
      await hear(safe);
      await hear(await _signedBy(father, report('danger', minute: 5)));

      svc = SafetyStatusService();
      await svc.restoreFamily();
      expect(svc.dangerReports.single.signedBy, fathersKey);
      await hear(safe);
      expect(svc.dangerCount, 1);
    });

    test('a forged danger does not hide where the real one is', () async {
      await hear({
        ...await _signedBy(father, {...report('danger'), 'lat': 23.0, 'lon': 90.0}),
      });
      await hear({...report('danger', minute: 5), 'lat': 1.0, 'lon': 1.0});
      expect(svc.dangerCount, 1);
      expect(svc.dangerReports.map((r) => r.lat), containsAll([23.0, 1.0]));
    });

    test('a spoiled hop count does not lose a call for help', () async {
      await hear({...report('danger'), 'hopCount': 'x', 'hops': 7});
      expect(svc.dangerCount, 1);
      final odd = 'DANGER:${jsonEncode({...report('danger'), 'hops': 7})}';
      expect(SosPayload.fromReport(odd).hops, isEmpty);
    });
  });

  group('for the family list', () {
    test('a name alone only "says"; the saved key proves', () async {
      final pair = await Ed25519().newKeyPair();
      final key = encodeKey((await pair.extractPublicKey()).bytes);
      final members = [
        HouseholdMember(name: 'Rahim', relation: '', publicKey: key),
      ];
      await svc.ingestJson(jsonEncode(report('safe', minute: 1)));
      expect(provenCheckIns(members, svc.everyReport), isEmpty);
      expect(claimedCheckIns(members, svc.everyReport).keys, ['Rahim']);

      await svc.ingestJson(
          jsonEncode(await _signedBy(pair, report('safe', minute: 2))));
      expect(provenCheckIns(members, svc.everyReport).keys, [key]);
      expect(claimedCheckIns(members, svc.everyReport), isEmpty,
          reason: 'older than what is proven');
    });

    test('a possible danger is not covered by a later "safe" claim', () async {
      const members = [HouseholdMember(name: 'Rahim', relation: '')];
      await svc.ingestJson(jsonEncode(report('danger')));
      await svc.ingestJson(jsonEncode(report('safe', minute: 5)));
      expect(newsAbout(members.single, svc.everyReport).claimed!.isDanger,
          isTrue);
      expect(claimedCheckIns(members, svc.everyReport), isEmpty);
    });
  });
}
