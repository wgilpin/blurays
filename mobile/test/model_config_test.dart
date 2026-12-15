import 'package:blurays_dedup/api.dart';
import 'package:blurays_dedup/model_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    ModelConfig.resetCacheForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ModelConfig.channel, null);
  });

  group('ModelConfig', () {
    test('reads GOOGLE_FAST_MODEL from Android BuildConfig channel and caches it', () async {
      var callCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ModelConfig.channel, (MethodCall call) async {
        expect(call.method, 'getGoogleFastModel');
        callCount++;
        return 'test-fast-model';
      });

      final first = await ModelConfig.getGoogleFastModel();
      final second = await ModelConfig.getGoogleFastModel();

      expect(first, 'test-fast-model');
      expect(second, 'test-fast-model');
      expect(callCount, 1);
    });

    test('prefers explicit dart-define override when provided', () async {
      final resolved = await ModelConfig.getGoogleFastModel(
        dartDefineOverride: '  override-fast-model  ',
      );
      expect(resolved, 'override-fast-model');
    });

    test('throws StateError when BuildConfig returns empty string', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ModelConfig.channel, (MethodCall call) async {
        return '   ';
      });

      expect(
        () => ModelConfig.getGoogleFastModel(),
        throwsA(isA<StateError>()),
      );
    });

    test('throws StateError when platform channel is unavailable', () async {
      expect(
        () => ModelConfig.getGoogleFastModel(),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('GeminiClient', () {
    test('stores trimmed modelName from caller', () {
      final client = GeminiClient('test-key', modelName: ' test-fast-model ');
      expect(client.modelName, 'test-fast-model');
    });

    test('rejects blank modelName', () {
      expect(
        () => GeminiClient('test-key', modelName: '   '),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
