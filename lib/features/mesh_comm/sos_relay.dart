import 'sos_payload.dart';

class RelayVerdict {
  final bool shouldRelay;
  final bool expired;
  final SosPayload? relayed;
  const RelayVerdict.relay(SosPayload next)
      : shouldRelay = true,
        expired = false,
        relayed = next;
  const RelayVerdict.duplicate()
      : shouldRelay = false,
        expired = false,
        relayed = null;
  const RelayVerdict.exhausted()
      : shouldRelay = false,
        expired = false,
        relayed = null;
  const RelayVerdict.stale()
      : shouldRelay = false,
        expired = true,
        relayed = null;
}

/// Pure-Dart decision engine for the multi-hop SOS mesh relay.
///
/// Tracks what it passed on (LRU-bounded to 256) and respects hop count
/// and a per-payload TTL. Safe to construct once per app session.
class SosRelayEngine {
  final String localDevice;
  final Duration ttl;
  final Set<String> _seen = <String>{};
  static const int _maxSeen = 256;

  /// Allowed clock drift between phones. Without an upper bound, a payload
  /// dated years ahead would never reach its TTL.
  static const Duration futureTolerance = Duration(minutes: 10);

  static bool isFresh(DateTime timestamp,
      {Duration ttl = const Duration(hours: 1)}) {
    final age = DateTime.now().difference(timestamp);
    return age <= ttl && age >= -futureTolerance;
  }

  SosRelayEngine({
    required this.localDevice,
    this.ttl = const Duration(hours: 1),
  });

  RelayVerdict onReceive(SosPayload payload, {required String from}) {
    if (!isFresh(payload.timestamp, ttl: ttl)) {
      return RelayVerdict.stale();
    }
    if (_seen.contains(payload.contentKey)) {
      return RelayVerdict.duplicate();
    }
    // The path is not signed, so a copy with a false one must not stop the
    // good copy: only what we pass on counts as seen.
    if (!payload.canRelay) {
      return RelayVerdict.exhausted();
    }
    // Don't loop when the local device is already in the path.
    if (payload.hops.contains(localDevice)) {
      return RelayVerdict.duplicate();
    }
    _remember(payload.contentKey);
    return RelayVerdict.relay(payload.relayFrom(localDevice));
  }

  void _remember(String key) {
    _seen.add(key);
    if (_seen.length > _maxSeen) {
      // Evict the oldest entry instead of clearing the entire set.
      // _seen is a LinkedHashSet (insertion-ordered), so first is oldest.
      _seen.remove(_seen.first);
    }
  }
}
