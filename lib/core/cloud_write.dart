import 'dart:async';

import 'package:flutter/foundation.dart';

/// What became of a write to the cloud.
enum WriteResult {
  /// The server accepted it.
  sent,

  /// No answer yet (usually offline). Firestore keeps it and sends it later.
  queued,

  /// It was not sent and will not be.
  failed,
}

/// Start [write] and wait a little for the server's answer. Offline, a
/// Firestore write never completes, so it cannot just be awaited.
///
/// [onRefused] undoes what the screen already shows. It also runs when the
/// refusal only arrives after [wait].
Future<WriteResult> cloudWrite(
  Future<void> Function() write, {
  Duration wait = const Duration(seconds: 8),
  Future<void> Function()? onRefused,
}) async {
  try {
    return await write().then((_) => WriteResult.sent,
        onError: (Object e) async {
      debugPrint('[Cloud] write refused: $e');
      await onRefused?.call();
      return WriteResult.failed;
    }).timeout(wait, onTimeout: () => WriteResult.queued);
  } catch (e) {
    // No Firebase app at all: nothing was queued.
    debugPrint('[Cloud] write not started: $e');
    return WriteResult.failed;
  }
}
