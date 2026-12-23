import 'package:flutter/foundation.dart';

import '../../core/model_manager.dart';

/// Whether a model is on this phone, so that asking it makes sense.
Future<bool> hasDeviceModel() async {
  try {
    return modelManager.isReady || await modelManager.isAnyOnDisk();
  } catch (_) {
    return false;
  }
}

/// What the model on this phone answers to [prompt]. Null without a prompt or
/// a model, on any failure, and for an empty answer.
Future<String?> askDeviceModel(String? prompt) async {
  if (prompt == null || !await hasDeviceModel()) return null;
  try {
    final text = (await modelManager.generate(prompt))
        // Thinking-channel leaks, then any remaining control tags.
        .replaceAll(
            RegExp(r'<\|channel\|>thinking.*?(?=<\|channel\|>final|$)',
                dotAll: true),
            '')
        .replaceAll(RegExp(r'<\|[^|]*\|>'), '')
        .trim();
    return text.isEmpty ? null : text;
  } catch (e) {
    debugPrint('[Planner] model failed: $e');
    return null;
  }
}
