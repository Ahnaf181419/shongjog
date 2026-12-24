import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/crash_log.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('crash'));
  tearDown(() => dir.deleteSync(recursive: true));
  File file() => File('${dir.path}/${CrashLog.fileName}');

  StackTrace at(int line) => StackTrace.fromString(
      '#0      Foo.<anonymous closure> (package:shongjog/foo.dart:$line:3)\n'
      'karim 01700000000\n'
      '<asynchronous suspension>\n'
      '#1      new Bar (dart:async/zone.dart:9:1)\n'
      '#2      main (file:///home/karim/x.dart:1:1)\n');

  test('keeps where it broke, never what it said', () async {
    final log = CrashLog();
    log.add(const FormatException('karim 01700000000'), at(1));
    await log.start(directory: dir); // the note came first
    final text = file().readAsStringSync();
    expect(text, isNot(contains('karim')));
    expect(text, isNot(contains('01700000000')));
    expect(log.notes.single.type, 'FormatException');
    expect(log.notes.single.frames, [
      '#0      Foo.<anonymous closure> (package:shongjog/foo.dart:1:3)',
      '#1      new Bar (dart:async/zone.dart:9:1)',
    ]);
  });

  test('stays small, survives a restart and can be deleted', () async {
    final log = CrashLog();
    await log.start(directory: dir);
    for (var i = 0; i < 50; i++) {
      log
        ..add(StateError('$i'), at(i))
        ..add(StateError('$i'), at(i)); // the same on the next frame
    }
    log.add(StateError('deep'), StackTrace.fromString('${at(1)}' * 500));
    expect(log.notes, hasLength(CrashLog.maxNotes));
    expect(log.notes.first.frames, hasLength(CrashLog.maxFrames));
    expect(log.notes[1].frames.first, contains(':49:'));
    expect(file().lengthSync(), lessThan(40 * 1024));

    final next = CrashLog();
    await next.start(directory: dir);
    expect('${next.notes.first}', '${log.notes.first}');
    await next.clear();
    expect(next.notes, isEmpty);
    expect(file().existsSync(), isFalse);
  });

  test('a half-written file does not stop the log', () async {
    file().writeAsStringSync('[{"at":');
    final log = CrashLog();
    await log.start(directory: dir);
    log.add(StateError(''), null);
    expect(log.notes, hasLength(1));
  });

  test('the version is the one in pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('\nversion: $appVersion\n'));
  });
}
