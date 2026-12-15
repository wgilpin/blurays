import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Resolves AI model IDs injected at build time from Models Watcher.
///
/// On Android builds, Gradle reads `/Users/will/projects/models/output/.env-model`
/// (or `-PGOOGLE_FAST_MODEL=...`) into `BuildConfig.GOOGLE_FAST_MODEL` and exposes
/// it via [channel]. A compile-time `--dart-define=GOOGLE_FAST_MODEL=...` value
/// takes precedence when provided.
class ModelConfig {
  /// MethodChannel bridging Android `BuildConfig` model constants into Flutter.
  static const MethodChannel channel =
      MethodChannel('com.will.blurays_dedup/build_config');

  static const String _dartDefineGoogleFastModel =
      String.fromEnvironment('GOOGLE_FAST_MODEL');

  static String? _cachedGoogleFastModel;

  /// Returns the configured Google fast model ID without falling back to a
  /// hardcoded model name.
  ///
  /// Throws a [StateError] if neither a Dart define nor Android `BuildConfig`
  /// provides a non-empty `GOOGLE_FAST_MODEL` value.
  static Future<String> getGoogleFastModel({String? dartDefineOverride}) async {
    final override = (dartDefineOverride ?? _dartDefineGoogleFastModel).trim();
    if (override.isNotEmpty) {
      return override;
    }

    final cached = _cachedGoogleFastModel;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    final String? nativeValue;
    try {
      nativeValue = await channel.invokeMethod<String>('getGoogleFastModel');
    } on PlatformException catch (e) {
      throw StateError(
        'Failed to read GOOGLE_FAST_MODEL from Android BuildConfig: ${e.message}',
      );
    } on MissingPluginException {
      throw StateError(
        'Missing GOOGLE_FAST_MODEL configuration. Build via Android Gradle '
        '(which loads /Users/will/projects/models/output/.env-model into '
        'BuildConfig.GOOGLE_FAST_MODEL) or pass --dart-define=GOOGLE_FAST_MODEL=<model-id>.',
      );
    }

    final resolved = nativeValue?.trim() ?? '';
    if (resolved.isEmpty) {
      throw StateError(
        'BuildConfig.GOOGLE_FAST_MODEL is empty. Ensure Models Watcher '
        '(/Users/will/projects/models/output/.env-model) or -PGOOGLE_FAST_MODEL '
        'provided a valid model ID at build time.',
      );
    }

    _cachedGoogleFastModel = resolved;
    return resolved;
  }

  /// Clears the cached model ID for unit tests.
  @visibleForTesting
  static void resetCacheForTesting() {
    _cachedGoogleFastModel = null;
  }
}
