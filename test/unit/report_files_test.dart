import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/admin/csv_export.dart';
import 'package:shongjog/features/community/report_photo.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('photo', () {
    final plain = File('docs/screenshots/0.jpeg').readAsBytesSync();

    /// EXIF with orientation [turn], little endian as phones write it, and a
    /// secret where the position would be.
    List<int> exif(int turn) {
      final body = [
        ...'Exif'.codeUnits, 0, 0, ...'II'.codeUnits, 42, 0, 8, 0, 0, 0, //
        1, 0, 0x12, 0x01, 3, 0, 1, 0, 0, 0, turn, 0, 0, 0, 0, 0, 0, 0,
        ...'GPS-SECRET'.codeUnits,
      ];
      return [0xFF, 0xE1, 0, body.length + 2, ...body];
    }

    Uint8List withExtras(int turn) => Uint8List.fromList([
          0xFF, 0xD8, ...exif(turn), //
          0xFF, 0xFE, 0, 8, ...'SECRET'.codeUnits,
          ...plain.skip(2), ...'TRAILING-SECRET'.codeUnits,
        ]);

    Future<ui.Image> decode(Uint8List b) async =>
        (await (await ui.instantiateImageCodec(b)).getNextFrame()).image;

    test('keeps the picture and which way up, and nothing else', () async {
      final clean = cleanJpeg(withExtras(6))!;
      expect(latin1.decode(clean), isNot(contains('SECRET')));
      final before = await decode(plain), after = await decode(clean);
      expect((after.width, after.height), (before.height, before.width),
          reason: 'orientation 6 is a quarter turn');
      final upright = await decode(cleanJpeg(withExtras(1))!);
      expect((upright.width, upright.height), (before.width, before.height));
    });

    test('refuses what it cannot read to the end', () {
      expect(cleanJpeg(Uint8List(0)), isNull);
      expect(cleanJpeg(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])), isNull);
      expect(cleanJpeg(Uint8List.sublistView(plain, 0, 300)), isNull);
      expect(cleanJpeg(Uint8List.sublistView(plain, 0, plain.length - 2)),
          isNull);
      expect(cleanJpeg(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9])), isNull);
    });
  });

  group('csv', () {
    test('marks itself as UTF-8 and keeps quotes, commas and lines', () {
      final bytes = csvBytes([
        ['নাম', 'a "b", c\nd', null, 3, -1.5],
      ]);
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)),
          '"নাম","a ""b"", c\nd","",3,-1.5\r\n');
    });

    test('no cell can start a formula', () {
      for (final evil in [
        '=1+1', '+88017', '-2', '@SUM(A1)', '\t=1', '\r=1', '\n=1', '＝1', //
      ]) {
        final text = utf8.decode(csvBytes([
          [evil]
        ]).sublist(3));
        expect(text, '"\'$evil"\r\n', reason: jsonEncode(evil));
      }
    });

    test('a phone number keeps its first 0 in Excel', () {
      expect(
          utf8.decode(csvBytes([
            ['01712345678', '0', '2026']
          ]).sublist(3)),
          '"01712-345678","0","2026"\r\n');
    });

    test('an unproven "safe" is not exported as safe', () {
      SafetyReport r(String status, {required bool viaMesh}) => SafetyReport(
          id: 'x', userId: 'u', userPhone: '', status: status,
          timestamp: DateTime(2026), viaMesh: viaMesh);
      final rows = safetyRows([
        r('safe', viaMesh: true),
        r('safe', viaMesh: false),
        r('danger', viaMesh: true),
      ]);
      expect(rows.skip(1).map((c) => (c[1], c[2])), [
        ('says safe', 'not verified'),
        ('safe', 'sent online'),
        ('danger', 'not verified'),
      ]);
    });
  });
}
